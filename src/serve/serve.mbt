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
  let watcher = @fs.Watcher(cfg.root, ignored_paths=fn(path) {
    let p = @core.normalize_slashes(path)
    p == cfg.dest ||
    @core.has_prefix(p, "\{cfg.dest}/") ||
    p == cfg.output_dir ||
    @core.has_prefix(p, "\{cfg.output_dir}/") ||
    p == "_build" ||
    @core.has_prefix(p, "_build/")
  })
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
        let path_only = match path.find("?") {
          Some(i) => @core.slice(path, 0, i)
          None => path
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
        conn.send_response(200, "OK")
        conn.write(@fs.read_binary(target))
      },
      allow_failure=true,
    )
  })
}
