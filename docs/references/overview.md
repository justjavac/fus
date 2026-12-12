# Overview

What the CLI runs, how the packages fit together, and what a build produces.

## One executable, layered packages

`src` — the module root — is the only executable, and it holds just `main`. Being
the root package is what lets the published package install as
`justjavac/fus` rather than `justjavac/fus/fus`. The command table — parsing,
help text and `dispatch` — is a library too (`src/cli`), so embedders can run
exactly what the binary runs. Scaffolding, validation, cleaning and the dev
server are separate packages as well.

Everything except `main` is a library package with one job. Dependencies point in
one direction only, so a format or engine can be added without touching the
pipeline:

```text
core        Json values, text, paths, filesystem helpers
formats     → core                          YAML/JSON/TOML/INI/CSV/TSV and front matter
highlight   → core                          fenced code blocks → hl-* spans
i18n        → core                          translation catalogues, prefixes
markdown    → core, highlight               Markdown → HTML, heading anchors
engine      → core, formats, markdown       template engines + site filters
content     → engine, formats, markdown     page formats, body pipeline
config      → content, core, engine, formats, i18n, theme
theme       → core, template                the theme compiled into the binary
build       → config, content, core, engine, formats, i18n, theme
check       → build, config, content, core, formats, theme
cli         → build, check, config, core, theme   command table, help, dispatch
serve       → build, config, core           HTTP server + watcher
root        → cli, serve                    the executable: `main` only
```

Running from a checkout installs nothing globally: `moon run src -- <command>`
compiles the packages and runs the executable. End users install the published
package once with `moon install justjavac/fus`. The build targets the native
backend only, which is what gives `serve` a real HTTP server and debug builds a
fast filesystem.

### Packages

| Package | Contents |
| --- | --- |
| `justjavac/fus` | The executable, and the module root: `main` calls `@cli.dispatch` and hands a `Serve` outcome to `justjavac/fus/serve` |
| `justjavac/fus/api` | Facade: re-exports the public API of every subpackage through `pub using` |
| `justjavac/fus/core` | `Json` helpers (`jstr`, `jobj`, `get`, `set`, `merge`), text and path utilities, `collect_files`, `write_if_changed` |
| `justjavac/fus/formats` | `FormatRegistry` + YAML/JSON/TOML/INI/CSV/TSV parsers, `split_front_matter` |
| `justjavac/fus/highlight` | fenced-code tokenizer: `highlight_code`, `highlight_html` |
| `justjavac/fus/markdown` | `render_markdown` (cmark), heading anchors and highlighting |
| `justjavac/fus/engine` | `TemplateEnv`, `TemplateEngine`, the two built-in engines, six site filters |
| `justjavac/fus/content` | `ContentRegistry` (page formats) and `render_body` |
| `justjavac/fus/i18n` | translation catalogues, language prefixes, display names |
| `justjavac/fus/config` | `Config`, `load_config`, config file discovery |
| `justjavac/fus/theme` | the built-in theme: `.mtpl` layouts compiled by `justjavac/template`, the stylesheet, and the Jinja copy `theme eject` writes |
| `justjavac/fus/build` | `build_site`, `seo_of`, scanning, collections, pagination, cache, generators, theme resolution (`resolve_theme`, `page_shell`) |
| `justjavac/fus/check` | `check_site` and the `CheckReport` model |
| `justjavac/fus/cli` | `parse_command`, `parse_options`, `dispatch`, `init_site`, `init_site_with_force`, `eject_theme`, `build_command`, `check_command`, `clean_site`, help text |
| `justjavac/fus/serve` | HTTP server and file watcher |

`dispatch` returns an `Outcome` (`Done`, `Fail`, `Serve`); the `main` in
`src/main.mbt` turns that into an exit code or a server. Adding a command
touches `src/cli/command.mbt` only.

`justjavac/fus/api` itself holds no code. It exists so an embedder can depend on
one package (`@api.build_site`, `@api.TemplateEnv`) while the source stays split
by concern.

## Extension points

Three registries decide how a site is built, and each is a public value you can
pass to `build_site_with`:

| Registry | Decides | Add with |
| --- | --- | --- |
| `FormatRegistry` | how config, `_data` and front matter are parsed | `register(ext, parser)` |
| `ContentRegistry` | how a templated page body becomes HTML | `register(ContentFormat::new(...))` |
| `TemplateEnv` | how `{{ }}` is rendered | `register(TemplateEngine::custom(...))` |

See [extending.md](extending.md) for worked examples.

## Dependencies

Everything below the CLI stands on MoonBit core plus five community packages:

| Package | Used for |
| --- | --- |
| `moonbit-community/yaml` | YAML configuration, front matter and `_data` files |
| `moonbit-community/toml` | TOML configuration, front matter and `_data` files |
| `moonbit-community/cmark` | Markdown → HTML (CommonMark + GFM) |
| `bobzhang/minijinja` | Default template engine (Jinja2 syntax) |
| `moonbit-community/liquid` | Second template engine, selected by `.liquid` |

INI files are parsed by a small built-in reader, because
`moonbit-community/ini` does not expose its sections for enumeration
([roadmap.md](roadmap.md)).

## Build pipeline

`build_site` performs these steps in one pass:

1. Load configuration from `fus.config.yaml` / `.toml` / `.json` / `.ini`, with
   CLI overrides.
2. Register every layout and include with the template environment, hashing them
   into the global cache key.
3. Walk the source root, skipping ignored paths and output/cache directories.
4. Parse front matter and body from each page; copy static assets.
5. Read `_data` files into the site context.
6. Derive `collections.*` and generate pagination pages.
7. Render the page body with the template engine, then the content format.
8. Resolve `page.seo` — canonical, Open Graph, JSON-LD — and wrap each page in
   its layout chain, where the shell reads it.
9. Write only files whose content changed.
10. Run the enabled generators and write the cache manifest.

Templates run before Markdown so that a `{% for %}` loop can generate list items
or table rows that Markdown then parses as real blocks.

## Generated files

| Path | Source |
| --- | --- |
| `_site/` (or configured `dest`) | Finished site, ready to deploy |
| `.fus-cache/manifest.json` | Content hashes used for incremental builds |
| `sitemap.xml`, `feed.xml`, `feed.json`, `robots.txt`, `llms.txt`, `llms-full.txt` | Built-in generators; all but `llms-full.txt` are written by default, unless `generate` turns one off or `site.url` is missing |

See [caching.md](caching.md) for the manifest and [generators.md](generators.md) for
the generated feeds.

## Where to go next

- First run: [operations.md](operations.md)
- All flags: [commands.md](commands.md)
- Add a format or an engine: [extending.md](extending.md)
