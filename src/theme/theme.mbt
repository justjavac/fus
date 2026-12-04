// The theme that ships inside the binary.
//
// A site with a config file and a content folder and nothing else gets this
// theme: layouts, a stylesheet and the shell around every page. It is the answer
// to "where does the HTML document come from" for a site that never wrote one.
//
// The files are strings rather than embedded resources so that `fus theme eject`
// writes exactly what the build used, and so this package has no filesystem
// dependency at all.

///|
/// The name a site uses to select this theme.
///
/// `theme: fus` picks it explicitly; omitting `theme` picks it by default, and
/// `theme: none` turns it off.
pub let name : String = "fus"

///|
/// Whether `value` names the built-in theme.
///
/// Comparison is case-insensitive and ignores surrounding spaces, so `Fus` and
/// ` fus ` both resolve here; a path such as `themes/fus` does not.
pub fn has(value : StringView) -> Bool {
  @core.trim(value).to_lower() == name
}

// One `(file name, contents)` pair per layout, in the order they are written.

///|
/// Layout files of the built-in theme.
///
/// `base` is the document shell; `post` is an article wrapper that extends it.
pub fn layouts() -> Array[(String, String)] {
  [("base.jinja", base_layout()), ("post.jinja", post_layout())]
}

///|
/// Static assets of the built-in theme.
///
/// The theme keeps its whole look in one stylesheet, which the base layout links
/// at `<base>/style.css`.
pub fn assets() -> Array[(String, String)] {
  [("style.css", stylesheet())]
}

// The document shell every page lands in.

///|
fn base_layout() -> String {
  let text =
    #|<!doctype html>
    #|<html lang="{{ page.lang or 'en' }}">
    #|<head>
    #|  <meta charset="utf-8">
    #|  <meta name="viewport" content="width=device-width, initial-scale=1">
    #|  <title>{% if page.title %}{{ page.title }}{% if site.title %} · {{ site.title }}{% endif %}{% elif site.title %}{{ site.title }}{% else %}Home{% endif %}</title>
    #|  {% if page.description %}<meta name="description" content="{{ page.description }}">{% endif %}
    #|  {% if site.url %}<link rel="canonical" href="{{ site.url | safe }}{{ page.url | safe }}">{% endif %}
    #|  <meta name="generator" content="Fus">
    #|  <link rel="stylesheet" href="{{ page.base | safe }}/style.css">
    #|</head>
    #|<body>
    #|  <header class="site-header">
    #|    <a class="site-title" href="{{ page.base | safe }}/">{% if site.title %}{{ site.title }}{% else %}Home{% endif %}</a>
    #|    <nav class="site-nav">
    #|      <a href="{{ page.base | safe }}/">Home</a>
    #|      {% if collections.blog %}<a href="{{ page.base | safe }}/blog/">Blog</a>{% endif %}
    #|    </nav>
    #|  </header>
    #|  <main class="site-main">
    #|{{ body }}
    #|  </main>
    #|  <footer class="site-footer">
    #|    <p>{% if site.description %}{{ site.description }} · {% endif %}Built with <a href="https://fus.justjavac.com/">Fus</a></p>
    #|  </footer>
    #|</body>
    #|</html>
  text
}

// Article wrapper for `collections.blog` entries.

///|
fn post_layout() -> String {
  let text =
    #|---
    #|layout: base
    #|---
    #|<article class="post">
    #|  <h1>{{ page.title }}</h1>
    #|  {% if page.date %}<p class="post-meta"><time datetime="{{ page.date }}">{{ page.date | date("en") }}</time></p>{% endif %}
    #|{{ body }}
    #|</article>
  text
}

// The whole look of the theme: readable defaults, one column, no JavaScript.

