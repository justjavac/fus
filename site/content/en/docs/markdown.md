---
title: Markdown and highlighting
description: What the renderer supports, how heading anchors work, and the CSS classes a highlighted block emits.
layout: doc
nav: docs
doc: markdown
---
# Markdown and highlighting

`render_markdown` wraps `moonbit-community/cmark` (CommonMark + GFM), then adds
heading anchors and syntax highlighting. Raw HTML passes through untouched,
because page bodies are trusted content.

## Supported syntax

- ATX and setext headings, with an `id` added to every heading
- Fenced and indented code blocks
- GFM tables with alignment, task lists, strikethrough
- Ordered, unordered and nested lists, blockquotes, rules, hard breaks
- Inline emphasis, strong, code, links, images, reference links

Duplicate headings get a numeric suffix, the way most static site generators do
it: `intro`, `intro-2`, `intro-3`.

## Footnotes, shortcodes and TOC

Footnotes use a `[^label]` reference and a definition on its own line. Fus
numbers them by first use, adds backlinks, and collects the notes at the end:

```markdown
Fus is small[^size], and fast[^speed].

[^size]: One native executable.
[^speed]: Incremental builds cache unchanged pages.
```

Shortcodes are expanded before the template engine, so their delimiters are
never misread as template expressions. The built-ins are `toc`, `note`,
`warning`, `tip`, `figure` and `details`:

{% raw %}
```text
{{< toc >}}
{{< note >}}A **Markdown** body.{{< /note >}}
{{< figure src="logo.png" alt="Logo" caption="The logo" >}}
```
{% endraw %}

The `toc` shortcode builds a navigation list from the page headings, using the
same ids as their anchors. Embedders can register more with
`TemplateEnv::register_shortcode`. Examples inside code fences, inline code or
raw blocks stay untouched, so this page can show the syntax itself.

## Code highlighting

A fence tag is all it takes. Fus tokenizes the block and emits `hl-*` classes —
no JavaScript, no inline colours, no theme baked into the binary.

```moonbit
/// Build the site.
pub async fn build_site(options : BuildOptions) -> BuildResult {
  let cfg = @config.load_config(options.root, options.config, options.dest)
  println("built \{cfg.dest}")
  BuildResult::{ pages: 1 }
}
```

| Class | Token |
| --- | --- |
| `hl-kw` | Keywords (`fn`, `let`, `if`, `const`) |
| `hl-str` | String and character literals |
| `hl-num` | Numbers |
| `hl-com` | Comments |
| `hl-fn` | Function names (identifier followed by `(`) |
| `hl-typ` | Capitalised identifiers, namespaces |
| `hl-attr` | Keys in data files, HTML attributes |
| `hl-tag` | HTML / XML tag names |
| `hl-op` | Operators |

Supported fence tags: `moonbit`, `rust`, `javascript` / `typescript`, `python`,
`go`, `c` / `cpp`, `bash` / `sh`, `json`, `yaml` / `toml` / `ini`, `css`, and
`html` / `xml` / `svg`. An unknown tag is escaped and emitted without spans, so
the code is never lost.

Style the classes once in your stylesheet:

```css
pre { background: #0b0c0e; padding: 16px 18px; border-radius: 8px; }
.hl-kw { color: #ff7b72; }
.hl-str { color: #a5d6ff; }
.hl-com { color: #8b949e; font-style: italic; }
```

## Templating runs first

A page body is rendered by the template engine before Markdown sees it, so a
loop can generate list items or table rows that Markdown then parses as real
blocks:

{% raw %}
```jinja
{% for tag in page.tags %}
- {{ tag }}
{% endfor %}
```
{% endraw %}

## Anchors and links

Every heading gets a stable slug, so `[Configuration](../configuration/#built-in-generators)`
works without extra configuration. Slugs are lowercased, keep non-ASCII
characters so CJK headings stay readable, and are de-duplicated.

## Tasks and tables

| Feature | Syntax | Output |
| --- | --- | --- |
| Table | `\| a \| b \|` | `<table>` with alignment |
| Task list | `- [x] done` | `<input type="checkbox" checked>` |
| Strike | `~~gone~~` | `<del>gone</del>` |
