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
generate:
  search: true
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
| `ignore` | array | `_site`, `.git`, `.fus-cache`, `_build`, `node_modules`, `.DS_Store`, `AGENTS.md` | Prefixes skipped while scanning |
| `generate` | bool or map | `sitemap, rss, jsonfeed, robots, llms` | Switches for the built-in generators: a key turns one on or off, `false` turns them all off |
| `taxonomies` | array | `[]` | Front-matter list fields that produce term and index pages |
| `assetHash` | bool | `false` | Rename CSS and JavaScript to `name.<hash>.ext` and rewrite the links |
| `bundles` | array | `[]` | Concatenate CSS/JavaScript files from `static/` into one output; see below |
| `imageDimensions` | bool | `false` | Add `width`/`height` to local `<img>` tags, read from the image header |
| `alternateOutputs` | array | `[]` | Extra representations written next to each page: `md`, `txt` |
| `docsVersions` | array | `[]` | Version directories under `docs/` for a version switcher |
| `docsLatest` | string | `""` | Version the switcher marks current; defaults to the last entry |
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

## Built-in generators

Generators are output writers compiled into the binary. The set is closed:
there is no third-party registry and no code is loaded at build time.

`generate` holds one switch per generator. A key you leave out keeps its
default, so `generate: { search: true }` adds the search index to the standard
set and `generate: false` turns every generator off. `search` and `minify` are
off by default: the first writes a second copy of every page body, the second
rewrites the bytes of every page and of every copied stylesheet and script. `feed` is still accepted as another name of `rss`.

| Name | Output |
| --- | --- |
| `sitemap` | `sitemap.xml`, using `site.url` |
| `rss` / `feed` | `feed.xml` (RSS 2.0) |
| `jsonfeed` | `feed.json` (JSON Feed 1.1) |
| `robots` | `robots.txt`; the sitemap line is added when `sitemap` runs and `site.url` is set |
| `llms` | `llms.txt` (plain-text index) and `llms-full.txt` (raw page bodies) |
| `search` | `search.json`, one document per page: `url`, `title`, `description`, `lang`, `tags`, `body` |
| `minify` | Collapse whitespace in `.html`, leaving `<pre>` intact, and shrink copied `.css`/`.js`; opt-in, because it rewrites every page and asset |

Two situations write nothing, and both are reported. A file the site already
publishes under the same name wins — `static/robots.txt` is served as written
and the `robots` generator is skipped. And without `site.url`, `sitemap`, `rss`
and `jsonfeed` are skipped, because they are built from absolute links.

### Upgrading from 0.1

0.1 sites selected generators with a list. `plugins: [sitemap, robots]` still
builds and still means exactly the names it lists, but `fus build` and
`fus check` now print a deprecation warning. The switch block overrides the
defaults rather than enumerating them, so the same set is written by turning
off what the list left out:

```yaml
generate:
  rss: false
  jsonfeed: false
  minify: false
```

## Taxonomies

`taxonomies` names the front-matter fields that behave as tags. For each name,
`fus build` derives pages from the pages that carry it:

| Output | From |
| --- | --- |
| `/<name>/` | index of every term, with a count |
| `/<name>/<term>/` | every page filed under one term |
| `/<lang>/<name>/…` | the same two, under a language prefix |

```yaml
taxonomies: [tags, categories]
```

```yaml
---
title: Build caching
tags: [moonbit, build]
---
```

A value may be a single string or a list, and the label keeps its original
spelling while the URL uses the slug (`MoonBit 0.6` → `/tags/moonbit-0-6/`).
Generated pages are ordinary pages in every other respect: they take the site
layout, appear in the page count, and are cached like any other. Each page also
gets `page.taxonomies`, a map from taxonomy name to the terms it carries:

```jinja
{% for term in page.taxonomies.tags %}
  <a href="{{ page.base | safe }}{{ term.url | safe }}">{{ term.label }}</a>
{% endfor %}
```

