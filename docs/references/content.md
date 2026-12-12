# Content and front matter

Where files go, which fields Fus reads, and how URLs are formed.

## Directory conventions

| Directory | Default | Role |
| --- | --- | --- |
| Source root | `content` | Scanned for pages and data; override with `srcDir`, including `srcDir: .` to root the site at its own directory |
| `_layouts/` | `_layouts` | Layout templates |
| `_includes/` | `_includes` | Templates used by `include` |
| `_data/` | `_data` | YAML/JSON/TOML/INI/CSV/TSV/Markdown data files |
| `static/` | `static` | Copied to output unchanged |

Directories listed in `ignore`, the output directory and `.fus-cache` are never
scanned as pages ([configuration.md](configuration.md)).

## Page files

Extensions: `md`, `markdown`, `html`, `htm`, `jinja`, `j2`, `liquid`. Every page
goes through the template engine first; Markdown pages are then converted to
HTML. The extension picks the engine — `.jinja`/`.j2` use Jinja, `.liquid` uses
Liquid, and the remaining extensions use `templateEngine` (Jinja by default).

A page with front matter:

```markdown
---
title: Hello Fus
layout: post
date: 2026-12-01
tags: [moonbit, static-site]
description: A first post
collection: blog
---

# Body

Written in Markdown.
```

JSON front matter delimited by `;;;` and TOML front matter delimited by `+++`
are also supported. A file without front
matter is still a page; its data contains just the url and derived fields.

## Front matter fields

| Field | Effect |
| --- | --- |
| `title` | Page title; used by `:title` and sorting |
| `layout` | Layout name without extension; layouts may chain |
| `date` | Sort key and source for `:year`, `:month`, `:day` |
| `tags` | Array of tags, creating `collections.tags.<slug>` |
| `collection` | Named collection `collections.<name>` |
| `description` | Summary used by feeds |
| `paginate` | Page size; turns the page into an archive page |
| `collectionSrc` | Collection used for pagination, default `all` |
| `draft` | `true` excludes the page unless `--drafts` is used |
| `skipCollection` | `true` keeps the page out of all collections |
| `permalink` | Overrides the site permalink for this page |
| `paginationLinks` | `false` keeps the built-in prev/next links off a listing that draws its own |

Other keys are preserved and available as `page.<key>` in templates. The build
adds `url`, `src`, `slug`, `path`, `dir`, `lang`, `base`, `root`, `date` and the
collection fields on top; [templates.md](templates.md#page-fields) lists them.

## Permalinks

The default is `/:path/`. Placeholders:

| Placeholder | Value |
| --- | --- |
| `:path` | Source path without extension (`index` becomes empty) |
| `:title` | Slug of `title` |
| `:slug` | Slug of the file name, or an explicit `slug` field |
| `:collection` | Directory name, or an explicit `collection` field |
| `:date` | The `date` field, else the date in the file name |
| `:year`, `:month`, `:day` | Date parts |

```yaml
permalink: /blog/:year/:month/:slug/
```

Set `permalink: false` (or `none`) — globally or in front matter — to skip a
page entirely: no output file and no collection entry. Useful for drafts kept in
the content tree that you do not want to publish yet.

A page's public URL is available as `page.url`; output paths are derived from
it, so `/blog/hello/` becomes `_site/blog/hello/index.html`.

## Data files

Files under `dataDir` with extension `yaml`, `yml`, `json`, `toml`, `ini`, `csv`,
`tsv` or `md` are parsed into a data object. The relative path without extension
becomes the key:

```text
_data/site.yaml      -> data.site.*
_data/nav.json       -> data.nav.*
_data/theme.toml     -> data.theme.*
_data/meta.ini       -> data.meta.*
_data/people.csv     -> data.people[*]   (header row names the keys)
_data/notes/hi.md    -> data.notes.hi.*  (front matter only)
```

Markdown data files contribute their front matter, not their body; INI sections
become nested objects.

Site metadata comes from the `site:` block of the configuration and is exposed
as `site.*`. The two are separate: `_data/site.yaml` is `data.site`, not
`site`. See [templates.md](templates.md) and
[collections.md](collections.md).
