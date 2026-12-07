# markdown

Markdown to HTML with writing extensions. Import as `justjavac/fus/markdown`.

`render_markdown(text)` runs cmark with the GFM extensions Fus enables, expands
shortcodes and footnotes, adds stable heading ids, replaces a `{{< toc >}}`
call, and highlights fenced code blocks through `justjavac/fus/highlight`.
Ids come from `slugify`, with `-2`, `-3` suffixes when two headings share a
title, so table-of-contents links stay unique.

Templates run before this step for page bodies; shortcodes are the exception:
`render_body` expands them while the body is still plain text so `{{< ... >}}`
is never read as a Jinja expression. Code fences, inline code and `{% raw %}`
blocks are left alone.

`render_markdown_with(text, shortcodes, max_level)` returns both the HTML and
the `TocEntry` values collected while adding anchors. `render_toc` formats
those entries, and `ShortcodeRegistry` holds built-in and custom shortcodes.

## Example

```mbt nocheck
///|
let html = render_markdown("# Hello\n\nA note[^one].\n\n[^one]: The note.")
```
