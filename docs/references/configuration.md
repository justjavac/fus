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
| `ignore` | array | `_site`, `.git`, `.fus-cache`, `_build`, `node_modules`, `.DS_Store` | Path prefixes skipped while scanning |
| `plugins` | array | `sitemap, rss, robots, jsonfeed, llms` | Generators to run; the default set minus `minify`, and `[]` turns them all off |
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
plugins: [sitemap, rss, robots, jsonfeed, minify]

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

A theme directory may also ship its own `theme.yaml` (`.yml`, `.json`, `.ini` or
even `fus.config.yaml`) with the same keys. It is merged underneath the site's
file, so a theme can default `layout`, `permalink` or `templateEngine` and still
lose to anything the site states explicitly.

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
- Plugin names: [plugins.md](plugins.md)
- Languages, translations and switchers: [i18n.md](i18n.md)
