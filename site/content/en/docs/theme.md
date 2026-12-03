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

## Enable a theme

```yaml
theme: fus
```

A bare name resolves to `themes/<name>`. A value containing a slash, or starting
with `.` or `/`, is used as a path relative to the site root:

```yaml
theme: ../shared/themes/blog
```

The directory must exist: `fus check` reports an error when it does not.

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
