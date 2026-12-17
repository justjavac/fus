# Configuration

Fus reads `fus.config.yaml` from the site root. `.yml`, `.json`, `.toml` and
`.ini` are also accepted: the first file that exists in that order wins.
`load_config` normalizes all of them into the same configuration object.

## Override order

From lowest to highest precedence:

1. Built-in defaults
2. Values in the configuration file
3. CLI flags (`--dest`, `--config`, `--force`, `--drafts`, `--quiet`)

The file itself is required: `build`, `check`, `serve` and `run` stop with an
error when it is missing, empty or unparsable, because the defaults of a file
that is not there are a guess rather than a convention. Every key inside it has
a default, so `site:` plus `content/` is a complete site.

## Keys

| Key | Type | Default | Meaning |
| --- | --- | --- | --- |
| `site` | map | `{}` | Site metadata exposed to templates as `site`; `title`, `description` and `url` are also read from the top level |
| `assetBase` | string | `""` | Prefix for static asset URLs; exposed to templates as `page.root` |
| `theme` | string | `fus` | Theme name (`themes/<name>`), path, or `none`; supplies default layouts, data and assets. See [themes](#themes) |
| `globals` | map | `{}` | Extra globals; `globals.config` is set to the full config |
| `srcDir` | string | `content` | Directory scanned for pages and data |
| `dest` | string | `_site` | Output directory |
| `layouts` | string | `_layouts` | Layout directory |
| `includes` | string | `_includes` | Include directory |
| `dataDir` | string | `_data` | Data file directory |
| `static` | string | `static` | Static asset directory, copied verbatim |
| `layout` | string | `""` | Default layout for pages without `layout`; `none` writes the body as-is |
| `permalink` | string | `/:path/` | URL template for pages |
| `templateEngine` | string | `minijinja` | Default engine: `minijinja` (Jinja2) or `liquid` |
| `paginate` | int | `0` | Default page size for archive pages |
| `pageExtensions` | array | `md, markdown, html, htm, jinja, j2, liquid` | Extensions treated as pages |
| `ignore` | array | `_site`, `.git`, `.fus-cache`, `_build`, `node_modules`, `.DS_Store`, `AGENTS.md` | Path prefixes skipped while scanning |
| `generate` | bool or map | `sitemap, rss, jsonfeed, robots, llms` | Built-in output generators: a key under `generate` turns one on or off, `false` turns them all off; see [generators.md](generators.md) |
| `taxonomies` | array | `[]` | Front-matter list fields that produce term pages and a term index |
| `assetHash` | bool | `false` | Rename CSS and JavaScript to `name.<hash>.ext` and rewrite the links |
| `bundles` | array | `[]` | Concatenate CSS/JavaScript files from `static/` into one output; see [Bundles](#bundles) |
| `imageDimensions` | bool | `false` | Add `width`/`height` to local `<img>` tags, read from the image header |
| `alternateOutputs` | array | `[]` | Extra representations written next to each page: `md`, `txt` |
| `docsVersions` | array | `[]` | Version directories under `docs/`, for the version switcher |
| `docsLatest` | string | `""` | Version the switcher marks current; defaults to the last entry |
| `i18n` | map | — | Languages of a multi-language site; see [i18n.md](i18n.md) |

`dest`, `dataDir` and the default ignore list are extended automatically so
generated output is never scanned as content.

## Example

```yaml
site:
  title: My Fus Site
  description: Built with MoonBit
  url: https://example.com
  author: Fus User

globals:
  analytics: false

layouts: _layouts
includes: _includes
dataDir: _data
srcDir: content
static: static
dest: _site
layout: base
permalink: /:path/
paginate: 3
pageExtensions: [md, markdown, html, htm, jinja, j2, liquid]
ignore: [_site, .git, .fus-cache, _build, node_modules]
generate:
  llms: false
  minify: true

i18n:
  default: en
  languages: [en, zh]
  names:
    en: English
    zh: 中文
```

## Themes

A theme supplies layouts, includes, data defaults and static assets. Resolution
order for a name, lowest priority first:

1. **The built-in theme** (`theme: fus`, and the default when `theme` is absent).
   Its layouts are compiled into the binary — a `base` for the document shell, a
   `post` for articles — plus one stylesheet. A site that has nothing but
   `fus.config.yaml` and `content/` therefore still renders a real page, and
   rendering costs no template parsing.
2. **`themes/<name>` on disk**, when it exists. A directory always wins over the
   built-in theme of the same name.
3. **The site's own `_layouts`, `_includes` and `static`.** These override the
   chosen theme file by file, so `_layouts/base.jinja` replaces just the shell
   and `static/style.css` just the stylesheet.

`theme: none` turns the theme off. Pages then render as fragments unless they
name a layout, and both `fus build` and `fus check` say so: a page with no shell
is a mistake far more often than an intention. Use `layout: none` (in front
matter or as the config default) to keep a page raw on purpose.

A theme directory may also ship its own `theme.yaml` (`.yml`, `.json`, `.toml`,
`.ini` or even `fus.config.yaml`) with the same keys. It is merged underneath the site's
file, so a theme can default `layout`, `permalink` or `templateEngine` and still
lose to anything the site states explicitly.

### Theme inheritance

A theme may `extends` another theme, so a site can layer a small theme over a
shared one instead of copying it:

```yaml
# themes/acme-docs/theme.yaml
extends: base        # themes/base
```

`Config.theme_roots` holds the resolved chain, absolute, from the root parent to
the active child. Layouts, includes, data and static assets all resolve along
that chain, parent first, so the child overrides by name and a file only the
parent has still resolves. Each `theme.yaml` merges in the same order before the
site's own file. A relative `extends` (`..`, `./shared`) resolves against the
theme directory, a bare name means `themes/<name>` at the root, and `none` ends
the chain. A cycle stops at the first repeated directory. `check` reads the same
chain ([`src/check/check.mbt`](../../src/check/check.mbt)), so an inherited
layout is never reported as missing.

`theme_roots` is empty for `theme: none` and for the built-in theme: the built-in
theme has no directory, and a name that selects it normalises to `themes/<name>`
that does not exist.

Pages that need no layout do not get one: a body that already opens with
`<!doctype` or `<html>` is treated as a complete document and is never wrapped.

Because layouts are addressed by name, a layout file in the site wins even when
the default comes from the binary. The structural names are `base` (the document
shell) and `post` (an article).

The compiled theme is the default, not a black box: `fus theme eject` writes a
copy into `themes/fus` for a site that wants to edit all of it
([commands.md](commands.md#theme-eject)). That copy renders the same HTML
because the build resolves the metadata once and exposes it as `page.seo`
([templates.md](templates.md#metadata-in-layouts)), so the shell does not carry
a second, drifting implementation of canonical URLs or JSON-LD.

### Shell slots

`base` is assembled from slots, and each slot resolves on its own, so replacing
one piece does not mean copying the shell:

| Slot | Default | Renders |
| --- | --- | --- |
| `head` | empty | injection point at the end of `<head>` |
| `header` | compiled | site title link and the nav container |
| `menu` | compiled | nav items: Home, plus Blog when the site has a `blog` collection |
| `footer` | compiled | site description and the "Built with Fus" line |
| `pagination` | compiled | previous/next links on a paginated listing |

A file named after the slot replaces it — `_includes/menu.liquid`,
`_layouts/footer.jinja` — and the extension picks the engine, so the fragments can
use any registered engine while the rest of the shell stays compiled.

Two rules worth knowing:

- `head` renders nothing by default. It is purely an injection point, so adding a
  script there does not take the `description` and `canonical` links away; `base`
  emits those itself from `page.seo`.
- `pagination` renders only on a page that carries a `pagination` object (a
  listing with `paginate`). If the listing draws its own links, set
  `paginationLinks: false` in its front matter to keep the default out of the way.

There is no slot for the article body: that is `post`, a layout, and a page opts
into it with `layout: post`. Slots belong to the compiled `base` only — a site
that writes its own `base.jinja` includes a fragment with
`{% include "menu.jinja" %}` instead.

## Taxonomies

`taxonomies` names front-matter fields that behave as tags. For each name the
build derives `<lang>/<name>/` (the term index) and `<lang>/<name>/<slug>/` (one
term) from the pages that carry it, and injects `page.taxonomies` — a map from
taxonomy name to that page's terms — into every page context.

A value can be a string or a list; the visible label keeps its spelling and the
URL uses `slugify`. Generated pages are `Page` values with `generated: true`, so
collections, the search index and alternate outputs skip them, while the cache
and the page count treat them as ordinary pages. Because they are appended
before the aggregate signature is computed, editing a tag invalidates both the
page and its term page.

The default is `[]`: a site that does not list a taxonomy generates nothing.

## Fingerprinted assets

`assetHash` renames `.css` and `.js` files under `static/` to
`<stem>.<hash>.<ext>` (first eight characters of the content hash) and rewrites
`/<rel>` references in the rendered HTML. `plan_assets` runs before rendering so
the mapping exists when a page is rewritten; the same map is handed to
`copy_assets` and `write_embedded_assets`, and `rewrite_asset_urls` applies it.
Only those two extensions are renamed: other names carry meaning
(`favicon.ico`, `CNAME`) or are resolved by a loader the build cannot see.

Off by default, because it changes every output path.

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

`imageDimensions` adds `width`/`height` to local `<img>` tags from the image
header. PNG, JPEG, GIF, WebP and BMP are read without a codec
([`src/build/images.mbt`](../../src/build/images.mbt)), so the build stays one
native binary and decodes nothing. Remote URLs, `data:` URIs and files the build
cannot find are left alone; `assetBase` is honoured when matching `/rel`.

## Alternate outputs

`alternateOutputs: [md, txt]` writes a copy of the page source next to its HTML:
`/post/` also publishes `/post.md` and `/post.txt`. Only `md` and `txt` are
accepted. Generated and paginated pages are skipped, and a file the site already
writes wins. Each page exposes `page.alternates` (`format`, `url`) for a layout
that wants a "view source" link.

## Versioned documentation

`docsVersions: [v1, v2]` with `docsLatest: v2` lets `content/docs/<version>/…`
hold several releases. The version directory stays in the URL. Every page below
a configured version gets `page.version`, `page.versionPath` (the path inside
the version), `page.latest` and `page.versions` (`code`, `url`, `active`).
`docsLatest` defaults to the last entry of `docsVersions`.

## Metadata notes

- `site.url` is used by `sitemap`, `rss`, `robots` and `llms`. When absent it is set to
  an empty string, producing relative URLs in feeds.
- `globals.config` is always replaced with the full raw configuration, so
  templates can read any key via `config.*`.
- `config.force` reflects `--force` and can be read from a template.
- Unknown keys are preserved in `config.*` but otherwise ignored, so adding a
  typo will not produce a warning.

## Related chapters

- URL placeholders and page fields: [content.md](content.md)
- `paginate` behaviour: [collections.md](collections.md)
- Generator names: [generators.md](generators.md), including the `search` index
- Languages, translations and switchers: [i18n.md](i18n.md)
