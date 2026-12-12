---
title: About
description: Why Fus exists, how its architecture works, and why plain-text output is friendly to AI agents.
layout: base
nav: about
prose: true
---
# About Fus

Fus is a static site generator for [MoonBit](https://www.moonbitlang.com). It reads
a directory of Markdown, templates and data, and writes a directory of HTML, CSS
and assets. One native executable does the whole job; the output needs no runtime
of its own.

## The name

*Fus* is a word in the dragon language of *The Elder Scrolls V: Skyrim*. It is
the first word of the shout **Fus Ro Dah** — *Unrelenting Force* — where it
means force. Read as English it also echoes *fuse*: content and templates
brought together at build time, with nothing left to assemble in the browser.

## Why it exists

- **Native only.** One binary, no runtime, no `node_modules`. The CLI and the dev
  server need filesystem and socket APIs, which is exactly what native targets
  provide.
- **A library with a thin CLI.** The command table (`src/cli`) and the dev server
  (`src/serve`) are libraries; the module root only holds `main`. Everything else is a
  package with one job.
- **Data over chatter.** Libraries return values; only the CLI prints.
- **Plain output.** HTML, CSS and copied files. Nothing to hydrate, nothing to
  upgrade next quarter.

## Architecture

The build is a pipeline of eight stages:

```text
config → templates → data → scan → collections → render → assets → generators
```

Each stage is a package, and dependencies point one way. Data formats, page
formats and template engines are registries of values: adding YAML, Markdown or
Jinja never touches the build loop. The facade package exposes those extension
points to programs that embed Fus; the executable only parses flags and prints a
summary.

That shape has practical benefits. `check` shares the scanner with `build`, so a
validation gate cannot drift from what the build actually does. A failed build
leaves the previous output intact. And an agent reading the source can find the
whole toolchain as ordinary files.

## AI native

Plain text is the interface: content is Markdown with front matter, data is
YAML/JSON/TOML/INI/CSV/TSV, and the CLI has a fixed set of flags. There is no dashboard
state to reconcile.

- `llms.txt` and `llms-full.txt` publish a link index and the raw page bodies in
  a format retrieval tools already understand.
- `fus check` validates config, layouts and permalinks and exits non-zero on
  errors — an agent can use it as a stop condition.
- `fus build` writes deterministic files, so a diff after generation is a real
  signal.
- `site.url`, canonical URLs, hreflang and JSON-LD give models and crawlers
  stable context for every page.

## Performance

Build time is milliseconds because the pipeline is one native pass, and a second
build of unchanged content writes nothing. Runtime cost is the cost of serving a
static file: there is no application server, hydration or client router. Measured
numbers and the reasoning are on the [performance page](../docs/performance/).

## Status

Version 0.2.1. The pipeline, incremental cache, generators, multi-language sites,
SEO/GEO output, taxonomies, a search index, fingerprinted assets and versioned
docs are in place; the API may still move before 1.0.
The [roadmap](https://github.com/justjavac/fus/blob/main/docs/references/roadmap.md)
lists what is intentionally missing.

## License

MIT. Issues and pull requests are welcome at
[github.com/justjavac/fus](https://github.com/justjavac/fus).
