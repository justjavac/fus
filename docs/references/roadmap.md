# Roadmap

Open work, ordered by "what breaks a real site" first. Every item names the
reason it matters and a candidate implementation. Versions are deliberately
omitted — verify them with `moon add` when picking an item up.

The current supported surface is in [formats.md](formats.md).

## Recently done (0.4.0)

- **Bundles concatenate CSS and JavaScript.** `bundles:` lists `{ output, files }`
  entries; the files are resolved against the same roots as assets (content
  root, theme chain, site `static/`) and joined in order. `minify` defaults to
  the generator switch and each part is shrunk before joining, so a JS line
  break stays a boundary between files. Sources are still copied, the output is
  fingerprinted when `assetHash` is on, and the manifest key covers the joined
  bytes, so a cached rebuild still recognises it. `check` and `build` share one
  planner: missing input, output collision and ES module input are refused
  before anything is written, and relative CSS `url()`/`@import` references are
  rewritten for the output directory when a bundle moves a file.

## Recently done (0.3.0)

- **CSS and JavaScript are shrunk.** `minify` already rewrote page HTML; it now
  also shrinks every `.css`/`.js` copied from `static/`, the theme and the
  built-in stylesheet. CSS loses comments, redundant whitespace and the `;`
  before `}`, and keeps the spaces that carry meaning (`calc()` around `+`/`-`,
  a descendant selector before `:`). JavaScript is compacted, not minified:
  indentation, blank lines and comments go, line breaks stay, because joining
  lines changes automatic semicolon insertion and `//` cannot be told from a
  regex without a parser. The fingerprint hashes the shrunk bytes, so a cached
  rebuild still recognises the file. The site's own stylesheet went from 28.7 KB
  to 22.4 KB and its script from 1.8 KB to 1.5 KB.
- **Page writes overlap rendering.** Rendering stays single-threaded — the async
  runtime is cooperative, so fanning pages out to tasks would only insert
  scheduling between CPU-bound renders. Writing is I/O, and the runtime already
  runs blocking filesystem work on its IO worker pool, so rendered documents are
  written in bounded batches (64) through `@async.all`. A 301-page Liquid site's
  cold build went from 381–543 ms to 265–291 ms, with byte-identical output.
- **`check` catches template errors.** A template that fails to compile does not
  raise: the engine writes an `<!-- template error -->` comment and the build
  ships the page with only a warning. `check` now runs the build pipeline a second
  time in memory, with every write turned off, and reports one error per source
  file — same data, same collections, same engine selection as the build. The
  pass is why `check` no longer leaves a green build on a visibly broken page;
  `--no-render` keeps the old structural-only path for a faster lint.
- **CSV and TSV data files.** `_data/people.csv` arrives as `data.people`, an
  array of objects keyed by the header row, and `_data/x.tsv` does the same with
  tabs. Quoting follows RFC 4180 — the delimiter, doubled quotes and embedded
  newlines all work — a blank header cell is named `column1` by position, and
  every value stays a string. Both parsers live in `FormatRegistry::builtin`, so
  the CLI and embedders see the same formats.
- **Liquid templates compile once per build.** Jinja caches compiled templates
  in its `Environment`; the Liquid path had no such object and called
  `@liquid.compile` for every render, so a 300-page site with a `.liquid` layout
  parsed the same layout 300 times. The engine now keeps a cache keyed by
  source, failures included, and page bodies get a throwaway cache because each
  body is rendered once. A 301-page site with a Liquid layout and an include
  went from ~298 ms to ~216 ms on a forced rebuild, with byte-identical output.
- **Agent-first CLI surface.** `check`, `build`, `version`, `clean`, `init`,
  `agent-init`, `pages`, `snapshot`, `diff` and `theme eject` accept `--json`,
  each returning one object with stable keys and the same exit codes as before.
  `fus help` opens with an agent short-circuit: no server, no hand-editing
  `_site/`, verify with `check`/`build`. `fus init` writes a managed block into
  `AGENTS.md`; `fus agent-init` refreshes it in existing sites without touching
  text outside the markers. `pages --json` exposes every source file with its
  URL and skip reason, and `--explain PATH` returns the config behind one
  decision. `snapshot`/`diff` hash the generated files, including HTML
  metadata, so an agent can prove exactly which outputs changed.

## Recently done (0.2.1)

