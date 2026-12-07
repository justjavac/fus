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
combined with the hash of `.fus-cache/asset-revision`, which the fast asset copy
writes. The response is `Cache-Control: no-store`. Only the in-memory response is
modified — the generated files stay clean, and `fus build` never injects the
script.

CSS, JavaScript, images, redirects and `404` pages are untouched. `HEAD` still
has no body. `/__fus/version` also answers `HEAD` without a body.

## Watcher behaviour

Every watcher burst is planned before anything runs, because most of what an
editor or a VCS writes cannot reach the output:

| Burst | Action |
| --- | --- |
| Nothing that affects the site | nothing at all — no scan, no build |
| Only static files changed | those files are copied to their output paths |
| Pages, templates, data, config or the page set | the cached build |

Paths that are always irrelevant are scratch files an editor leaves behind
(`.swp`, `~`, `.bak`, `.tmp`, `#x#`, dotfiles) and the trees the watcher already
skips: the output directory, `.fus-cache`, `_build`, `node_modules`, `.git`,
`.hg` and `.svn`. `git commit` therefore no longer triggers a rebuild.

A page edit reports:

```text
[fus] rebuilt 5 pages in 2 ms
```

and an asset edit reports the copy instead of a rebuild:

```text
[fus] copied 1 asset(s); no rebuild needed
```

A static file is copied on its own only when nothing derives from its name or
bytes: with `assetHash` on, every page links the hashed name, and with
`imageDimensions` on, a page may render its intrinsic size, so those two fall
back to the build. A rename or a removal always does.

`plan_rebuild` is the whole decision, and it is unit-tested on its own; the
watcher only supplies the events. A 120 ms quiet window (400 ms cap) coalesces
the burst a single editor save produces, so it triggers one action. Rebuilds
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
