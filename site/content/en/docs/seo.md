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
| `sitemap.xml` | `sitemap` plugin | Crawlable URL list with `lastmod` |
| `robots.txt` | `robots` plugin | Crawl policy and sitemap location |
| `llms.txt`, `llms-full.txt` | `llms` plugin | LLM-friendly index and raw bodies |

The first four rows come from a theme layout, not from the pipeline itself: the
built-in theme emits `title`, `description`, `canonical` and the generator meta,
while the hreflang, Open Graph and JSON-LD blocks above come from this site's
`themes/fus/_layouts/base.jinja` — copy that block when you replace the shell.

Enable the file outputs in `fus.config.yaml`:

```yaml
site:
  title: My Site
  description: A clear description of the whole site
  url: https://example.com

plugins: [sitemap, robots, llms]
```

`site.url` must be the real deployed origin. It prefixes canonical URLs,
hreflang links, sitemap entries and `llms.txt`.

### Rewriting a generator

Each plugin has a template name; a file with that name in `_includes` replaces the
whole output file, and the extension picks the engine.

| Plugin | Template | Output |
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

`fus check` warns when a generator template exists but its plugin is not enabled —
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

The layout chooses a schema type from the page shape, then emits JSON-LD in the
head. A compact version looks like this:

{% raw %}
```jinja
<script type="application/ld+json">
{
  "@context": "https://schema.org",
  "@type": "{% if page.home %}WebSite{% elif page.doc %}TechArticle{% elif page.date %}BlogPosting{% else %}WebPage{% endif %}",
  "name": "{{ page.title }}",
  "description": "{{ page.description }}",
  "url": "{{ site.url }}{{ page.url }}",
  "inLanguage": "{{ page.lang }}"
}
</script>
```
{% endraw %}

The official site uses `WebSite`, `TechArticle`, `BlogPosting`, `AboutPage` and
`WebPage`. Copy the block from `themes/fus/_layouts/base.jinja` if you want the same
baseline. Keep it valid JSON: no trailing commas, no unescaped quotes inside
descriptions.

## GEO: being quoted, not just indexed

Generative engines look for extractable, attributable text. Concretely:

- **Publish `llms.txt`.** The `llms` plugin writes a short index grouped into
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