- **The module root is the executable.** The install command was
  `moon install justjavac/fus/fus`, because the binary lived in `src/fus` while
  the module root was the facade. Two `fus` segments for one tool is noise, and
  the layout had a second problem: `moon check` warns when a package imports a
  main package, and that warning becomes an error later. So the root package
  (`src/main.mbt`) is the entrypoint now — `moon install justjavac/fus` installs
  a `fus` binary — and the facade moved one level down to
  `justjavac/fus/api`. Embedders change one import line, `@fus` becomes `@api`.

## Recently done (0.2.0)

- **Generators are switches, not a plugin list.** `plugins: [sitemap, robots]`
  became `generate: { sitemap: true, robots: true }`: one key per built-in
  writer, the key you omit keeps its default, `generate: false` turns them all
  off. The name list lives in one place (`@config.generator_names`), so a name the
  build runs is a name `check` accepts — the released 0.1.11 reported `search` as
  unknown while `build` quietly ran it, which is what a second copy of the truth
  buys you. A bad switch, or a `generate` value of the wrong shape, is now
  reported by both `build` and `check` instead of being ignored. `plugins:` still
  works and prints a deprecation warning; see [generators.md](generators.md).

## Recently done (0.1.11)

- **Taxonomies.** `taxonomies: [tags, categories]` derives `/tags/` and
  `/tags/<term>/` from the front matter of the pages that carry it, per language,
  and injects `page.taxonomies` into every page. Generated pages are `Page`
  values with `generated: true`, so collections, the search index and alternate
  outputs skip them while the cache treats them normally. Default `[]`: nothing
  is generated unless a site asks.
- **A search index.** The `search` generator writes `search.json` with one document
  per page — `url`, `title`, `description`, `lang`, `tags`, `body`. `body` is the
  Markdown source, so no theme chrome has to be stripped and the client chooses
  its own tokenizer. Still no external plugin registry, still no code loaded at
  build time.
- **Fingerprinted assets.** `assetHash: true` renames `.css` and `.js` to
  `name.<hash>.ext` and rewrites the links in the rendered HTML. Assets are
  planned before the first page renders, because the target name has to exist
  when a page is rewritten; the same map drives `copy_assets` and the compiled
  theme's stylesheet. Opt-in, because it changes every output path.
- **Image dimensions.** `imageDimensions: true` adds `width`/`height` to local
  `<img>` tags from the PNG, JPEG, GIF, WebP or BMP header. No codec is linked
  in: the build stays a single native binary and decodes nothing.
- **Alternate outputs.** `alternateOutputs: [md, txt]` writes the page source
  next to the HTML (`/post.md`) and exposes `page.alternates`, so an LLM or
  `curl` gets prose instead of chrome.
- **Versioned documentation.** `docsVersions` / `docsLatest` turn
  `content/docs/<version>/…` into a version switcher: every docs page carries
  `page.version`, `page.versionPath`, `page.latest` and `page.versions`.
- **Theme inheritance.** A `theme.yaml` may `extends` another theme. Layouts,
  includes, data, assets and config defaults resolve along the chain, parent
  first, so a small theme can layer over a shared one. `check` reads the same
  chain, so an inherited layout is no longer reported as missing.
- **Incremental watch.** `fus serve` plans every watcher burst instead of
  rebuilding blindly: a burst that cannot reach the output runs nothing at all,
  a changed static file is copied to its own output path, and everything else
  goes through the cached build. `git commit`, editor swap files and
  `node_modules` no longer cost a scan. The decision lives in
  `plan_rebuild` (`src/serve/watch.mbt`) and is unit-tested; the live-reload
  version now hashes the manifest *and* the fast-copy stamp, so a stylesheet
  edit still reloads the browser.

## Recently done (0.1.10)

- **Concurrent builds no longer race on directories.** `ensure_dir` uses one
  recursive `mkdir` that tolerates a directory another task created; a file at
  the target path still fails.
- **`clean` protects sources.** A `dest` that resolves to `content`, `_layouts`,
  `_includes`, `_data`, `static`, the theme directory or the config file is
  refused instead of deleted.
- **`init` keeps existing sites.** `init`/`new` refuse to overwrite a scaffold
  unless `--force` is passed; embedders keep the idempotent `init_site` entry
  point.
- **The dev server answers `HEAD` correctly.** Responses are planned before
  sending, so `HEAD` carries the same headers as `GET` without a body; real
  HTTP tests cover GET, HEAD and 404.
- **CI covers the gaps.** Added a Windows job plus checks for all five config
  formats, paths with spaces and Unicode, and the 400-page incremental-cache
  benchmark.

## Recently done (0.1.9)

- **Readmes in five languages.** `README.md` is the English page at the
  repository root; `docs/i18n/` holds Simplified Chinese, Japanese, French and
  German versions, all linked from the same switcher line.
