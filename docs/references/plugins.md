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
| `sitemap` | `sitemap.xml` | One `<loc>` per non-paginated page; uses `site.url` and `date` |
| `rss` or `feed` | `feed.xml` | RSS 2.0; articles only, so pages whose source file is `index.*` (home, archives) are skipped |
| `jsonfeed` | `feed.json` | JSON Feed 1.1 with urls and summaries |
| `robots` | `robots.txt` | `Allow: /`, plus a Sitemap line using `site.url` when `sitemap` is enabled too |
| `llms` | `llms.txt`, `llms-full.txt` | Plain-text index grouped by docs/blog/pages, plus raw markdown bodies for LLM retrieval |
| `minify` | in-place | Strips redundant whitespace from generated `.html` |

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
