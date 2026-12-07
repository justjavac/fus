# serve

The development server: HTTP plus a file watcher, native backend only.

Import as `justjavac/fus/serve`.

`serve_site(options, port)` builds once, serves the output directory over HTTP,
and rebuilds incrementally when anything under the site root changes. The output
directory, `.fus-cache` and `_build` are excluded from watching, so a build
cannot trigger itself.

`safe_request_path(path)` guards file lookup: it rejects `..`, backslashes,
percent-encoded separators, drive letters and double slashes, so a request
cannot escape the output directory. It is public because hosts that embed the
server need the same check.

`plan_response(path, method, output)` returns the status, headers and body for
one request. The server layer injects a live-reload script into HTML responses
in memory: `live_reload.mbt` polls `/__fus/version`, whose body is the hash of
the build manifest, and reloads the browser after a rebuild. Generated files
are never modified.
