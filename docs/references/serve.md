# Dev server

`run` and `serve` are the native-only development commands and share one
implementation. They build once, watch the site root, and serve the generated
directory over HTTP. `run` is what to type; `serve` stays for scripts.

## Start it

```bash
fus run --root my-site --port 8000
fus serve --root my-site --port 8000   # same behaviour
```

Output:

```text
Built 5 pages, 1 paginated, 1 assets in 2 ms (7 writes, 0 cached)
Serving my-site/_site at http://127.0.0.1:8000
```

Then open `http://127.0.0.1:8000/`. The build happens before the server
listens, so a freshly cloned site is servable without running `build` first.

## Request handling

| Request | File served |
| --- | --- |
| `/` | `_site/index.html` |
| `/blog/` | `_site/blog/index.html` |
| `/style.css` | `_site/style.css` |
| unknown path | `404 Not Found` |

Query strings are stripped before resolving the path. A directory requested
without its trailing slash gets a `301` redirect. `HEAD` returns the same status
and headers as `GET` but no body, so link checkers and probes can read metadata
without downloading the page.

## Live reload

While the dev server is running, HTML responses carry a small inline script
before `</body>`. It polls `/__fus/version` every 800 ms and reloads the page
when the version changes; the endpoint returns the hash of `.fus-cache/manifest.json`
with `Cache-Control: no-store`. Only the in-memory response is modified — the
generated files stay clean, and `fus build` never injects the script.

CSS, JavaScript, images, redirects and `404` pages are untouched. `HEAD` still
has no body. `/__fus/version` also answers `HEAD` without a body.

## Watcher behaviour

Any change under the site root triggers an incremental rebuild, printed as:

```text
[fus] rebuilt 5 pages in 2 ms
```

The watcher ignores the configured output directory, `.fus-cache` and `_build`,
so generated files do not cause rebuild loops. Other directories under the site
root — including `.git` and `node_modules` if you keep them there — are watched
like content. A 120 ms quiet window (400 ms cap) coalesces the burst of events
a single editor save usually produces, so it triggers one rebuild. Rebuilds
reuse the cache ([caching.md](caching.md)).

## Options

`run` and `serve` accept `--root`, `--dest`, `--config`, `--port`, `--force`,
`--drafts` and `--quiet`. `--port` defaults to `8000`. A port already in use will prevent
the server from starting.

## Backend note

The CLI is native-only, so `run` and `serve` are always available: filesystem
watching and HTTP listening need native runtime capabilities.

## Stopping

Press Ctrl-C. If the server was started in a background task, stop that task
rather than killing unrelated `moon` processes.
