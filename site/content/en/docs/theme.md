---
title: Themes
description: Reuse layouts, includes, data and static assets across sites. How themes are resolved, how site files override them, and how to author one.
layout: doc
nav: docs
doc: theme
---
# Themes

A theme is a directory of defaults. Fus loads it first and your site second, so
anything you keep in your site wins. There is no registry, no package install
step and no runtime: a theme is just files on disk.

This site uses a theme. `themes/fus/_layouts/base.jinja` and
`themes/fus/_includes/header.jinja` come from the theme; the page content, the
docs navigation, the footer and the stylesheet live in the site.

For ready-made starting points, see the [theme gallery]({{ page.base | safe }}/themes/).

## How a theme becomes a page

<div class="diagram-wrap">
  {% include "diagram-theme.jinja" %}
</div>

<p class="figure-caption">A name resolves to a directory or to the compiled theme, the site is laid over it, and <code>base</code> assembles the document from its slots.</p>

The build answers three questions in this order.

**Which theme is in charge.** `themes/<name>` if that directory exists,
otherwise the theme compiled into the binary if the name matches it, otherwise
no theme at all — which `fus check` reports as an error when a name was written
down. A directory always wins, so `theme: fus` keeps working for a site that
vendored and edited that theme.

**What sits under it.** The `extends` chain of the resolved theme, read from the
root parent down to the active theme. A file the child does not provide still
resolves through its parent, so a small theme can layer over a shared one.

**What wins.** Every layer is read theme first and site second: templates by
name, `_data` per key, `static` by path, configuration key by key. The site
never loses to the theme.

Rendering adds one step to that: the page body is rendered first, then wrapped
by its layout chain — `post` and then `base` for an article — and `base` fills
its five slots as it goes. `_data` and `static` are not templates; they are
merged and copied before the first page renders.

## Where the theme comes from

Fus ships one theme inside the binary: a `base` layout for the document shell, a
`post` layout for articles and one stylesheet. A site that has nothing but
`fus.config.yaml` and `content/` therefore still produces real pages:

```yaml
title: My site
srcDir: content
```

No `theme` key means the built-in theme; `theme: fus` asks for it by name.

A directory always wins over the built-in theme of the same name — keep a copy in
`themes/fus/` and that is what builds. Any other name works the same way:

```yaml
theme: ../shared/themes/blog
```

A bare name resolves to `themes/<name>`. A value containing a slash, or starting
with `.` or `/`, is used as a path relative to the site root. A name that resolves
to neither a directory nor a built-in theme is an error in `fus check`.

