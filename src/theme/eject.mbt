// The built-in theme as files a site can own.
//
// `fus theme eject` writes these verbatim. They are a copy: the compiled theme
// keeps moving and this one does not, so the upgrade path is to eject again
// into a scratch directory and diff the two.
//
// The templates read `page.seo`, which the build resolves before it renders a
// layout. That is why `base.jinja` does not rebuild canonical URLs, Open Graph
// values or JSON-LD in template syntax: one implementation, two consumers.
//
// The engine runs with `trim_blocks` and `lstrip_blocks`, so a `%}` swallows the
// newline after it. A file that is `{% include %}`d therefore ends with a blank
// line: the trailing newline of a template is stripped, and the extra one is
// what the shell needs after the include tag.

///|
/// Files a site owns after `fus theme eject`, as `(path, contents)` relative to
/// the target directory.
pub fn ejected() -> Array[(String, String)] {
  [
    ("README.md", readme()),
    ("_layouts/base.jinja", base_template()),
    ("_layouts/post.jinja", post_template()),
    ("_layouts/head.jinja", head_template()),
    ("_includes/header.jinja", header_template()),
    ("_includes/menu.jinja", menu_template()),
    ("_includes/footer.jinja", footer_template()),
    ("_includes/pagination.jinja", pagination_template()),
    ("static/style.css", stylesheet()),
  ]
}

///|
/// What the ejected directory is, and how to keep it current.
pub fn readme() -> String {
  "# Ejected theme\n\n`fus theme eject` wrote these files from the theme compiled into the Fus\nbinary. They are a copy, not a link: Fus keeps improving the compiled theme,\nand this directory does not change with it.\n\n- `_layouts/base.jinja` — the document shell\n- `_layouts/post.jinja` — an article\n- `_layouts/head.jinja` — the `<head>` slot the shell includes\n- `_includes/header.jinja`, `menu.jinja`, `footer.jinja`, `pagination.jinja`\n- `static/style.css` — the stylesheet\n\n`theme: fus` now selects this directory, because `themes/fus` exists; delete it\nto fall back to the compiled theme.\n\nTo upgrade, eject into an empty directory with the new Fus and compare:\n\n```sh\nfus theme eject .fus-theme-next && diff -r themes/fus .fus-theme-next\n```\n"
}

// The document shell. `page.seo` carries the metadata and the slots are
// includes, so a site can replace one piece without copying the shell.

///|
fn base_template() -> String {
  let text =
    #|<!doctype html>
    #|<html lang="{{ page.lang or 'en' }}">
    #|<head>
    #|  <meta charset="utf-8">
    #|  <meta name="viewport" content="width=device-width, initial-scale=1">
    #|  <title>{{ page.seo.title }}</title>
    #|{% if page.seo.description %}  <meta name="description" content="{{ page.seo.description }}">
    #|{% endif %}{% if page.seo.canonical %}  <link rel="canonical" href="{{ page.seo.canonical | safe }}">
    #|{% endif %}{% for alternate in page.seo.alternates %}  <link rel="alternate" hreflang="{{ alternate.code }}" href="{{ alternate.url | safe }}">
    #|{% endfor %}  <meta property="og:type" content="{{ page.seo.og_type }}">
    #|  <meta property="og:site_name" content="{{ page.seo.site_title }}">
    #|  <meta property="og:title" content="{{ page.seo.og_title }}">
    #|{% if page.seo.description %}  <meta property="og:description" content="{{ page.seo.description }}">
    #|{% endif %}{% if page.seo.canonical %}  <meta property="og:url" content="{{ page.seo.canonical | safe }}">
    #|{% endif %}  <meta property="og:locale" content="{{ page.seo.og_locale }}">
    #|  <meta name="twitter:card" content="summary">
    #|{% if page.seo.json_ld %}  <script type="application/ld+json">{{ page.seo.json_ld | safe }}</script>
    #|{% endif %}  <meta name="generator" content="Fus">
    #|  <link rel="stylesheet" href="{{ page.root | safe }}/style.css">
    #|{% include "head" %}
    #|</head>
    #|<body>
    #|{% include "header" %}
    #|  <main class="site-main">
    #|{{ body }}
    #|{% if pagination %}{% include "pagination" %}
    #|{% endif %}  </main>
    #|{% include "footer" %}
    #|</body>
    #|</html>
  "\{text}\n\n"
}

///|
fn post_template() -> String {
  let text =
    #|---
    #|layout: base
    #|---
    #|<article class="post">
    #|  <h1>{{ page.title }}</h1>
    #|{% if page.date %}  <p class="post-meta"><time datetime="{{ page.date }}">{{ page.date | date("en") }}</time></p>
    #|{% endif %}{{ body }}
    #|</article>
  "\{text}\n"
}

// No compiled default: the shell includes this file, and a site that overrides
// it adds tags without touching the rest of `<head>`.

///|
fn head_template() -> String {
  "{# Extra <head> tags; the shell includes this after its own metadata. #}\n\n"
}

///|
fn header_template() -> String {
  let text =
    #|  <header class="site-header">
    #|    <a class="site-title" href="{{ page.root | safe }}{{ page.base | safe }}/">{{ site.title or "Home" }}</a>
    #|    <nav class="site-nav">
    #|{% include "menu" %}
    #|    </nav>
    #|  </header>
  "\{text}\n\n"
}

///|
fn menu_template() -> String {
  let text =
    #|      <a href="{{ page.root | safe }}{{ page.base | safe }}/">Home</a>
    #|{% if page.collections and page.collections.blog %}      <a href="{{ page.root | safe }}{{ page.base | safe }}/blog/">Blog</a>
    #|{% endif %}
  "\{text}\n\n"
}

///|
fn footer_template() -> String {
  let text =
    #|  <footer class="site-footer">
    #|    <p>{% if site.description %}{{ site.description }} · {% endif %}Built with <a href="https://fus.justjavac.com/">Fus</a></p>
    #|  </footer>
  "\{text}\n\n"
}

///|
fn pagination_template() -> String {
  let text =
    #|  <nav class="pagination">
    #|{% if pagination.prev %}    <a class="pagination-prev" rel="prev" href="{{ page.root | safe }}{{ pagination.prev | safe }}">Previous</a>
    #|{% endif %}{% if pagination.next %}    <a class="pagination-next" rel="next" href="{{ page.root | safe }}{{ pagination.next | safe }}">Next</a>
    #|{% endif %}  </nav>
  "\{text}\n\n"
}
