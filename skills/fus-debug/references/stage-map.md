# FUS_DEBUG stage labels

`FUS_DEBUG=1 moon run src -- build --root <site>` prints each stage with a
duration. `@env.now()` is milliseconds; the timing code does not divide it.

| Label | Stage | First files to inspect |
| --- | --- | --- |
| `config loaded` | Config discovery/parse | `src/config/config.mbt`, `src/formats/formats.mbt` |
| `loading layouts` | Site layouts/includes into `TemplateEnv` | `src/build/site_input.mbt`, `src/engine/`, `src/theme/` |
| `loading data` | `_data` parsing and merge | `src/build/site_input.mbt`, `src/formats/` |
| `computing cache` | Shared + aggregate hashes, manifest lookup | `src/build/site.mbt`, `src/build/site_cache.mbt`, `src/build/cache.mbt` |
| `rendering pages` | Body render, shell, minify, asset URL rewrite, writes | `src/build/site_render.mbt`, `src/content/`, `src/markdown/`, `src/engine/` |
| `pagination` | Slice pages after `paginate` | `src/build/site.mbt`, `src/build/collections.mbt` |
| `assets` | Static copy, theme assets | `src/build/site_assets.mbt`, `src/build/asset_plan.mbt`, `src/theme/` |
| `alternate outputs` | `.md` / `.txt` mirrors | `src/build/site.mbt` |
| `generators` | sitemap, feeds, robots, llms, search, minify | `src/build/generate.mbt` |
| `removing stale outputs` | Delete manifest entries not claimed this build | `src/build/site.mbt` |
| `writing manifest` | Persist hashes and output hashes | `src/build/cache.mbt` |

Stages without a label still matter: page/asset scan (`src/build/scan.mbt`)
happens between `loading data` and `computing cache`; taxonomies
(`src/build/taxonomy.mbt`) are added before the aggregate hash. A change in
taxonomy output therefore invalidates both the tag pages and the pages that
carry the tag.

## Interpreting timing

- A slow `rendering pages` stage usually means too many pages are missing the
  cache. Check whether the aggregate hash contains a body, or whether a
  fingerprinted asset changed on every build.
- A slow `assets` stage with no page rewrites is usually file I/O, not
  rendering. Asset hashes come from bytes, so `touch` should not invalidate.
- A build that reports `0 writes` is healthy; `write_if_changed` suppresses
  byte-identical writes independently of the render cache.
