# build

The build pipeline and its incremental cache.

Import as `justjavac/fus/build`.

`make_options(root, config?, dest?, force, drafts, quiet)` builds the options
struct; `build_site(options)` runs the pipeline and returns `BuildResult`
(`pages`, `generated`, `assets`, `skipped`, `writes`, `elapsed_ms`).

The pipeline: scan sources → split front matter → render templates → Markdown →
layout → collections and pagination → copy assets → write changed files → remove
stale outputs → run the built-in generators (`sitemap`, `rss`, `jsonfeed`,
`robots`, `llms`, `minify`).

`build_site_with(options, formats, contents, env?)` takes registries, so a host
can add a data format, page format or template engine without editing Fus.

Caching: a manifest stores a global hash (config, theme, every page) and a hash
per output. Unchanged outputs are skipped, and pages deleted from the source have
their old files removed. `Page` carries `src`, `dest`, `url`, `data`, `body`,
`html`, `output`, `paginated` and `skip`.
