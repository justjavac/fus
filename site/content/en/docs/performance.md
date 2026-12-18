---
title: Performance
description: How Fus spends time at build time and why the generated site costs almost nothing at runtime, with numbers measured on this site.
layout: doc
nav: docs
doc: performance
---
# Performance

There are two clocks worth separating: the time Fus spends producing a site, and
the time a visitor spends consuming it. They are optimized by different means.

## Build time: one native pass

The build walks `config → templates → data → scan → collections → render →
assets → generators` once. It does not start a JavaScript runtime, bundle modules or
transpile TypeScript. Page bodies are rendered by native code, layouts by
minijinja or Liquid, and generators write plain text files.

Incrementality is the second lever. The manifest keeps two signatures: a shared
one for configuration, layouts, includes, data and the theme, and an aggregate
one for the summaries pages render from each other (titles, dates, URLs and
tags, not bodies). Each page is hashed against its own front matter, body and
layout, so editing prose re-renders only that page; editing a title also
refreshes the listings that show it.

Measured on this site (60 pages, 4 static assets, four languages, release
binary):

| Metric | Value |
| --- | --- |
| Executable size | 2.9 MB |
| Full build, cache cold (`--force`) | ~0.4 s |
| Rebuild with no changes | `0 writes`, 64 cached entries, ~50 ms |
| CLI startup (`fus version`) | ~48 ms per process |

The full build includes rendering 60 pages, highlighting every code block and
minifying the HTML; the cached rebuild only reads files and compares hashes.

The internal timer counts milliseconds from `@env.now()`. Until 0.1.0 it divided
that value by 1,000,000, so every build reported `0 ms`; treat any older
screenshot with suspicion. Another cost worth knowing: the minifier and the
heading-anchor pass used to re-decode the whole page on every character access,
which cost 12 s per build of this site. Both are single linear scans now.

Wall-clock time also includes process startup, filesystem traversal and disk
writes; on hosts with aggressive anti-virus scanning or network drives it can
dominate. Measure your own host:

```bash
time fus build --root my-site --force   # cold
time fus build --root my-site           # incremental
```

`--force` bypasses the cache, which is useful for benchmarking but slower for
normal work. In CI, rely on the cache and keep the set of generators to what
you need.

## Runtime: a static file

The generated site has no application server, no hydration step and no client
router. Serving a page is a disk read. This site's output:

| File | Size | Notes |
| --- | --- | --- |
| `_site/index.html` | ~18 KB | Full HTML, content in the markup |
| `_site/style.<hash>.css` | ~25 KB | One stylesheet, no runtime CSS-in-JS |
| `_site/app.<hash>.js` | ~1.7 KB | Only theme and language-menu toggles |
| `_site/llms.txt` | ~11 KB | LLM-readable index |
| `_site/llms-full.txt` | ~250 KB | Raw page bodies for retrieval |
| Whole `_site/` | ~1.2 MB | 60 pages in four languages |

No page **requires** JavaScript. The inline theme script and `app.js` are
progressive enhancements — theme choice persists and the language menu closes on
outside click, but the site stays readable and navigable without them. There are
no external fonts or render-blocking third-party requests.

## Keeping it fast

- Put images and downloads in `static/`; they are copied verbatim, never parsed.
- Keep `description` and `date` in front matter — they feed SEO/GEO output without
  a runtime script.
- Let the host compress HTML/CSS with gzip or Brotli; Fus writes plain text that
  compresses well.
- Run `fus check` in CI before `fus build` so a bad layout fails early.
- Avoid `--force` in hot paths; it intentionally ignores the cache.
- If you embed Fus as a library, reuse a `TemplateEnv` and prepared registries
  across builds instead of rebuilding them per call.

## What not to optimize prematurely

The generator writes HTML, not a component graph. There is no bundle to split,
no hydration budget and no server render loop. If a page feels slow, the cause is
almost always an asset you added, not the pipeline. Check the network panel before
changing the build.
