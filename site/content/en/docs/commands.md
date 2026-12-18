---
title: Commands
description: build, run, serve, check, init, clean, help and version, with their options.
layout: doc
nav: docs
doc: commands
---
# Commands

One executable, one command table. `build` is the default, so `fus` with no
argument builds the site in the current directory.

| Command | What it does |
| --- | --- |
| `build` | Render pages, copy assets, write what changed |
| `run` | Build, then serve and watch — the short path to a preview |
| `serve` | Same pipeline as `run`, named for scripts |
| `check` | Validate config, layouts, includes, links and templates; renders in memory, writes nothing |
| `pages` | List scanned pages, URLs and skip reasons |
| `snapshot [FILE]` | Hash the generated files for later comparison |
| `diff [BASELINE]` | Compare output with a snapshot; exit 1 when it differs |
| `init [DIR]` | Scaffold a complete example site |
| `agent-init` | Insert or refresh the managed agent block in `AGENTS.md` |
| `theme eject [DIR]` | Write the built-in theme as editable files |
| `clean` | Remove the output directory and the incremental cache |
| `help [CMD]` | Command list, or the usage of one command |
| `version` | Print the version line; `--json` prints `{ command, ok, version }` |

## Options

| Option | Default | Applies to | Meaning |
| --- | --- | --- | --- |
| `--root DIR` | `.` | all | Site root |
| `--dest DIR` | config `dest` | build, run, serve, check, clean | Output directory override |
| `--config FILE` | `fus.config.yaml` | build, run, serve, check, clean | Configuration file override |
| `--port N` | `8000` | run, serve | HTTP listen port |
| `--explain PATH` | off | pages | Explain one source path (relative to `srcDir`) instead of listing all |
| `--json` | off | build, check, version, clean, init, agent-init, pages, snapshot, diff, theme eject | One compact JSON object on stdout |
| `--force` | off | build, run, serve, init | Ignore the incremental cache; overwrite an existing site for `init` |
| `--drafts` | off | build, run, serve, check | Include pages with `draft: true` |
| `--no-render` | off | check | Skip the in-memory render; structural checks only |
| `--cache`, `--output` | both on | clean | Delete one side only: `--cache` keeps the output, `--output` keeps the cache |
| `-q`, `--quiet` | off | build | Suppress the build summary |

## build

```bash
fus build --root my-site
# Built 7 pages, 1 paginated, 2 assets in 3 ms (10 writes, 0 cached)
fus build --root my-site --json
# {"command":"build","ok":true,"pages":7,"generated":1,"assets":2,"writes":0,"cached":10,"elapsed_ms":3,"warnings":[],"template_errors":[]}
```

Every page is hashed against its front matter, body, layout and the shared data
tree. Only pages whose hash changed are rendered and written, so a rebuild of an
untouched site does no I/O beyond reading the manifest.

`assets` counts the files the site is supposed to have — site `static/`, the
theme's static files and the built-in stylesheet — so it does not change on a
cached rebuild; `writes` is what this run actually did. `check --json` reports
the same number.

`FUS_DEBUG=1` prints each stage with its duration. The labels are the fastest
way from "the build is slow" to the code that owns it:

```text
config loaded → loading layouts → loading data → computing cache →
rendering pages → pagination → assets → alternate outputs → generators →
removing stale outputs → writing manifest
```

## run and serve

```bash
fus run --root my-site --port 8000
```

`run` builds once, starts an HTTP server on the output directory and watches the
site root. Every burst of events is planned before anything runs:

```text
[fus] rebuilt 7 pages in 2 ms
[fus] copied 1 asset(s); no rebuild needed
```

A change that cannot reach the output — an editor swap file, the `.git` index,
`node_modules` — writes nothing at all. A changed static file is copied to its
own output path; with `assetHash` or `imageDimensions` on, it falls back to the
build instead, because pages derive from the file's name or its intrinsic size.
Everything else runs the cached build.

