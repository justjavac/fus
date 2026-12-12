---
name: fus
description: Build, run, check, serve, clean, inspect and debug Fus static sites from the command line. Use when creating a new site, running builds, validating a site, changing fus.config.yaml or fus.config.toml, writing Markdown/front matter and Jinja or Liquid templates, customizing, overriding or ejecting the built-in theme, checking which template or file formats are supported, adding a data format, page format or template engine, setting up collections or pagination, switching the built-in generators on or off, interpreting the incremental cache, finding out why a page was skipped, comparing generated output before and after a change, or troubleshooting a Fus build.
---

# Fus CLI manual

Fus is a static site generator for MoonBit. The CLI is a thin wrapper around the
same library used by `build_site`. End users install the published package with
`moon install justjavac/fus` and call `fus`; contributors run
`moon run src -- <command>` from the module root.

There is one executable, the module root `src`, built for the native backend
only, and it holds just `main`. Being the root package is what makes
`moon install justjavac/fus` install a `fus` binary. The command table
(`dispatch`), `init`, `check`, `clean` and the summaries are the `src/cli`
library; the watcher and HTTP server are `src/serve`. The rest is split into one
package per concern — `core`, `formats`, `markdown`, `engine`, `content`,
`config`, `build`, `check` — and `justjavac/fus/api` re-exports all of them for
embedders ([overview.md](references/overview.md)).

## Which file to read

Each chapter is one file in `references/`.

### Start here

| Chapter | What it holds |
| --- | --- |
| [Overview](references/overview.md) | What the CLI runs, package layout, build pipeline, generated files |
| [Operations](references/operations.md) | Requirements, the shortest working path, release artifacts |
| [Supported formats](references/formats.md) | Template engine, page/front matter/data/config formats, known gaps |

### Using the CLI

| Chapter | What it holds |
| --- | --- |
| [Commands](references/commands.md) | Every command and global option, with examples |
| [Configuration](references/configuration.md) | Every `fus.config.yaml` key, defaults and override order |
| [Caching and clean](references/caching.md) | `.fus-cache`, `--force`, reading build statistics |
| [Dev server](references/serve.md) | `serve`, watcher behaviour and backend limits |
| [Troubleshooting](references/troubleshooting.md) | Common failures and what to check first |

### Authoring a site

