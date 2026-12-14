# Generators

Generators are the built-in output writers: after the last page and asset is
written, each enabled one adds the files a static site is expected to publish.
The set is closed — a generator is compiled into the binary, not loaded from
code — and every one is switched on or off under `generate`:

```yaml
generate:
  search: true        # add one to the default set
  jsonfeed: false     # drop one from it
```

A key you leave out keeps its default, so a site configures nothing and still
publishes a sitemap, a feed, `robots.txt` and the llms files. `generate: false`
turns every generator off, and `generate: true` is the default set spelled out.

| Name | Default | Output | Notes |
| --- | --- | --- | --- |
| `sitemap` | on | `sitemap.xml` | One `<loc>` per non-paginated page, in path order; needs `site.url` |
| `rss` | on | `feed.xml` | RSS 2.0; articles only, newest first, so pages whose source file is `index.*` (home, archives) are skipped; needs `site.url` |
| `jsonfeed` | on | `feed.json` | JSON Feed 1.1 with urls and summaries, newest first; needs `site.url` |
| `robots` | on | `robots.txt` | `Allow: /`, plus a Sitemap line when `sitemap` runs and `site.url` is set |
| `llms` | on | `llms.txt`, `llms-full.txt` | Plain-text index grouped by docs/blog/pages, plus raw markdown bodies for LLM retrieval; site-relative links when `site.url` is absent |
| `search` | off | `search.json` | One document per page: `url`, `title`, `description`, `lang`, `tags`, `body` |
| `minify` | off | in place | Strips redundant whitespace from generated `.html` and shrinks copied `.css`/`.js`; opt-in, because it rewrites the bytes of every page and asset |

Generator outputs are written after pages and assets, and each file goes through
the same "write only if changed" check.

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
generator output, so a search client can poll it or fetch it once per page load.

## When a generator writes nothing

Two situations produce no file, and both are reported rather than silent.

**The site already publishes that path.** Generators run last, so a file of the
same name coming from `static/` — or from any non-page file under `srcDir` —
wins, and the generator is skipped. A `static/robots.txt` is served as written;
it is never replaced by the generator's `Allow: /`. The build prints

```
generator output skipped: the site already writes robots.txt. Rename the site file, or turn that generator off under `generate`.
```

and `fus check` names the colliding file before anything is written.

**`site.url` is missing.** `sitemap`, `rss` and `jsonfeed` build absolute links,
and a sitemap of relative URLs is invalid, so they are skipped. When the site
switched such a generator on — rather than inheriting it from the default set —
the build and `check` both say so:

```
sitemap.xml, feed.xml not written: they need `site.url`. Set it in the configuration to publish absolute links.
```

The default set stays quiet here: a site with no public URL — a preview, an
intranet build — is not broken for having no sitemap.

## Overriding a generator

Each generator has a template name. A file with that name in `_layouts` or
`_includes` replaces the whole output file, and the extension picks the engine:

| Name | Template | Output |
| --- | --- | --- |
| `sitemap` | `sitemap` | `sitemap.xml` |
| `rss` | `rss` | `feed.xml` |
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

`fus check` warns when a generator template exists but its generator is not
enabled — which now only happens when `generate` turns that generator off.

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

`minify` is off by default. It runs while each page is rendered, so a page is
written once instead of being written and then rewritten. It preserves
whitespace inside `<pre>`, `<textarea>`, `<script>` and `<style>` blocks: code
samples keep their layout and two JavaScript statements never get joined onto one
line. Because it rewrites the bytes of every page, turning it on changes the
output of an existing site and makes rendered HTML impossible to diff against a
template — which is why a site opts in by name.

It also shrinks `.css` and `.js` assets copied from `static/` and the theme,
plus the built-in stylesheet. CSS loses comments, redundant whitespace and the
`;` before `}`, but keeps every space that carries meaning: next to `+` and `-`
(`calc()` requires them) and before `:` (so a descendant selector cannot turn
into a pseudo-class). JavaScript is only compacted, not minified: indentation,
blank lines and comments go, while line breaks stay, because joining two lines
changes what automatic semicolon insertion does. Names, bundling and asset
`url()` references are untouched — the pipeline copies and shrinks, it does not
rewrite CSS.

With `assetHash` on, the hash covers the shrunk bytes, so the fingerprint names
what the file actually contains and a cached rebuild still recognises it.

## Migrating from `plugins`

0.1.x sites selected generators with a list:

```yaml
plugins: [sitemap, robots, llms]
```

That key still builds and still means exactly the names it lists, but `fus
build` and `fus check` both print a deprecation warning. The equivalent switch
block spells out what the list turned off:

```yaml
generate:
  rss: false
  jsonfeed: false
  minify: false
```

Note the reversal: the list was exhaustive, the block is an override of the
defaults. To turn everything off, write `generate: false` instead of
`plugins: []`.

## Missing output

If a generator output does not appear:

1. Confirm the switch is on — a key you leave out keeps its default, but an
   explicit `false` wins over it.
2. Confirm the name is one of the seven in the table; `fus check` reports a key
   that no generator answers to.
3. Confirm `site.url` is set, for `sitemap`, `rss` and `jsonfeed`.
4. Confirm the site does not already publish that path from `static/` or
   `srcDir`; the build prints a line when it does.
5. Confirm there is at least one page that is not an `index` file for feeds.
6. Check the build summary; a zero-write build may have reused existing files.
7. Run `clean` then `build` to regenerate from scratch.

See [caching.md](caching.md) for incremental behaviour and
[troubleshooting.md](troubleshooting.md) for other build checks.
