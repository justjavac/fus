# Configuration

Fus reads `fus.config.yaml` from the site root. `.yml`, `.json`, `.toml` and
`.ini` are also accepted: the first file that exists in that order wins.
`load_config` normalizes all of them into the same configuration object.

## Override order

From lowest to highest precedence:

1. Built-in defaults
2. Values in the configuration file
3. CLI flags (`--dest`, `--config`, `--force`, `--drafts`, `--quiet`)

If no config file exists, defaults are used and no error is raised.

## Keys

| Key | Type | Default | Meaning |
| --- | --- | --- | --- |
| `site` | map | `{}` | Site metadata exposed to templates as `site`; `title`, `description` and `url` are also read from the top level |
| `assetBase` | string | `""` | Prefix for static asset URLs; exposed to templates as `page.root` |
| `theme` | string | `fus` | Theme name (`themes/<name>`), path, or `none`; supplies default layouts, data and assets. See [themes](#themes) |
| `globals` | map | `{}` | Extra globals; `globals.config` is set to the full config |
| `srcDir` | string | `.` | Root scanned for pages and data |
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
| `plugins` | array | `[]` | Built-in plugins to enable |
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

Pages that need no layout do not get one: a body that already opens with
`<!doctype` or `<html>` is treated as a complete document and is never wrapped.

Because layouts are addressed by name, a layout file in the site wins even when
the default comes from the binary. The structural names are `base` and `post`;
later releases add `head`, `header`, `menu`, `footer` and `pagination`, which can
be overridden one at a time and rendered by any registered engine.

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