| Chapter | What it holds |
| --- | --- |
| [Content and front matter](references/content.md) | Directories, front matter fields, permalink placeholders, drafts |
| [Templates](references/templates.md) | Tags, expressions, filters, page fields, layouts, includes, escaping |
| [Themes and slots](references/configuration.md#themes) | Built-in theme, resolution order, `base`/`post`, five slots, `theme eject` |
| [Collections and pagination](references/collections.md) | `collections.*`, data files, `paginate` and `pagination` |
| [Multi-language sites](references/i18n.md) | `i18n` config, language directories, `page.strings`, switchers |
| [Generators](references/generators.md) | `sitemap`, `rss`, `jsonfeed`, `robots`, `llms` on by default; `search` and `minify` opt-in; the `generate` switches, overrides, collisions, `site.url` |

### Extending

| Chapter | What it holds |
| --- | --- |
| [Embedding Fus](references/embedding.md) | Library API: `build_site`, `check_site`, `TemplateEnv` |
| [Extending Fus](references/extending.md) | Add a data format, page format or template engine |
| [Roadmap](references/roadmap.md) | Open work, unsupported formats, candidate dependencies |

To change the CLI itself, read the root [README.md](../README.md), the
[contributor guide](../AGENTS.md) and the public API docs in `src/`.

## The shortest working path

```bash
fus init my-site
fus check --root my-site
fus run --root my-site --port 8000
```

From a checkout, prefix the same arguments with `moon run src --`.

`run` builds once and then serves with a watcher, so it needs no separate
`build`. Use `serve` when a script already says so; the two are the same.

## If you are an agent using this skill

Search this manual first when the user asks about a Fus command or a build
failure, then open the one or two chapters that fit. Do not guess option names
or configuration keys: [commands.md](references/commands.md) and
[configuration.md](references/configuration.md) are authoritative.

Rules that hold for every task:

1. Run commands from the module root, or pass `--root` with an absolute path.
2. Never hand-edit `_site/` or `.fus-cache/` — they are generated. Use `clean`.
3. Run `check` before reporting a build problem as fixed: it reports missing
   layouts, broken includes, duplicate permalinks, unclosed front matter and
   template errors without writing anything. It does render the site in memory,
   so it costs about an uncached build; `--no-render` keeps the structural-only
   pass.
4. A build summary of `0 writes, N cached` means success, not that nothing ran.
5. For an unknown token in `fus.config.yaml`, consult `configuration.md` before
   adding it; unknown keys are ignored rather than reported.
6. Pass `--json` to `check`, `build`, `version`, `clean`, `init`, `agent-init`,
   `pages`, `snapshot`, `diff` and `theme eject` when you need machine-readable
   results. Every one returns a single JSON object; warnings stay in an array.
7. Do not start `serve` or `run` just to inspect a build. Use `pages --json` to
   see what was scanned, and `snapshot`/`diff` to prove what changed.
8. `pages --explain PATH` takes a path relative to `srcDir` (`drafts/wip.md`, not
   `content/drafts/wip.md`) and exits `1` when no file matches, so an empty
   result is never mistaken for "nothing was skipped".

| When the user wants | Read |
| --- | --- |
| A new site or skeleton | [commands.md](references/commands.md#init) |
| A one-off build or a destination change | [commands.md](references/commands.md#build) |
| Live preview while editing | [commands.md](references/commands.md#run), [serve.md](references/serve.md) |
| Validate a site or gate CI | [commands.md](references/commands.md#check) |
| Machine-readable results for an agent | [commands.md](references/commands.md#build), [commands.md](references/commands.md#pages), [commands.md](references/commands.md#snapshot-and-diff) |
| Find out why a page was skipped | [commands.md](references/commands.md#pages) |
| Compare output before and after a change | [commands.md](references/commands.md#snapshot-and-diff) |
| Add managed agent instructions to a site | [commands.md](references/commands.md#agent-init) |
| Delete output or reset the cache | [commands.md](references/commands.md#clean), [caching.md](references/caching.md) |
| A config key or site metadata | [configuration.md](references/configuration.md) |
| A page URL or front matter field | [content.md](references/content.md) |
| A template tag, filter or page field | [templates.md](references/templates.md) |
| To change or override the built-in theme | [configuration.md](references/configuration.md#themes) |
| To edit the whole shell or own the theme files | [commands.md](references/commands.md#theme-eject), [templates.md](references/templates.md#metadata-in-layouts) |
| A `<head>` tag: analytics, fonts, verification | [configuration.md](references/configuration.md#shell-slots) |
| Canonical, `hreflang` or JSON-LD in a layout | [templates.md](references/templates.md#metadata-in-layouts) |
| Which engine or file format is supported | [formats.md](references/formats.md) |
| A new data format, page format or template engine | [extending.md](references/extending.md) |
| A blog index or tag pages | [collections.md](references/collections.md) |
| Feeds, sitemap or HTML minification | [generators.md](references/generators.md) |
| A stale or apparently unchanged build | [caching.md](references/caching.md) |
| An error message | [troubleshooting.md](references/troubleshooting.md) |
| Calling Fus from MoonBit code | [embedding.md](references/embedding.md) |

## Vocabulary

| Term | Meaning |
| --- | --- |
| root | Site directory containing `fus.config.yaml` or `fus.config.toml` |
| source | Directory scanned for pages, configured by `srcDir` |
| page | One content file plus its merged front matter |
| layout | Template wrapping a page; layouts may chain |
| collection | Named, sorted list of pages derived from front matter |
| permalink | Template for a page's public URL |
| manifest | `.fus-cache/manifest.json`, the incremental cache index |
| theme | Layouts, includes, data and static defaults; `fus` is compiled into the binary |
| slot | A named fragment of the compiled `base` — `head`, `header`, `menu`, `footer`, `pagination` — that a site file can replace |
| eject | Copy the compiled theme into `themes/<name>` as editable, manually synced files |
| engine | Template engine: `minijinja` (Jinja2 syntax, the default) or `liquid`, chosen per file by extension |
| registry | A public table of parsers, page formats or engines; pass it to `build_site_with` instead of editing the pipeline |