///|
fn stylesheet() -> String {
  let text =
    #|:root {
    #|  color-scheme: light dark;
    #|  --bg: #ffffff;
    #|  --text: #1c1c1e;
    #|  --muted: #6b6b70;
    #|  --line: #e4e4e7;
    #|  --panel: #f6f6f7;
    #|  --accent: #2563eb;
    #|}
    #|
    #|@media (prefers-color-scheme: dark) {
    #|  :root {
    #|    --bg: #111113;
    #|    --text: #e8e8ea;
    #|    --muted: #9a9aa2;
    #|    --line: #2a2a2f;
    #|    --panel: #19191c;
    #|    --accent: #7aa2ff;
    #|  }
    #|}
    #|
    #|*,
    #|*::before,
    #|*::after {
    #|  box-sizing: border-box;
    #|}
    #|
    #|html {
    #|  -webkit-text-size-adjust: 100%;
    #|}
    #|
    #|body {
    #|  margin: 0;
    #|  background: var(--bg);
    #|  color: var(--text);
    #|  font: 16px/1.7 ui-sans-serif, system-ui, -apple-system, "Segoe UI", Roboto,
    #|    "Helvetica Neue", Arial, "Noto Sans", "PingFang SC", "Hiragino Sans GB",
    #|    "Microsoft YaHei", sans-serif;
    #|}
    #|
    #|a {
    #|  color: var(--accent);
    #|  text-decoration: none;
    #|}
    #|
    #|a:hover {
    #|  text-decoration: underline;
    #|}
    #|
    #|.site-header {
    #|  display: flex;
    #|  flex-wrap: wrap;
    #|  align-items: baseline;
    #|  justify-content: space-between;
    #|  gap: 12px 24px;
    #|  max-width: 46rem;
    #|  margin: 0 auto;
    #|  padding: 28px 24px 20px;
    #|  border-bottom: 1px solid var(--line);
    #|}
    #|
    #|.site-title {
    #|  color: var(--text);
    #|  font-size: 18px;
    #|  font-weight: 650;
    #|  letter-spacing: -0.01em;
    #|}
    #|
    #|.site-nav {
    #|  display: flex;
    #|  gap: 18px;
    #|  font-size: 15px;
    #|}
    #|
    #|.site-nav a {
    #|  color: var(--muted);
    #|}
    #|
    #|.site-nav a:hover {
    #|  color: var(--text);
    #|}
    #|
    #|.site-main {
    #|  max-width: 46rem;
    #|  margin: 0 auto;
    #|  padding: 36px 24px 64px;
    #|}
    #|
    #|.site-main > :first-child {
    #|  margin-top: 0;
    #|}
    #|
    #|h1, h2, h3, h4 {
    #|  line-height: 1.3;
    #|  letter-spacing: -0.01em;
    #|  margin: 2em 0 0.6em;
    #|}
    #|
    #|h1 {
    #|  font-size: 2rem;
    #|  margin-top: 0;
    #|}
    #|
    #|h2 {
    #|  font-size: 1.4rem;
    #|}
    #|
    #|p, ul, ol, blockquote, pre, table {
    #|  margin: 0 0 1.1em;
    #|}
    #|
    #|img {
    #|  max-width: 100%;
    #|  height: auto;
    #|}
    #|
    #|blockquote {
    #|  margin-left: 0;
    #|  padding: 0.2em 0 0.2em 1em;
    #|  border-left: 3px solid var(--line);
    #|  color: var(--muted);
    #|}
    #|
    #|code, pre {
    #|  font-family: ui-monospace, SFMono-Regular, "SF Mono", Menlo, Consolas,
    #|    "Liberation Mono", monospace;
    #|  font-size: 0.9em;
    #|}
    #|
    #|code {
    #|  padding: 0.15em 0.35em;
    #|  border-radius: 4px;
    #|  background: var(--panel);
    #|}
    #|
    #|pre {
    #|  overflow-x: auto;
    #|  padding: 14px 16px;
    #|  border: 1px solid var(--line);
    #|  border-radius: 8px;
    #|  background: var(--panel);
    #|}
    #|
    #|pre code {
    #|  padding: 0;
    #|  background: none;
    #|}
    #|
    #|table {
    #|  width: 100%;
    #|  border-collapse: collapse;
    #|  font-size: 0.95em;
    #|}
    #|
    #|th, td {
    #|  padding: 8px 10px;
    #|  border-bottom: 1px solid var(--line);
    #|  text-align: left;
    #|}
    #|
    #|th {
    #|  font-weight: 600;
    #|}
    #|
    #|hr {
    #|  height: 1px;
    #|  margin: 2.4em 0;
    #|  border: 0;
    #|  background: var(--line);
    #|}
    #|
    #|.post-meta {
    #|  color: var(--muted);
    #|  font-size: 14px;
    #|}
    #|
    #|.site-footer {
    #|  max-width: 46rem;
    #|  margin: 0 auto;
    #|  padding: 20px 24px 40px;
    #|  border-top: 1px solid var(--line);
    #|  color: var(--muted);
    #|  font-size: 13px;
    #|}
  text
}
