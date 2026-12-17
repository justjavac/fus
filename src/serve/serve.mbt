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
/// The headers, status and body a static file request should produce.
///
/// Planning is separate from writing so the method-aware body rule can be
/// tested without opening a socket. A `HEAD` plan always has an empty body:
/// the HTTP sender rejects any bytes written in response to `HEAD`, which used
/// to drop the connection instead of returning headers.
pub struct ResponsePlan {
  status : Int32
  reason : String
  headers : Map[@http.CaseInsensitiveString, String]
  body : Bytes
}

///|
/// Resolve one request path inside `output` without sending anything.
pub async fn plan_response(
  path : String,
  meth : @http.RequestMethod,
  output : String,
) -> ResponsePlan {
  let (path_only, query) = match path.find("?") {
    Some(i) => (@core.slice(path, 0, i), @core.slice(path, i, path.length()))
    None => (path, "")
  }
  let clean = if @core.has_prefix(path_only, "/") {
    @core.slice(path_only, 1, path_only.length())
  } else {
    path_only
  }
  if !safe_request_path(clean) {
    return not_found(path, meth)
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
    return not_found(path, meth)
  }
  // A directory requested without its trailing slash: redirect instead of
  // reading a directory, which used to drop the connection. The slash also
  // keeps relative links inside the page working.
  if @fs.kind(target) == Directory {
    return ResponsePlan::{
      status: 301,
      reason: "Moved Permanently",
      headers: Map([
        (@http.CaseInsensitiveString("Location"), "\{path_only}/\{query}"),
      ]),
      body: Bytes::make(0, b'\x00'),
    }
  }
  let body = if meth == @http.Head {
    Bytes::make(0, b'\x00')
  } else {
    @fs.read_binary(target)
  }
  ResponsePlan::{
    status: 200,
    reason: "OK",
    headers: Map([
      (@http.CaseInsensitiveString("Content-Type"), content_type(relative)),
    ]),
    body,
  }
}

// A 404 whose body is omitted for HEAD, where writing bytes is a protocol
// error in the server library.

///|
fn not_found(path : String, meth : @http.RequestMethod) -> ResponsePlan {
  ResponsePlan::{
    status: 404,
    reason: "Not Found",
    headers: Map([]),
    body: if meth == @http.Head {
      Bytes::make(0, b'\x00')
    } else {
      @utf8.encode("Not found: \{path}")
    },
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
  let version_path = @core.join_path(cfg.cache_path(), "manifest.json")
  // A fast-path asset copy does not touch the manifest, so the live-reload
  // endpoint reads a second stamp that only that path writes.
  let revision_path = @core.join_path(cfg.cache_path(), "asset-revision")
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
      @core.has_prefix(p, "_build/") ||
      p == "node_modules" ||
      @core.has_prefix(p, "node_modules/") ||
      p == ".git" ||
      @core.has_prefix(p, ".git/") ||
      p == ".hg" ||
      @core.has_prefix(p, ".hg/") ||
      p == ".svn" ||
      @core.has_prefix(p, ".svn/")
    },
  )
  defer watcher.close()
  // Build once so that a fresh checkout is servable immediately.
  let first = @build.build_site(options)
  if !options.quiet {
    println(
      "Built \{first.pages} pages, \{first.generated} paginated, \{first.assets} assets in \{first.elapsed_ms} ms (\{first.writes} writes, \{first.skipped} cached)",
    )
  }
  println("Serving \{output} at http://127.0.0.1:\{port}")
  @async.with_task_group(async fn(group) {
    group.spawn_bg(
      async fn() {
        while true {
          let events = watcher.wait()
          // Most bursts cannot reach the output at all: an editor swap file, a
          // `git` index rewrite, a formatter's backup. Planning the rebuild from
          // the events keeps those from scanning the whole site, and lets a
          // changed stylesheet be copied on its own instead of re-rendering
          // every page.
          match plan_rebuild(events, cfg) {
            Nothing => ()
            Assets(files) => {
              let written = sync_assets(files, cfg, output, revision_path)
              if written > 0 {
                println("[fus] copied \{written} asset(s); no rebuild needed")
              }
            }
            Full => {
              let result = @build.build_site(options)
              println(
                "[fus] rebuilt \{result.pages} pages in \{result.elapsed_ms} ms",
              )
            }
          }
        }
      },
      allow_failure=true,
    )
    @http.Server(address).run_forever(
      async fn(request, conn) {
        let version = "\{version_of(version_path)}\{version_of(revision_path)}"
        let plan = match plan_live_reload(request.path, request.meth, version) {
          Some(live) => live
          None =>
            inject_live_reload(
              plan_response(request.path, request.meth, output),
            )
        }
        conn.send_response(plan.status, plan.reason, extra_headers=plan.headers)
        if !plan.body.is_empty() {
          conn.write(plan.body)
        }
      },
      allow_failure=true,
    )
  })
}

///|
/// Copy changed static files to their output paths without running the build.
///
/// Returns how many files were written. The manifest is deliberately not
/// rewritten: the next full build hashes the file, finds the same content and
/// skips the write. `asset-revision` is bumped only when a file really changed,
/// so the live-reload endpoint reloads the browser for a real edit and stays
/// quiet for a save that wrote identical bytes.
async fn sync_assets(
  files : Array[(String, String)],
  cfg : @config.Config,
  output : String,
  revision_path : String,
) -> Int32 {
  let mut written = 0
  let fingerprint = StringBuilder(capacity=128)
  for entry in files {
    let (dir, rel) = entry
    let source = @core.join_path(@core.join_path(cfg.root, dir), rel)
    let content = @fs.read_binary(source) catch { _ => continue }
    let target = @core.join_path(output, rel)
    let previous = if @fs.exists(target) {
      @fs.read_binary(target) catch {
        _ => b""
      }
    } else {
      b""
    }
    if previous == content {
      continue
    }
    @core.ensure_dir(@core.dirname(target)) |> ignore
    @fs.write_binary(target, content)
    written += 1
    fingerprint.write_string(rel)
    fingerprint.write_string(@build.bytes_hash(content))
  }
  if written > 0 {
    @core.ensure_dir(cfg.cache_path()) |> ignore
    @fs.write_text(revision_path, fingerprint.to_string())
  }
  written
}
