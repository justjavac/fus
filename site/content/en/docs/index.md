---
title: Getting started
description: Install Fus, scaffold a site, configure it, write content, check it and deploy the output — a complete first workflow.
layout: doc
nav: docs
doc: start
---
# Getting started

Fus is a native MoonBit static site generator. One executable scans a directory,
renders Markdown and templates, copies assets and writes only the files that
changed. This page walks the whole path from an empty folder to a deployed site.

## Requirements

- The [MoonBit toolchain](https://www.moonbitlang.com/download/) — Fus targets
  native only.
- A terminal. No Node.js and no package manager.

## 1. Install

```bash
moon install justjavac/fus
```

That downloads the published package, builds the binary and puts `fus` on your
`PATH` (under `~/.moon/bin`). To build from source instead:

```bash
git clone https://github.com/justjavac/fus
cd fus
moon build --target native --release
```

The executable lands at `_build/native/release/build/fus.exe`. Copy it
somewhere on your `PATH`; every example below assumes it is called `fus`.

```bash
fus --version
fus help
```

## 2. Scaffold a site

```bash
fus init my-site
cd my-site
fus run --port 8000
```

`init` writes a working site: one layout slot, an include, a data file and
Markdown pages with pagination. The document shell, the stylesheet and the SEO
tags come from the built-in theme. `run` builds once, serves the output
directory and watches for changes:

```text
Built 5 pages, 1 paginated, 1 assets in 2 ms (7 writes, 0 cached)
Serving my-site/_site at http://127.0.0.1:8000
[fus] rebuilt 5 pages in 1 ms
```

Open `http://127.0.0.1:8000/`, edit anything under `content/`, and refresh.

## 3. Configure the site

Edit `fus.config.yaml`. A complete starting point:

```yaml
site:
  title: My Site
  description: Notes about MoonBit and static sites
  url: https://example.com

srcDir: content
dest: _site
layouts: _layouts
includes: _includes
dataDir: _data
static: static
layout: base
permalink: /:path/

i18n:
  default: en
  languages: [en, zh]
  names:
    en: English
    zh: 中文
```

`site` is exposed to templates as `site`, `_data` files as `data`, and the raw
config as `config`. The built-in generators write `sitemap.xml`,
`robots.txt`, `llms.txt` and `llms-full.txt` alongside your pages; `generate`
turns any of them off. See [Configuration](configuration/) for every key.

## 4. Add a slot and an include

The built-in theme already wraps every page in its `base` layout: `<html>`, a
`<head>` with canonical, Open Graph and JSON-LD, a header, a footer, the
pagination links and the stylesheet. You add to it rather than replacing it —
`_layouts/head.jinja` is the slot for extra `<head>` tags:

{% raw %}
```jinja
{% if data.site.author %}<meta name="author" content="{{ data.site.author }}">
{% endif %}
<link rel="alternate" type="application/rss+xml" href="{{ page.root | safe }}/feed.xml">
```
{% endraw %}

`{% raw %}{{ body }}{% endraw %}` is the rendered page, available to layouts.
`page` holds front matter and derived values such as `page.url`, `page.lang`,
`page.langs`, `page.strings` and `page.root`; the top-level `pagination` object
appears on paginated pages. `_includes/header.jinja` can render the language
switcher from `page.langs`:

{% raw %}
```jinja
<nav>
{% for item in page.langs %}
  <a href="{{ item.url }}"{% if item.active %} aria-current="true"{% endif %}>{{ item.name }}</a>
{% endfor %}
</nav>
```
{% endraw %}

Writing `_layouts/base.jinja` replaces the whole shell, `<head>` included. If you
want that much control, start from `fus theme eject` and edit the copy: it reads
`page.seo`, so canonical, Open Graph and JSON-LD keep working. See
[Themes](theme/).

## 5. Add data

Files under `_data/` become `data.<path>`. YAML, JSON, TOML, INI, CSV and TSV
all work, and nested folders become nested objects:

```yaml
# _data/nav/links.yaml
home: Home
docs: Docs
```

A CSV file is a table: the header row names the columns and each later row is
one object, so `_data/people.csv` is `data.people` with `name`, `role`, …:

```csv
name,role
Ada,engineer
Bob,writer
```

{% raw %}
```jinja
<ul>
{% for person in data.people %}
  <li>{{ person.name }} — {{ person.role }}</li>
{% endfor %}
</ul>
```
{% endraw %}

{% raw %}
```jinja
<a href="/">{{ data.nav.links.home }}</a>
```
{% endraw %}

## 6. Write pages

A page is a file in `content/`. Front matter sets metadata; the body is Markdown,
Jinja or Liquid depending on the extension.

```markdown
---
title: Hello Fus
description: My first page
date: 2026-12-01
tags: [moonbit, ssg]
---
## Hello

Fus turns this into HTML, adds an `id` to the heading and highlights code blocks.
```

For a multi-language site, put the same path under each language folder:
`content/en/about.md` → `/about/`, `content/zh/about.md` → `/zh/about/`. URLs,
translation tables, collections and `page.langs` are derived automatically.

Pages can declare a collection and a page size to generate archives:

```yaml
---
title: Blog
collectionSrc: blog
paginate: 5
---
```

{% raw %}
```jinja
{% for post in pagination.pages %}
  <a href="{{ post.url }}">{{ post.title }}</a>
{% endfor %}
```
{% endraw %}

## 7. Check, build and deploy

`check` uses the same scanner as `build`, so it catches broken config, layouts,
includes and permalinks before you publish. It exits `1` on errors.

```bash
fus check --root my-site
fus build --root my-site
# Built 7 pages, 1 paginated, 2 assets in 18 ms (10 writes, 0 cached)
fus build --root my-site
# Built 7 pages, 1 paginated, 2 assets in 3 ms (0 writes, 10 cached)
```

Upload `_site/` to any static host. A GitHub Actions job can be as short as:

```yaml
- run: moon build --target native --release
- run: _build/native/release/build/fus.exe check --root .
- run: _build/native/release/build/fus.exe build --root .
- uses: actions/upload-artifact@v4
  with:
    path: _site
```

## Project layout

| Path | Purpose |
| --- | --- |
| `fus.config.yaml` | Site metadata, directories, permalinks, generators, languages |
| `content/` | Pages: Markdown, HTML, Jinja or Liquid |
| `_layouts/` | Layouts, addressable by file name |
| `_includes/` | Partials used with `{% raw %}{% include "name" %}{% endraw %}` |
| `_data/` | YAML / JSON / TOML / INI / CSV / TSV exposed as `data.*` |
| `static/` | Files copied verbatim to the output root |
| `_site/` | Generated output — never edit by hand |
| `.fus-cache/` | Incremental cache manifest |

## Next steps

- [Commands](commands/) — every command and flag.
- [Configuration](configuration/) — the full key list.
- [Markdown and highlighting](markdown/) — renderer support and CSS classes.
- [Multi-language sites](i18n/) — one build, many languages.
- [SEO and GEO](seo/) — metadata, structured data and `llms.txt`.
- [AI Native](ai/) — why Fus suits agents, and the prompts that work.
- [Performance](performance/) — build-time and runtime numbers.
