# markdown

Markdown to HTML. One function, no configuration.

Import as `justjavac/fus/markdown`.

`render_markdown(text)` runs cmark with the GFM extensions Fus enables, then adds
stable heading ids and highlights fenced code blocks through
`justjavac/fus/highlight`. Ids come from `slugify`, with `-2`, `-3` suffixes when
two headings share a title, so table-of-contents links stay unique.

Templates run before this step: the body arrives with `{{ }}` already resolved,
so a fence that contains template syntax highlights the final text.

## Example

```mbt nocheck
///|
let html = render_markdown("# Hello\n\nText with `code`.")
```