- **Strict CLI parsing.** Unknown options, missing values and invalid ports
  exit `1` instead of being silently ignored; `--root=X` works, relative
  `--config` resolves against `--root`, and positional arguments can appear on
  either side of flags.
- **Finer incremental cache.** The manifest keeps a shared signature and an
  aggregate signature that excludes page bodies, so a prose edit re-renders
  only that page. Paginated pages are cached, and assets are hashed from their
  bytes rather than mtime.
- **Build diagnostics.** Template render failures are reported in the build
  summary with the page name, and the dev-server watcher coalesces a save's
  burst of filesystem events.
- **A smaller build loop.** `site.mbt` was split into focused pipeline files;
  the English and translated performance docs now describe the two-signature
  cache and current measured timings.

## Recently done (0.1.8)

- **A config is required, and `content/` is no longer optional in practice.**
  A missing or unparseable config used to fall back to defaults, and a missing
  content directory still produced a zero-page build that exited `0`. Both now
  fail with exit code 1 and the same message `check` reports. `srcDir` defaults
  to `content`, so a fresh site needs only `fus.config.yaml` and `content/`.
- **Output generators run by default.** `sitemap`, `rss`, `robots`, `jsonfeed`
  and `llms` no longer need a `plugins` key; `plugins: []` turns them all off
  and `minify` stays opt-in because it rewrites the bytes of every page and
  asset. A generator never
  overwrites a file the site already publishes, and generators that need
  absolute links are skipped when `site.url` is unset.
- **Page titles are not doubled.** A page without front matter inherits the
  site title; the shell no longer suffixes it with itself.

## Recently done (0.1.7)

- **`fus theme eject` writes the built-in theme as files.** The compiled theme
  had no editable copy: a site could override one slot, but owning all of it
  meant hand-writing six templates. `fus theme eject` now writes `base`,
  `post`, `head`, the four include slots, the stylesheet and a `README.md` under
  `themes/fus` (or `DIR`). The copy renders byte-for-byte what the compiled
  theme renders, because the build exposes `page.seo` and the ejected shell reads
  it instead of rebuilding canonical URLs and JSON-LD in template syntax. An
  existing copy is never replaced without `--force`: it is the site's file, not
  Fus's.

## Recently done (0.1.6)

- **`fus new` starts on the built-in theme.** The scaffold used to write its own
  `base.jinja`, `post.jinja` and `static/style.css`. Those files silently
  replaced the compiled theme, so a fresh project had no canonical link, Open
  Graph tags, JSON-LD or theme stylesheet — the very output 0.1.5 added. The
  scaffold now uses the built-in theme and writes one `_layouts/head.jinja`,
  which adds a tag to a slot without taking over the document. A site that wants
  the old shape still just writes `_layouts/base.jinja`.

## Recently done (0.1.5)

- **The example site lives in `examples/`.** `examples/sample` is the site the
  docs point at; `examples/fresh` is the byte-for-byte output of `fus new`, and
  CI re-scaffolds into a temporary directory and diffs it, so the two cannot
  drift apart. Both are scaffold output — the check is what keeps `init` and the
  committed copy identical.
- **Build order is lexicographic, and feeds read as timelines.** Sorting strings
  with `Array::sort()` orders by length, so `b.md` came before `aa.md` and every
  generator repeated that order. `collect_files` now compares character by
  character, and the RSS and JSON feeds sort newest first instead of echoing
  build order.
- **The example site and the `init` scaffold are the same site again.** Both now
  link the stylesheet, fall back to the page description, use the `_data` author,
  and carry a working pagination link.
- **The built-in theme writes the search metadata.** `base` emits one `hreflang`
  link per real translation (plus `x-default`), Open Graph and Twitter tags, and a
  JSON-LD block whose `@type` follows the page: `WebSite` for a language root,
  `BlogPosting` for a dated page, `CollectionPage` for a paginated listing.
  Values come from `page.*` and `site.*`; `<`, `>` and `&` are escaped inside the
  script so a title cannot close it. A page that exists in one language declares
  no alternates, and a page whose translation fell back to a home page is not
  advertised as one.

## Recently done (0.1.4)

- **The built-in layouts are compiled.** `templates/*.mtpl` go through
  `justjavac/template` at build time, so rendering a page parses no template.
  The output is byte-for-byte what the Jinja source produced.
- **The shell is five slots.** `head`, `header`, `menu`, `footer` and
  `pagination` each resolve on their own, so a site replaces one fragment
  instead of copying `base`. The extension of the file picks the engine.
