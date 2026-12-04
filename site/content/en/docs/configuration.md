---
title: Configuration
description: Every fus.config.yaml key, its default and what it affects.
layout: doc
nav: docs
doc: configuration
---
# Configuration

Fus reads `fus.config.yaml` from the site root. `.yml`, `.json`, `.toml` and
`.ini` are accepted too; the format follows the extension.

```yaml
site:
  title: My Fus Site
  description: Built with MoonBit
  url: https://example.com

srcDir: content
dest: _site
layouts: _layouts
includes: _includes
dataDir: _data
static: static
layout: base
permalink: /:path/
paginate: 3
plugins: [sitemap, robots]
```

Only keys that differ from the defaults need to be set. The block above lists
every common key explicitly so the table below has a reference point.

## Keys

| Key | Type | Default | Meaning |
| --- | --- | --- | --- |
| `site` | map | `{}` | Metadata exposed to templates as `site` |
| `assetBase` | string | `""` | Prefix for static asset URLs (CSS, JS, icons), e.g. `/fus` |
| `theme` | string | `fus` | Theme name (`themes/<name>`), path, or `none` for no theme; see [Themes](../theme/) |
| `globals` | map | `{}` | Extra globals; `globals.config` holds the raw config |
| `srcDir` | string | `content` | Directory scanned for pages and data |
| `dest` | string | `_site` | Output directory |
| `layouts` | string | `_layouts` | Layout directory |
| `includes` | string | `_includes` | Include directory |
| `dataDir` | string | `_data` | Data file directory |
| `static` | string | `static` | Assets copied verbatim |
| `layout` | string | `""` | Default layout for pages without `layout` |
| `permalink` | string | `/:path/` | URL template |
| `templateEngine` | string | `minijinja` | Default engine: `minijinja` or `liquid` |
| `paginate` | int | `0` | Default page size for archive pages |
| `pageExtensions` | array | `md, markdown, html, htm, jinja, j2, liquid` | Extensions treated as pages |
| `ignore` | array | `_site`, `.git`, `.fus-cache`, `_build`, `node_modules`, `.DS_Store` | Prefixes skipped while scanning |
| `plugins` | array | `sitemap, rss, robots, jsonfeed, llms` | Generators to run; `[]` turns them all off, `minify` is opt-in |
| `i18n` | map | — | Languages of a multi-language site |

## Order of precedence

1. Built-in defaults
2. The configuration file
3. Command-line flags (`--dest`, `--config`, `--force`, `--drafts`, `--quiet`)

The file itself is required: `build`, `check`, `serve` and `run` stop with an
error when it is missing, empty or unparsable. Every key inside it has a
default, so a file with a `site:` block next to a `content/` directory is a
complete site.

## Permalinks

`permalink` is a template expanded per page:

| Placeholder | Replaced with |
| --- | --- |
| `:path` | Source path without extension (`index` becomes empty) |
| `:slug` | `slug` field, or the file name |
| `:collection` | Directory name |
| `:title` | Slugified title |
| `:date`, `:year`, `:month`, `:day` | Date parts |

A value of `false` or `none` skips the page entirely. A page can override the
site template with its own `permalink` front matter.

## Built-in plugins

Plugins are output writers compiled into the binary. Fus has no third-party
plugin registry and does not load code at build time.

All of them run by default except `minify`, so `plugins` narrows that set;
`plugins: []` turns every generator off.

| Name | Output |
| --- | --- |
| `sitemap` | `sitemap.xml`, using `site.url` |
| `rss` / `feed` | `feed.xml` (RSS 2.0) |
| `jsonfeed` | `feed.json` (JSON Feed 1.1) |
| `robots` | `robots.txt`; the sitemap line is added when `sitemap` runs and `site.url` is set |
| `llms` | `llms.txt` (plain-text index) and `llms-full.txt` (raw page bodies) |
| `minify` | Collapse whitespace in `.html`, leaving `<pre>` intact; opt-in, because it rewrites every page |

Two situations write nothing, and both are reported. A file the site already
publishes under the same name wins — `static/robots.txt` is served as written
and the `robots` plugin is skipped. And without `site.url`, `sitemap`, `rss` and
`jsonfeed` are skipped, because they are built from absolute links.

## Language settings

```yaml
i18n:
  default: en
  languages: [en, zh]
  names:
    en: English
    zh: 中文
```

The default language is served at the site root; every other language gets a
`/<code>` prefix. See [Multi-language sites](../i18n/) for the directory layout and
the fields each page receives.
