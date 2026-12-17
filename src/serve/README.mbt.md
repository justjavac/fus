# serve

The development server: HTTP plus a file watcher, native backend only.

Import as `justjavac/fus/serve`.

`serve_site(options, port)` builds once, serves the output directory over HTTP,
and reacts to changes under the site root. The output directory, `.fus-cache`,
`_build`, `node_modules`, `.git`, `.hg` and `.svn` are excluded from watching,
so a build cannot trigger itself.

`watch.mbt` decides what a burst of events means before anything runs.
`plan_rebuild(events, cfg)` returns `Nothing` when no changed path can reach the
output (scratch files, ignored trees), `Assets` when only static files changed —
each entry is the directory it lives in and the path inside it, which is where
the build would have copied it from — or `Full` for pages, templates, data,
config and anything structural. A fingerprinted asset (`assetHash`), an image a
page reports the size of (`imageDimensions`), a minified `.css`/`.js` under
`generate.minify`, or an input of a declared `bundles` entry falls back to
`Full`, because a raw copy would not be the bytes the build writes.

`safe_request_path(path)` guards file lookup: it rejects `..`, backslashes,
percent-encoded separators, drive letters and double slashes, so a request
cannot escape the output directory. It is public because hosts that embed the
server need the same check.

`plan_response(path, method, output)` returns the status, headers and body for
one request. The server layer injects a live-reload script into HTML responses
in memory: `live_reload.mbt` polls `/__fus/version`, whose body is the hash of
the build manifest plus the hash of the fast asset copy's stamp, and reloads the
browser after either kind of change. Generated files are never modified.
