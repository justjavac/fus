///|
/// Whether a request path can be resolved inside the output directory. Rejects
/// traversal segments, backslashes, drive letters and percent-encoded forms.
pub fn safe_request_path(clean : StringView) -> Bool {
  if clean == "" {
    return true
  }
  let lowered = clean.to_owned().to_lower()
  if @core.has_prefix(clean.to_owned(), "/") ||
    lowered.contains("..") ||
    lowered.contains("\\") ||
    lowered.contains("%2e") ||
    lowered.contains("%2f") ||
    lowered.contains("%5c") ||
    lowered.contains(":") ||
    clean.contains("//") {
    return false
  }
  for part in clean.split("/") {
    if part == "." || part == ".." {
      return false
    }
  }
  true
}

// Media type by extension. Browsers refuse a stylesheet or module script that
// arrives without one, and the server used to send no `Content-Type` at all.

///|
/// The `Content-Type` a static file should be served with.
pub fn content_type(path : StringView) -> String {
  match @core.extname(path) {
    ".html" | ".htm" => "text/html; charset=utf-8"
    ".css" => "text/css; charset=utf-8"
    ".js" | ".mjs" => "text/javascript; charset=utf-8"
    ".json" | ".map" => "application/json"
    ".xml" => "application/xml"
    ".txt" => "text/plain; charset=utf-8"
    ".md" => "text/markdown; charset=utf-8"
    ".svg" => "image/svg+xml"
    ".png" => "image/png"
    ".jpg" | ".jpeg" => "image/jpeg"
    ".gif" => "image/gif"
    ".webp" => "image/webp"
    ".avif" => "image/avif"
    ".ico" => "image/x-icon"
    ".woff" => "font/woff"
    ".woff2" => "font/woff2"
    ".ttf" => "font/ttf"
    ".otf" => "font/otf"
    ".pdf" => "application/pdf"
    ".mp4" => "video/mp4"
    ".webm" => "video/webm"
    ".wasm" => "application/wasm"
    ".webmanifest" => "application/manifest+json"
    _ => "application/octet-stream"
  }
}

///|
/// Build once, watch the site root and serve the output over HTTP.
/// 
/// Any change under the site root triggers an incremental rebuild; the output
/// and cache directories are excluded from watching. This entry point is
/// available on the native backend.
pub async fn serve_site(options : @build.BuildOptions, port : Int32) -> Unit {
  let cfg = @config.load_config(
    options.root,
    options.config,
    options.dest,
    options.force,
  )
  let output = cfg.output_path()
  let address = @socket.Addr::parse("127.0.0.1:\{port}") catch {
    err => fail("invalid listen address: \{err}")
  }
  // The watcher already coalesces bursts (20ms quiet window, 200ms cap). A
  // longer quiet window matches how editors save: several writes within one
  // keystroke or formatter pass become a single rebuild instead of four.
  let watcher = @fs.Watcher(
    cfg.root,
    debounce_timeout=120,
    max_debounce_delay=400,
    ignored_paths=fn(path) {
      let p = @core.normalize_slashes(path)
      p == cfg.dest ||
      @core.has_prefix(p, "\{cfg.dest}/") ||
      p == cfg.output_dir ||
      @core.has_prefix(p, "\{cfg.output_dir}/") ||
      p == "_build" ||
      @core.has_prefix(p, "_build/")
    },
  )
  defer watcher.close()
  // Build once so that a fresh checkout is servable immediately.
  let first = @build.build_site(options)
  println(
    "Built \{first.pages} pages, \{first.generated} paginated, \{first.assets} assets in \{first.elapsed_ms} ms (\{first.writes} writes, \{first.skipped} cached)",
  )
  println("Serving \{output} at http://127.0.0.1:\{port}")
  @async.with_task_group(async fn(group) {
    group.spawn_bg(
      async fn() {
        while true {
          watcher.wait_any()
          let result = @build.build_site(options)
          println(
            "[fus] rebuilt \{result.pages} pages in \{result.elapsed_ms} ms",
          )
        }
      },
      allow_failure=true,
    )
    @http.Server(address).run_forever(
      async fn(request, conn) {
        let path = request.path
        let (path_only, query) = match path.find("?") {
          Some(i) =>
            (@core.slice(path, 0, i), @core.slice(path, i, path.length()))
          None => (path, "")
        }
        let clean = if @core.has_prefix(path_only, "/") {
          @core.slice(path_only, 1, path_only.length())
        } else {
          path_only
        }
        if !safe_request_path(clean) {
          conn.send_response(404, "Not Found")
          conn.text.write("Not found: \{path}")
          return
        }
        let relative = if clean == "" {
          "index.html"
        } else if @core.has_suffix(clean, "/") {
          "\{clean}index.html"
        } else {
          clean
        }
        let target = @core.join_path(output, relative)
        if !@fs.exists(target) {
          conn.send_response(404, "Not Found")
          conn.text.write("Not found: \{path}")
          return
        }
        // A directory requested without its trailing slash: redirect instead of
        // reading a directory, which used to drop the connection. The slash also
        // keeps relative links inside the page working.
        if @fs.kind(target) == Directory {
          conn.send_response(301, "Moved Permanently", extra_headers={
            "Location": "\{path_only}/\{query}",
          })
          return
        }
        conn.send_response(200, "OK", extra_headers={
          "Content-Type": content_type(relative),
        })
        conn.write(@fs.read_binary(target))
      },
      allow_failure=true,
    )
  })
}