`fus theme eject` writes that copy for you: the shell, the article layout, the
head slot, the four include slots and the stylesheet land in `themes/fus/`. It is
a snapshot, not a link — the compiled theme keeps improving and the copy does
not — so upgrade by ejecting into an empty directory and diffing the two. See
[Commands](../commands/#theme-eject).

`theme: none` turns the theme off. Pages then render as fragments unless they
name a layout, and both `fus build` and `fus check` say so: a page with no
`<html>` around it is usually a mistake. Write `layout: none` to keep a page raw
on purpose. A body that already opens with `<!doctype` or `<html>` is never
wrapped, so templates that emit a whole document are safe either way.

## Override the built-in theme

The built-in layouts are compiled into the binary (`justjavac/template`, so
rendering parses no template), but they are not a black box: layouts are
addressed by name, and a file of the same name in the site replaces one.

```text
# replace the shell, keep the compiled `post` for articles
_layouts/base.jinja

# replace only the stylesheet
static/style.css
```

`_layouts/base.liquid` works too: the extension picks the engine, the name picks
what it replaces. A name that matches nothing is a new layout and leaves the
built-in ones alone.

To change the structure itself, copy a layout and edit it. There are only two —
`base` and `post` — and every element carries a fixed class, so restyling rarely
needs an HTML change.

### Replace one piece: slots

`base` is assembled from five slots, and each resolves on its own, so changing one
place does not mean copying the shell:

| Slot | Default | Renders |
| --- | --- | --- |
| `head` | empty | injection point at the end of `<head>` |
| `header` | compiled | site title and the nav container |
| `menu` | compiled | nav items: Home, plus Blog when a `blog` collection exists |
| `footer` | compiled | site description and the Fus credit line |
| `pagination` | compiled | previous/next links on a paginated listing |

A file of the same name in `_layouts` or `_includes` replaces that fragment, and
the extension picks the engine:

```text
_includes/head.jinja      # analytics, fonts
_includes/menu.liquid     # your own navigation
static/style.css          # restyle only
```

`head` renders nothing by default: it is a pure injection point, so adding a
script there does not take the metadata away — `base` emits `title`, description,
canonical, `hreflang` alternates, Open Graph/Twitter tags and a JSON-LD block
itself, built from the page's own fields. See [SEO and GEO](../seo/).
`pagination` renders only on a page that carries a `pagination` object; a listing
that draws its own links turns the default off with `paginationLinks: false` in
its front matter.

Slots belong to the compiled `base`. Writing your own `base.jinja` means pulling
a fragment in with `{% raw %}{% include "menu.jinja" %}{% endraw %}` — the slots do not take part then.

## What a template can use

A layout or an include is Jinja when the file ends in `.jinja` or `.j2`, and
Liquid when it ends in `.liquid`. The file decides, not the configuration:
`_layouts/base.liquid` is a Liquid shell even on a site whose `templateEngine`
is Jinja.

| Tag | Example |
| --- | --- |
| `if` / `elif` / `else` | `{% raw %}{% if page.date %}…{% elif page.draft %}…{% else %}…{% endif %}{% endraw %}` |
| `for` | `{% raw %}{% for post in collections.blog %}…{% endfor %}{% endraw %}` |
| `set` | `{% raw %}{% set label = site.title %}{% endraw %}` |
| `include` | `{% raw %}{% include "menu" %}{% endraw %}` |
| `extends` / `block` | `{% raw %}{% extends "base.jinja" %}{% block main %}…{% endblock %}{% endraw %}` |
| `macro` | `{% raw %}{% macro card(title) %}<h2>{{ title }}</h2>{% endmacro %}{% endraw %}` |
| `filter` | `{% raw %}{% filter upper %}text{% endfilter %}{% endraw %}` |
| `raw` | prints a block without rendering it, for examples like this page |

Inside a `for`, `loop.index` (1-based), `loop.index0`, `loop.first`, `loop.last`
and `loop.length` are available. `{% raw %}{%-{% endraw %}` and
`{% raw %}-%}{% endraw %}` trim whitespace on either side, and a block tag on
its own line leaves no blank line behind, so a list built by a loop stays tight.

Escaping is the rule that quietly breaks themes. Every value is escaped, and so
is `/`, which is harmless in text and wrong in a URL:

{% raw %}
```jinja
{{ page.root | safe }}/style.css      {# /repo/style.css #}
{{ page.root }}/style.css             {# &#x2f;repo&#x2f;style.css — loads nothing #}
```
{% endraw %}

The six filters Fus adds on top of the standard set work in both engines:

| Filter | Effect |
| --- | --- |
| `slugify` | URL slug from any value |
| `date("en")` | Format an ISO date; `long`, `en`, `short`, `iso`, `time`, `rfc822`, `full`, or a `YYYY-MM-DD` pattern |
| `markdown` | Render a string as Markdown and mark it safe |
| `url` | Source path to site-absolute URL: `blog/index.html` becomes `/blog/` |
| `truncate(n)` | Cut to `n` characters including the trailing `...` |
| `json` | JSON text, safe to embed in a `<script>` block |

Everything else comes from the engine: `upper`, `lower`, `title`, `trim`,
`replace`, `join`, `default`, `length`, `sort`, `map`, `select`, `tojson` and the
rest of the minijinja set. Liquid swaps a few names — `upcase` for `upper`,
`assign` for `set`, `forloop.index` for `loop.index` — and does not escape what
it prints.

## What a template is given

| Variable | Holds |
| --- | --- |
| `site.*` | the `site:` block |
| `config.*` | the whole configuration document |
| `data.*` | `_data` files, theme and site merged |
| `page.*` | front matter merged with the fields in the table below |
| `strings.*` | the translation catalogue for the page's language |
| `collections.*` | derived page lists, for example `collections.blog` |
| `pagination.*` | `page`, `size`, `total`, `total_pages`, `pages`, `prev`, `next` — on a page that sets `paginate` |
| `body`, `content` | the wrapped page as trusted HTML, in a layout |
| `page.seo` | canonical URL, Open Graph values and JSON-LD, in a layout |

`page` is not the same object in both places, which is worth knowing before
debugging an empty block. In a layout it is the whole context, so
`page.collections`, `page.strings` and `page.seo` all resolve. In a page body it
is this page's data: its front matter and the computed fields below. `page.site`
and `page.strings` are still there because they are part of that data; the
derived collections, pagination and `page.seo` are not, and a body reads those
through `collections.*`, `pagination.*` or from the layout that wraps it.

These fields are computed for every page. A value you write in front matter wins
where there is a field to write — `title`, `date`, `slug`, `collection` — while
the rest come from the build:

| Field | Example | Meaning |
| --- | --- | --- |
| `page.url` | `/blog/hello/` | site-relative URL from the permalink |
| `page.src` | `blog/hello.md` | source path relative to `srcDir` |
| `page.file` | `hello.md` | source file name |
| `page.slug` | `hello` | slug of the file name |
| `page.path` | `blog/hello` | source path without extension |
| `page.dir` | `blog` | directory holding the source |
| `page.lang` | `zh` | language code, empty on a single-language site |
| `page.base` | `/zh` | language prefix, empty for the default language |
| `page.root` | `/repo` | `assetBase`, for stylesheets and images |
| `page.date` | `2026-12-01` | the `date` field, else a date in the file name |
| `page.collection` | `blog` | collection name, defaulting to the directory |
| `page.category` | `blog` | `category`, else `collection`, else `posts` |
| `page.tags` | `["moonbit"]` | tag array |
| `page.draft` | `false` | draft flag |
| `page.translations` | array | `code`, `name`, `url`, `active`, `translated` per language |

Two of them are easy to hard-code by accident: `page.base` carries the language
prefix, so it is what other pages are linked through, and `page.root` carries
`assetBase`, so it is what `style.css` and images are linked through. Both need
`| safe`, for the reason above.

A slot receives the same context as the layout that includes it, so `head`,
`header`, `menu`, `footer` and `pagination` can read anything in the two tables.
`head` is the one that starts empty: it renders nothing until the site provides
it, and the shell keeps its own `<title>`, canonical, Open Graph and JSON-LD
tags. Those come from `page.seo`, which a layout can read as well — see
[SEO and GEO](../seo/).

## What a theme can contain

```text
my-site/
├── fus.config.yaml
├── themes/
│   └── fus/
│       ├── theme.yaml          # optional config defaults
│       ├── _layouts/           # base templates
│       ├── _includes/          # partials
│       ├── _data/              # shared data
│       └── static/             # shared CSS, JS, images
├── _layouts/                   # site overrides
├── _includes/
├── _data/
├── static/
└── content/
```

Each layer uses the same directory names configured in `layouts`, `includes`,
`dataDir` and `static`, so renaming a directory applies to the theme too.

## Resolution order

| Layer | Theme | Site |
| --- | --- | --- |
| Layouts and includes | loaded first | same name replaces the theme version |
| `_data` | base tree | deep-merged on top; site keys win |
| `static/` | copied first | same path overwrites the theme asset |
| Config | `theme.yaml` defaults | `fus.config.yaml` wins key by key |

Overrides work by name, not by extension: `base.jinja` in the site replaces
`base.jinja` in the theme, and is also available as `base`. Templates are
collected before registration, so an override really replaces the theme source
inside `include` and `extends` too.

Data merging is per key. If the theme ships `_data/site.yaml` with
`author: Theme` and `headline: Hello`, and your site has
`_data/site.yaml` with only `author: Me`, the result is
`author: Me` plus `headline: Hello`.

Theme files are excluded from content scanning, even when `srcDir` is the site
root. Changing any layout, include or data file invalidates every page on the
next build; changing a static asset only invalidates that asset.

## Theme config defaults

`theme.yaml` accepts the same keys as `fus.config.yaml`. Use it for defaults a
theme needs to work — usually a layout, a permalink shape and template engine:

```yaml
layout: base
permalink: /blog/:year/:month/:slug/
templateEngine: minijinja
```

Site values win. You can still override `layout` in a page's front matter.

## Extend another theme

A theme can build on another one instead of copying it. `theme.yaml` accepts
`extends`, and the chain is read from the parent down to the child:

```yaml
# themes/acme-docs/theme.yaml
extends: base          # themes/base
```

```text
themes/base/           # layouts, includes, data, static
themes/acme-docs/      # extends base, overrides one include
```

A file the child does not provide still resolves through its parent, and the
oldest ancestor has the lowest priority: the child's `_includes/note.jinja`
replaces the parent's, while a layout only the parent has is still found.
`_data` merges per key down the chain, `static/` is copied parent first, and
each `theme.yaml` is merged in the same order before the site's own config.

A relative `extends` (`..`, `./shared`) resolves against the theme directory; a
bare name means `themes/<name>` at the site root, and `extends: none` ends the
chain. A cycle stops at the first repeated directory, so a mistaken graph cannot
loop forever. `fus check` reads the same chain, so a layout inherited from a
parent is never reported as missing.

## Authoring a theme

1. Keep content out of the theme. Text belongs in `_data/i18n/<code>.yaml` and
   is read through `strings.*`, so one theme can serve every language.
2. Use `page.base` for internal links (it carries the language prefix) and
   `page.root` for static assets (it carries `assetBase`, if set). Hard-coded
   `/style.css` breaks translated pages and project-page deployments.
3. Provide a `base` layout and keep the chain short. Pages can add `layout:
   post` locally without changing the theme.
4. Treat `_data` as configuration, not content: nav labels, social links and
   small defaults are good; a hard-coded post list is not.
5. Put the theme under version control next to the site, or share it as a git
   submodule. Fus reads files locally and never fetches a theme at build time.

## Check and cache

```bash
fus check --root my-site
fus build --root my-site
```

`check` looks in both layers for layouts and includes, validates parent chains
and include targets after overrides, and fails on a missing theme directory.
The incremental cache hashes theme templates and data together with the site's,
so editing a theme triggers the same rebuild as editing a local layout.
