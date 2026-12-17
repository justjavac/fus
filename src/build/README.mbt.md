# build

The build pipeline and its incremental cache.

Import as `justjavac/fus/build`.

`make_options(root, config?, dest?, force, drafts, quiet)` builds the options
struct; `build_site(options)` runs the pipeline and returns `BuildResult`
(`pages`, `generated`, `assets`, `skipped`, `writes`, `warnings`,
`template_errors`, `elapsed_ms`). `assets` counts the planned assets, so it is
stable on a cached rebuild; `writes` is the work that run did. A page whose
template failed to compile is listed in `template_errors` and also reported in
`warnings`.

The pipeline: scan sources → split front matter → render templates → Markdown →
layout → collections and pagination → copy assets → write changed files → remove
stale outputs → run the built-in generators (`sitemap`, `rss`, `jsonfeed`,
`robots`, `llms`, `minify`).

`build_site_with(options, formats, contents, env?)` takes registries, so a host
can add a data format, page format or template engine without editing Fus.

Themes: `resolve_theme(config)` decides between the theme compiled into the
binary, a directory on disk and no theme; `page_shell` decides what wraps a
page. Both the build and `justjavac/fus/check` call them, so the two can never
disagree about whether a page has a shell.

Caching: a manifest stores a global hash (config, theme, every page) and a hash
per output. Unchanged outputs are skipped, and pages deleted from the source have
their old files removed. `Page` carries `src`, `dest`, `url`, `data`, `body`,
`html`, `output`, `paginated` and `skip`.

Bundles: `plan_bundles(config, roots, taken)` resolves the `bundles:` list into
output text and diagnostics, rewrites relative CSS `url()`/`@import` references
to the output directory, and is shared by the build and `check` so the asset
count and the refused bundles cannot drift. `bundle_target` is the output name
with `assetHash` applied.
