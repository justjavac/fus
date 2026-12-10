# Build pipeline: stage and owner

The stage names below are the labels `FUS_DEBUG=1` prints. Use them to map a
slow or failing step to the package that owns it.

| Stage (debug label) | What happens | Owner |
| --- | --- | --- |
| `config loaded` | Discover and parse `fus.config.*`, merge theme defaults, normalise paths and generators | `src/config` |
| `loading layouts` | Load site layouts/includes into the `TemplateEnv`; compiled theme layouts stay in the binary | `src/build/site_input.mbt`, `src/engine`, `src/theme` |
| `loading data` | Parse `_data/*` with the `FormatRegistry` and merge into the base context | `src/build/site_input.mbt`, `src/formats` |
| (scan, no label) | Collect pages and assets, split language prefixes, apply ignore rules, resolve permalinks | `src/build/scan.mbt` |
| (taxonomies, no label) | Derive taxonomy pages from scanned pages before the aggregate hash | `src/build/taxonomy.mbt` |
| (asset plan, no label) | Fingerprint/copy plan, image dimensions; must precede rendering | `src/build/asset_plan.mbt` |
| `computing cache` | Build `shared_hash` and `aggregate_hash`, compare manifest | `src/build/site.mbt`, `src/build/site_cache.mbt`, `src/build/cache.mbt` |
| `rendering pages` | Build collections and language index, render body + shell, minify, rewrite asset URLs, write if changed | `src/build/site.mbt`, `src/build/site_render.mbt`, `src/content`, `src/markdown` |
| `pagination` | Render extra pages from `paginate` slices with their own cache keys | `src/build/site.mbt`, `src/build/collections.mbt` |
| `assets` | Copy static assets, including compiled theme assets when `base` still comes from the binary | `src/build/site_assets.mbt`, `src/theme` |
| `alternate outputs` | Write `.md` / `.txt` mirrors when configured | `src/build/site.mbt` |
| `generators` | sitemap, feeds, robots, llms, search, minify; skip paths already claimed by the site | `src/build/generate.mbt`, `src/config/config.mbt` |
| `removing stale outputs` | Delete manifest entries not claimed by this build | `src/build/site.mbt` |
| `writing manifest` | Persist hashes and output hashes to `.fus-cache/manifest.json` | `src/build/cache.mbt` |

## Invariants between stages

- Taxonomy pages are added **before** the aggregate hash: a changed tag must
  invalidate the tag page and the tagged page together.
- The built-in stylesheet is written when the compiled `base` is still in use,
  even on a fully cached build. A fully cached render is not evidence that the
  file is unused; the stale-output pass would otherwise delete a live CSS file.
- A template that fails to compile renders as an HTML comment. The build
  collects those into a warning naming the page; do not silently accept them.
- Warnings are returned in `BuildResult`; only `src/main.mbt` prints to stdout,
  through `cli`.