The default is `[]`, so nothing is generated unless the site asks for it.

## Fingerprinted assets

```yaml
assetHash: true
```

With `assetHash` on, every `.css` and `.js` file under `static/` is written as
`name.<hash>.ext`, where the hash is the first eight characters of the file's
content hash, and every `/<path>` reference to it in the rendered HTML is
rewritten to match. Long-lived cache headers then become safe: a changed file
gets a new name, an unchanged one keeps its URL.

Other file types are copied unchanged — their names are usually part of their
meaning (`favicon.ico`, `CNAME`) or are resolved by a loader the build does not
see. Off by default, because it changes every output path.

## Bundles

```yaml
bundles:
  - output: app.css
    files: [reset.css, theme.css]
    minify: true
  - output: app.js
    files: [nav.js, app.js]
```

`output` is a path under the output directory; `files` are paths under
`static/` (or the theme's `static/`, or a non-page file in the content root),
concatenated in the order listed. The sources are still published unchanged, so
a page may keep linking one of them; point the page at `/app.css` to use the
bundle.

`minify` defaults to whether the `minify` generator is on. Each part is minified
before it is joined, so a JavaScript line break stays a boundary between files.
With `assetHash` on, the bundle is fingerprinted like any other asset and the
links follow.

A bundle is refused — an error in `check`, a warning and a skip in `build` —
when an input is missing, when the output would overwrite a file the site
already publishes, or when a JavaScript input uses `import`/`export` (modules
cannot be concatenated).

Relative `url(...)` and `@import` references in CSS are rewritten for the
output's directory, so a stylesheet from `css/` can be bundled at the root or
under `assets/`: `url(../img/bg.png?v=1)` becomes `url(img/bg.png?v=1)` or
`url(../img/bg.png?v=1)`. Query and fragment tails and the quote style are kept;
root-relative, protocol, `data:` and `#fragment` URLs are left alone.

## Image dimensions

```yaml
imageDimensions: true
```

Local `<img>` tags get intrinsic `width` and `height` attributes read from the
image header, which reserves the space before the file loads and keeps the page
from jumping. PNG, JPEG, GIF, WebP and BMP are read; no codec is involved, so the
build stays a single native binary and no image is decoded. Remote URLs
(`https://…`), `data:` URIs and files the build cannot find are left untouched.

## Alternate outputs

```yaml
alternateOutputs: [md, txt]
```

Pages get a plain-text and/or Markdown copy next to their HTML:
`/blog/post/` also publishes `/blog/post.md` and `/blog/post.txt`. The copy is
the page source as written, so an LLM or a `curl` gets prose instead of theme
chrome. Only `md` and `txt` are accepted; anything else is ignored.

Each page exposes the links, so a layout can offer "view source":

```jinja
{% for alt in page.alternates %}
  <a href="{{ page.root | safe }}{{ alt.url | safe }}">{{ alt.format }}</a>
{% endfor %}
```

Generated and paginated pages are skipped: a term page has no source to copy.

## Versioned documentation

```yaml
docsVersions: [v1, v2]
docsLatest: v2
```

A docs tree can keep several releases side by side under
`content/docs/<version>/…`. The version directory is part of the URL, exactly as
it is on disk: `content/docs/v2/guide.md` becomes `/docs/v2/guide/`.

Each docs page then carries the switch data:

| Field | Value |
| --- | --- |
| `page.version` | the version this page belongs to (`v2`) |
| `page.versionPath` | the path below the version (`guide`) |
| `page.latest` | whether this is the latest version |
| `page.versions` | every version, with `code`, `url`, `active` |

```jinja
{% for v in page.versions %}
  <a href="{{ page.root | safe }}{{ v.url | safe }}"
     {% if v.active %}aria-current="true"{% endif %}>{{ v.code }}</a>
{% endfor %}
```

`docsLatest` defaults to the last entry of `docsVersions`. A page outside
`docs/`, or below a directory that is not in the list, gets no version fields.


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
