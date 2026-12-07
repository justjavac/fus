# Plugins

Plugins are the generators that write extra files from the finished page set.
There are no external plugin packages: a name is either built in or ignored.

Every generator except `minify` runs by default, so a site that configures
nothing still publishes what a static site is expected to publish. `plugins`
narrows that set:

```yaml
plugins: [sitemap, robots]   # only these two
plugins: []                  # no generator at all
plugins: [sitemap, rss, robots, jsonfeed, llms, minify]   # the default set plus minify
```

Plugin outputs are written after pages and assets, and each file goes through
the same "write only if changed" check.

| Name | Output | Notes |
| --- | --- | --- |
| `sitemap` | `sitemap.xml` | One `<loc>` per non-paginated page, in path order; needs `site.url` |
| `rss` or `feed` | `feed.xml` | RSS 2.0; articles only, newest first, so pages whose source file is `index.*` (home, archives) are skipped; needs `site.url` |
| `jsonfeed` | `feed.json` | JSON Feed 1.1 with urls and summaries, newest first; needs `site.url` |
| `robots` | `robots.txt` | `Allow: /`, plus a Sitemap line when `sitemap` runs and `site.url` is set |
| `llms` | `llms.txt`, `llms-full.txt` | Plain-text index grouped by docs/blog/pages, plus raw markdown bodies for LLM retrieval; site-relative links when `site.url` is absent |
| `search` | `search.json` | One document per page: `url`, `title`, `description`, `lang`, `tags`, `body` |
| `minify` | in-place | Strips redundant whitespace from generated `.html`; opt-in, because it rewrites every page's bytes |

## The search index

`search` writes `search.json`, a client-side index with no server or index
format of its own:

```json
{
  "version": 1,
  "documents": [
    {
      "url": "/blog/caching/",
      "title": "Build caching",
      "description": "...",
      "lang": "en",
      "tags": ["build"],
      "body": "raw markdown source"
    }
  ]
}
```

`body` is the page source, not rendered HTML, so there is no theme chrome or
navigation to strip and a client can tokenize it however it likes. Paginated
listings, taxonomy pages and skipped pages are absent — they are derived output
or duplicates. `tags` comes from the page's `tags` front matter, so a site that
uses a different field for `taxonomies` still wants `tags` for search.

The file is written through the same "write only if changed" path as every other
plugin output, so a search client can poll it or fetch it once per page load.

## When a generator writes nothing

Two situations produce no file, and both are reported rather than silent.

**The site already publishes that path.** Generators run last, so a file of the
same name coming from `static/` — or from any non-page file under `srcDir` —
wins, and the generator is skipped. A `static/robots.txt` is served as written;
it is never replaced by the plugin's `Allow: /`. The build prints

```
plugin output skipped: the site already writes robots.txt. Rename the site file, or drop that plugin from `plugins`.
```

and `fus check` names the colliding file before anything is written.

**`site.url` is missing.** `sitemap`, `rss`/`feed` and `jsonfeed` build absolute
links, and a sitemap of relative URLs is invalid, so they are skipped. When the
site named such a generator in `plugins`, the build and `check` both say so:

```
sitemap.xml, feed.xml not written: they need `site.url`. Set it in the configuration to publish absolute links.
```

The default set stays quiet here: a site with no public URL — a preview, an
intranet build — is not broken for having no sitemap.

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

`fus check` warns when a generator template exists but its plugin is not
enabled — which now only happens when `plugins` excludes that generator.

## Site metadata

Feeds and sitemap read these values from the `site:` block:

```yaml
site:
  title: My Site
  description: About this site
  url: https://example.com
```

If `url` is absent it becomes an empty string: the sitemap and the feeds are
skipped (see above), `robots.txt` drops its `Sitemap:` line, and `llms.txt` uses
site-relative links. Set it before deploying if consumers expect absolute URLs.

## Minify details

`minify` is the one generator that is not on by default. It runs while each page
is rendered, so a page is written once instead of being written and then
rewritten. It preserves whitespace inside `<pre>`, `<textarea>`, `<script>` and
`<style>` blocks: code samples keep their layout and two JavaScript statements
never get joined onto one line. It does not minify CSS or JavaScript. Because it
rewrites the bytes of every page, turning it on changes the output of an
existing site and makes rendered HTML impossible to diff against a template —
which is why a site opts in by name.

## Missing output

If a plugin output does not appear:

1. Confirm the name is spelled exactly as in the table, and that `plugins` — if
   present — still contains it.
2. Confirm `site.url` is set, for `sitemap`, `rss`/`feed` and `jsonfeed`.
3. Confirm the site does not already publish that path from `static/` or
   `srcDir`; the build prints a line when it does.
4. Confirm there is at least one page that is not an `index` file for feeds.
5. Check the build summary; a zero-write build may have reused existing files.
6. Run `clean` then `build` to regenerate from scratch.

See [caching.md](caching.md) for incremental behaviour and
[troubleshooting.md](troubleshooting.md) for other build checks.
