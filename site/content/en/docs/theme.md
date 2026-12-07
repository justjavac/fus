---
title: Themes
description: Reuse layouts, includes, data and static assets across sites. How themes are resolved, how site files override them, and how to author one.
layout: doc
nav: docs
doc: theme
---
# Themes

A theme is a directory of defaults. Fus loads it first and your site second, so
anything you keep in your site wins. There is no plugin registry, no package
install step and no runtime: a theme is just files on disk.

This site uses a theme. `themes/fus/_layouts/base.jinja` and
`themes/fus/_includes/header.jinja` come from the theme; the page content, the
docs navigation, the footer and the stylesheet live in the site.

For ready-made starting points, see the [theme gallery]({{ page.base | safe }}/themes/).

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