- **Generators can be overridden.** A template named after a generator
  (`_includes/sitemap.jinja`, `_includes/rss.liquid`, ...) owns that output file
  and receives `site`, `base`, `pages` and the generator-specific keys.
  `fus check` warns when the template exists but its generator is not enabled.
- **A page body uses the engine of its own file.** `.liquid` pages were parsed by
  Jinja and failed on `{% assign %}`; `.jinja` pages broke under
  `templateEngine: liquid`. The extension now decides, exactly as it does for
  layouts and includes.
- **`assetBase` reaches the built-in theme.** The stylesheet, the site title,
  the nav and the pagination links are prefixed with `page.root`; before, a site
  served under `/sub` linked `/style.css` and `/`.
- **A trailing slash in `site.url` no longer doubles.** `https://example.com/`
  produced `//about/` in the sitemap, the feeds, `llms.txt`, `robots.txt` and the
  canonical link.
- **A fully cached rebuild keeps `style.css`.** The stylesheet was claimed only
  when a page actually rendered, so the second build treated it as stale output
  and deleted it.
- **`fus check` follows includes into includes**, reports a generator template
  placed in `_layouts` as well as `_includes`, and turns a theme path the
  platform cannot represent (`D:/...` on Windows) into a normal error instead of
  an abort.
- **Smaller fixes.** A listing with a single page no longer renders an empty
  `<nav class="pagination">`; the SEO docs say which tags the theme emits and
  which the pipeline does not.

## Recently done (0.1.3)

- **A site that defines `globals` builds again.** `config.globals.config` held
  the very map that held it, so serialising the config walked a cycle and the
  process died (exit 139) on every site using `globals:`. The nested view is now
  a copy.
- **`replace` means replace.** Five places where a value can repeat — the `json`
  filter's `<`, `>`, `&`; heading slugs with entities; numeric separators such as
  `1_000_000`; custom `date` tokens; permalink placeholders — rewrote only the
  first match.
- **A generated URL follows the last path segment.** `to_url` appended a slash
  to a bare `index.html` and to assets, so pages linked `/images/logo.png/`.
- **Stale output is deleted.** The cache manifest tracked only `.html`, so a
  removed asset or a disabled generator's `feed.xml` stayed in the output folder.
- **Both feeds agree on what an article is.** JSONFeed got the index-page
  exclusion RSS already had, and its items carry absolute URLs.
- **`fus check` resolves page URLs the way a build does**, so a multi-language
  site's default-language pages are no longer reported as duplicates.
- **The dev server sends `Content-Type`**, answers a directory URL without a
  trailing slash with a redirect, and returns `HEAD` responses without a body
  instead of dropping the connection.
- **`fus clean` refuses a `dest` that resolves to the site root or a source
  directory**, and a `dest` inside the content root no longer hides the content
  it contains.
- **Smaller fixes.** Same-second asset edits are noticed; `--port abc` warns
  instead of serving on port 0; `init --root X` no longer creates `./--root`;
  `init` keeps an existing site unless `--force` is passed; the scaffold declares
  `lang="en"` and dates in English; `robots.txt` names a
  sitemap only when the build writes one; the bundled themes pass JSON-LD
  through the `json` filter instead of double-escaping it.
- **Language names cover script variants.** `display_name` knows `zh-Hans` and
  `zh-Hant`, so a site that lists one without `names` shows `繁體中文` rather
  than `ZH-HANT`.

## Recently done (0.1.2)

- **Feeds no longer list index pages.** The RSS/JSONFeed filter compared a
  directory URL against `index.html`, so the home page and every archive
  listing were included; it now skips pages whose source file is `index`.
- **The command table is a library.** It moved out of the executable into
  `justjavac/fus/cli`, so `parse_command` and `dispatch` can be tested and
  embedded without importing a main package; `src/fus` holds `main` only.

## Recently done (0.1.1)

- **Published on mooncakes.** `moon install justjavac/fus` puts `fus` on
  `PATH`; embedders add `justjavac/fus` and set `supported_targets = "native"`.
- **A README per package.** Every package documents what it owns, so the
  registry page and `moon doc` explain the boundary instead of only the facade.

## Recently done (0.1.0)

