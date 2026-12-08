---
title: SEO and GEO
description: What Fus emits for search engines and generative engines, and how to configure canonical URLs, structured data, sitemap, robots and llms.txt.
layout: doc
nav: docs
doc: seo
---
# SEO and GEO

Fus does not bolt discovery onto the site at runtime. The same build that renders
your pages also writes the metadata crawlers and retrieval tools look for.

## What the build emits

| Output | Source | Used for |
| --- | --- | --- |
| `canonical` link | `site.url` + `page.url` | One canonical URL per page |
| `hreflang` links | `page.langs` | Language alternates |
| Open Graph / Twitter tags | `page.title`, `page.description`, `site.title` | Link previews |
| JSON-LD block | page front matter and type | Structured data for search and GEO |
| `sitemap.xml` | `sitemap` generator | Crawlable URL list with `lastmod` |
| `robots.txt` | `robots` generator | Crawl policy and sitemap location |
| `llms.txt`, `llms-full.txt` | `llms` generator | LLM-friendly index and raw bodies |

The first four rows are written by the theme, not by the pipeline. The built-in
theme emits `title`, `description`, `canonical`, one `hreflang` link per real
translation (plus `x-default`), Open Graph and Twitter tags, and a JSON-LD block —
all from `page.*` and `site.*`, so a site with no layouts of its own still gets
them. Replace `base` and the whole `<head>` is yours.

A replacement shell does not have to rebuild those rules. The build resolves
them once and exposes them to layouts as `page.seo` — `title`, `description`,
`canonical`, `og_type`, `og_title`, `og_locale`, `json_ld` and `alternates` — so
a custom `base.jinja`, including the copy `fus theme eject` writes, prints the
same tags. An empty string means "not available": without `site.url`, both
`canonical` and `json_ld` are empty.

The file outputs are on by default, so `fus.config.yaml` only needs the URL:

```yaml
site:
  title: My Site
  description: A clear description of the whole site
  url: https://example.com
```

`site.url` must be the real deployed origin. It prefixes canonical URLs,
hreflang links, sitemap entries and `llms.txt`.

### Rewriting a generator

Each generator has a template name; a file with that name in `_includes`
replaces the whole output file, and the extension picks the engine.

| Generator | Template | Output |
| --- | --- | --- |
| `sitemap` | `sitemap` | `sitemap.xml` |
| `rss` / `feed` | `rss` | `feed.xml` |
| `robots` | `robots` | `robots.txt` |
| `llms` | `llms`, `llms-full` | `llms.txt`, `llms-full.txt` |

The template receives `site`, `base` and `pages`, where every page carries `url`,
`link` (absolute), `title`, `date` and `description`; the `llms-full` entries add
`body`, the raw Markdown. Write `{{ page.link | safe }}` in XML — templates are
escaped for HTML, which turns `/` into `&#x2f;`.

```jinja
{# _includes/sitemap.jinja #}
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
{% for page in pages %}  <url><loc>{{ page.link | safe }}</loc></url>
{% endfor %}</urlset>
```

`fus check` warns when a generator template exists but its generator is off —
otherwise the file looks like it silently failed.

## Page-level inputs

Every page should carry its own `description`. It is used in the meta tag, Open
Graph, JSON-LD and `llms.txt`, so one sentence does four jobs.

```yaml
---
title: Deploy a Fus site
description: Build _site with one command and upload plain files to any static host.
doc: deploy
---
```

Dates on posts also feed `datePublished` in JSON-LD:

```yaml
---
title: Introducing Fus
description: Why a native build tool changes the workflow.
date: 2026-12-01
---
```

## Structured data

The built-in theme picks a schema type from the page shape and writes one block:
`WebSite` for a language root, `BlogPosting` for a page with a `date`,
`CollectionPage` for a paginated listing, `WebPage` otherwise. A post renders
roughly this:

```json
{"@context":"https://schema.org","@type":"BlogPosting","name":"Introducing Fus","description":"Why a native build tool changes the workflow.","url":"https://example.com/blog/introducing-fus/","inLanguage":"en","headline":"Introducing Fus","datePublished":"2026-12-01"}
```

`name` is the page title (not the `title · site` document title), `url` is the
canonical URL, and `datePublished` appears only on dated pages. `<`, `>`, and `&`
are written as `\u003c`, `\u003e`, `\u0026`, so a title
containing `</script>` cannot end the block; nothing else is rewritten.

The official site replaces `base` and adds `TechArticle`, `AboutPage`, an author
and a publisher. That is theme code, not a Fus feature: replacing the shell
replaces the block with it.

## GEO: being quoted, not just indexed

Generative engines look for extractable, attributable text. Concretely:

- **Publish `llms.txt`.** The `llms` generator writes a short index grouped into
  Documentation, Blog and Pages, with one-line descriptions. `llms-full.txt`
  contains the raw markdown bodies for deeper retrieval.
- **Use real headings.** One topic per page, `<h1>` then `<h2>`/`<h3>`. Fus adds
  heading IDs automatically, so sections are linkable.
- **Do not hide content in JavaScript.** Crawlers and agents read the HTML the
  build produced. Client-only text is invisible to them.
- **Stay consistent.** Canonical + hreflang + sitemap + parallel translations
  tell a model which URL is authoritative.
- **Keep dates and authors.** `datePublished` and an author in JSON-LD help
  attribution on posts.
- **Make the index discoverable.** The official site links `llms.txt` from the
  footer and from a `<link rel="alternate">` on every page.

## Checklist before publishing

```bash
fus check --root .
fus build --root .
grep -c '<loc>' _site/sitemap.xml
head -20 _site/llms.txt
```

Then open one rendered page and confirm: one canonical, one `hreflang` per
language, a non-empty description, and a valid JSON-LD block. See
[AI Native](../ai/) for the agent workflows that keep these in place.
