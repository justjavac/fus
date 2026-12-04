# Plugins

Plugins are enabled by name in the configuration; there are no external
plugin packages.

```yaml
plugins: [sitemap, rss, robots, jsonfeed, llms, minify]
```

Plugin outputs are written after pages and assets, and each file goes through
the same "write only if changed" check.

| Name | Output | Notes |
| --- | --- | --- |
| `sitemap` | `sitemap.xml` | One `<loc>` per non-paginated page, in path order; uses `site.url` and `date` |
| `rss` or `feed` | `feed.xml` | RSS 2.0; articles only, newest first, so pages whose source file is `index.*` (home, archives) are skipped |
| `jsonfeed` | `feed.json` | JSON Feed 1.1 with urls and summaries, newest first |
| `robots` | `robots.txt` | `Allow: /`, plus a Sitemap line using `site.url` when `sitemap` is enabled too |
| `llms` | `llms.txt`, `llms-full.txt` | Plain-text index grouped by docs/blog/pages, plus raw markdown bodies for LLM retrieval |
| `minify` | in-place | Strips redundant whitespace from generated `.html` |

## Overriding a generator

Each generator has a template name. A file with that name in `_layouts` or
`_includes` replaces the whole output file, and the extension picks the engine:

| Plugin | Template | Output |
| --- | --- | --- |
| `sitemap` | `sitemap` | `sitemap.xml` |
| `rss` / `feed` | `rss` | `feed.xml` |
| `robots` | `robots` | `robots.txt` |
| `llms` | `llms`, `llms-full` | `llms.txt`, `llms-full.txt` |

The template receives one object:

| Key | Type | Contents |
| --- | --- | --- |
| `site` | object | the whole `site:` block, including `title`, `description`, `url` |
| `base` | string | `site.url`, without a trailing slash |
| `pages` | array | the pages this generator writes, in build order (by path); an `rss` override receives them newest first |
| `sitemap` | string | `robots` only: absolute sitemap URL, empty when `sitemap` is off |
| `docs`, `blog`, `entries` | array | `llms` only: pages grouped, and entries with `body` |

Every page item carries `url` (site-relative, always starts and ends with `/`),
`link` (absolute), `title`, `date` and `description`; `entries` in the `llms`
context adds `body`, the raw Markdown.

```jinja
{# _includes/sitemap.jinja #}
<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
{% for page in pages %}  <url><loc>{{ page.link | safe }}</loc></url>
{% endfor %}</urlset>
```

`| safe` matters: templates are escaped for HTML, which is right for XML but
turns `/` into `&#x2f;`. The plain-text files (`robots.txt`, `llms.txt`) need it
for `&` as well. `jsonfeed` has no template — it is a JSON serializer, not a
document.

`fus check` warns when a generator template exists but its plugin is not enabled.

## Site metadata

Feeds and sitemap read these values from the `site:` block:

```yaml
site:
  title: My Site
  description: About this site
  url: https://example.com
```

If `url` is absent it becomes an empty string, so links are relative. Set it
before deploying if consumers expect absolute URLs.

## Minify details

`minify` runs while each page is rendered, so a page is written once instead of
being written and then rewritten. It preserves whitespace inside `<pre>`,
`<textarea>`, `<script>` and `<style>` blocks: code samples keep their layout and
two JavaScript statements never get joined onto one line. It does not minify CSS
or JavaScript.

## Missing output

If a plugin output does not appear:

1. Confirm the name is in `plugins` and spelled exactly as in the table.
2. Confirm there is at least one page that is not an `index` file for feeds.
3. Check the build summary; a zero-write build may have reused existing files.
4. Run `clean` then `build` to regenerate from scratch.

See [caching.md](caching.md) for incremental behaviour and
[troubleshooting.md](troubleshooting.md) for other build checks.