The watcher skips the configured output directory, `.fus-cache`, `_build`,
`node_modules`, `.git`, `.hg` and `.svn`. The separate `ignore` option controls
which paths the content scanner skips, which is not the same list.

| Request | File served |
| --- | --- |
| `/` | `_site/index.html` |
| `/docs/` | `_site/docs/index.html` |
| `/style.<hash>.css` | `_site/style.<hash>.css` |
| unknown | `404 Not Found` |

`serve` is the same implementation; the name exists for scripts that already say
`serve`.

## check

```bash
fus check --root my-site
# warning: content/blog/wip.md: draft, excluded unless --drafts is passed
# Checked 7 pages, 2 assets: 0 errors, 1 warnings
fus check --root my-site --json
# {"command":"check","ok":true,"errors":0,"warnings":1,"pages":7,"assets":2,"issues":[{"level":"warning","message":"..."}]}
```

`check` shares the scanner with the build, so its permalink and ignore rules
cannot drift from a real build. It also reports broken internal links in Markdown
and HTML, ignoring code samples and external URLs. It exits with status 1 when
an error is found, which makes it a usable CI gate.

A template that fails to compile does not raise: the engine writes an
`<!-- template error -->` comment into the page and the build ships it with a
warning. So `check` also renders the site once in memory — same data, same
collections, same engine — with every write turned off, and reports one error per
broken file. Nothing is written: no `_site`, no `.fus-cache`, nothing deleted.
That render is why `check` costs about as much as an uncached build; `--no-render`
keeps the structural-only pass for a faster lint.

## Agent commands

`pages`, `snapshot` and `diff` make the build inspectable without starting the
dev server. All three accept `--json`; `pages --explain PATH` adds the config
that caused one file to be included or skipped.

```bash
fus pages --root my-site --json
fus pages --root my-site --explain drafts/wip.md --json
fus snapshot --root my-site base.json
fus diff --root my-site base.json --json
```

A snapshot stores a hash per generated file plus HTML metadata (`title`,
`canonical`, `hreflang`, `json_ld`, `template_error`). Snapshot file paths are
relative to the current directory. `diff` exits `1` when any file was added,
removed or changed, so agents and CI can prove what a change did. With `--json`
it returns the three arrays with hashes; without it, one line per differing
file and the `snapshot` command that accepts the new output as the baseline.

`--explain` takes a path relative to `srcDir` (so `drafts/wip.md`, not
`content/drafts/wip.md`). A path that matches no file exits `1` instead of
returning an empty list, because "no such file" and "no skipped files" are
different answers.

`fus agent-init --root my-site` adds a managed block to `AGENTS.md` with these
rules; `fus init` writes the same block for new sites. Text outside the
`BEGIN`/`END` markers is never touched.

## init

```bash
fus init my-site
```

Creates the directories, configuration, `AGENTS.md`, one layout slot
(`_layouts/head.jinja`), an include, a data file and five Markdown pages. The
site renders through the built-in theme, so it starts with the document shell,
a stylesheet and the SEO tags; the slot shows how to add to one piece without
replacing the shell.
An existing site is kept unless `--force` is passed; with `--force`, files are
only rewritten when their content differs.

## theme eject

```bash
fus theme eject            # writes themes/fus
fus theme eject my-theme   # writes my-theme
```

Writes the compiled theme as files under `DIR` (default `themes/fus`):
`_layouts/base.jinja`, `post.jinja`, `head.jinja`, the four include slots,
`static/style.css` and a `README.md`. It is a copy, not a link: Fus keeps
improving the compiled theme and these files do not follow. After an upgrade,
eject into an empty directory and `diff -r`. A non-empty `DIR` is kept unless
`--force` is given.

## clean

```bash
fus clean                 # output + cache
fus clean --output        # keep the cache
fus clean --cache         # keep the output
```

Content sources are never touched: a `dest` that resolves to the root or a
source directory is refused.

## Exit codes

`0` on success, `1` when a command fails or `check` finds an error. `fus help`
with an unknown topic is a failure too, so a typo in a script is visible.