- **One package per concern.** The single flat package became `core`, `formats`,
  `markdown`, `engine`, `content`, `config`, `build` and `check`, with
  `justjavac/fus` re-exporting them as a facade. See
  [overview.md](overview.md#packages).
- **Formats and engines are registries.** `FormatRegistry`, `ContentRegistry`
  and `TemplateEnv::register` replace hard-coded lists, and `build_site_with`
  accepts all three. Adding a format or engine no longer edits the pipeline
  ([extending.md](extending.md)).
- **One executable, native only.** `src/cmd/fus` and `src/cmd/fus-wasm` are
  gone; `src/fus` owns the command table and the dev server. No wasm backend.
- **Real parsers instead of hand-written ones.** `moonbit-community/yaml`,
  `moonbit-community/toml` and `moonbit-community/cmark` replaced the YAML
  subset and the Markdown subset, so anchors, Setext headings, reference links,
  HTML blocks and TOML all work.
- **Two template engines.** `bobzhang/minijinja` is the default and
  `moonbit-community/liquid` handles `.liquid` files.
- **`.vto` removed.** Templates are `.jinja` / `.j2` / `.liquid`; Vento is no
  longer implied anywhere.
- **Fixed a self-referential context.** `set(ctx, "site", ctx)` shared one map,
  which made any deep copy (template engine, JSON serialisation) overflow the
  stack.
- **Cache correctness across pages.** The global key now covers the merged
  config, the theme defaults and every page body, so editing one page no longer
  leaves a stale title in a list on another page; HTML from deleted pages is
  removed instead of staying publicly reachable.
- **Linear text scans.** `@core.char_at` was `to_array()[i]`, which re-decoded
  the whole document per character: a 30-page build spent 12 s in the minifier
  and the heading-anchor pass. Char access is O(1) now and both passes scan once,
  taking that build from 17 s to ~0.6 s. `minify` also runs before the write, so
  each page is written once instead of twice.
- **Reported timings were 1000× too small.** `@env.now()` is milliseconds and
  was divided by 1e6, so every build printed `in 0 ms`.

## P1 — formats

- **`moonbit-community/mermaid` does not install on Windows.** `moon add`
  downloads it, then fails with `os error 123` while materialising files. Worth
  retrying on another platform before wiring it in; it would back a
  `{% mermaid %}` block or a `mermaid` code-fence renderer.
- **`moonbit-community/ini` is unused.** `IniFile` keeps its sections private,
  so an arbitrary INI file cannot be converted to JSON. Fus parses INI itself
  (~40 lines). Swap back if upstream exposes `sections()`.
- **More engines.** Nunjucks, Handlebars or Pug behind
  `TemplateEngine::custom`, with no pipeline change required.
- **A page format cannot read front matter.** `ContentFormat.render` receives the
  templated body only. A format that needs structured data (CSV, JSON pages)
  must parse it from the body or wait for a `render_with_context` variant.

## P2 — build and performance

- **Image processing beyond the intrinsic size.** `imageDimensions` writes what
  the header already says; resizing or converting would need a codec, which the
  build deliberately does not link.
- **An extension API for generators.** Formats and engines are extensible;
  output generators are not, and that is now the stated design rather than an
  omission. `generate` switches the seven built-in ones on and off, a generator
  template replaces a whole file, and anything else is published from
  `static/`. There is no registry and no code is loaded at build time.

## Candidate dependencies

Allowed by project policy: `moonbitlang/*` and `moonbit-community/*` modules.

| Need | Candidate | Status |
| --- | --- | --- |
| YAML | `moonbit-community/yaml` | in use |
| TOML | `moonbit-community/toml` | in use |
| Markdown | `moonbit-community/cmark` | in use |
| Jinja engine | `bobzhang/minijinja` | in use |
| Liquid engine | `moonbit-community/liquid` | in use |
| INI | `moonbit-community/ini` | rejected, no section enumeration |
| Mermaid diagrams | `moonbit-community/mermaid` | blocked, install fails on Windows |
| JSON | `moonbitlang/core/json` | in use |
| HTTP | `moonbitlang/core/async/http` | in use |

Swapping a parser changes behaviour, so each swap ships with the existing
blackbox tests plus a corpus check against the new module's own test suite.

## Explicitly not planned

- **A wasm backend.** The HTTP server and file watcher have no wasm build, and
  `moon run` on the native target is fast enough for CI. A wasm build would need
  target-specific files and conditional imports for no practical gain.
- **A JavaScript runtime in templates.** No arbitrary JS in expressions: the
  expression language is whatever the engine implements.
- **Parallel page rendering.** The async runtime is single-threaded and
  cooperative, so a task per page would add scheduling between CPU-bound renders
  and no throughput. The I/O a build actually waits on is already parallel:
  rendered documents are written in batches through the IO worker pool.

## Known limits

- `set` copies maps to avoid self-reference, which costs an allocation per
  context extension. Acceptable at page scale; revisit if profiling disagrees.
- Both engines run before Markdown, so a value that contains Markdown syntax is
  parsed as Markdown.
