# highlight

Dependency-free syntax highlighting for fenced code blocks. It emits spans with
`hl-*` classes; the stylesheet owns the colours.

Import as `justjavac/fus/highlight`.

- `highlight_code(code, lang)` tokenizes one block: keywords, comments and
  strings are wrapped, everything else is copied through. Unknown languages are
  escaped and returned unchanged, so any fence tag is safe.
- `highlight_html(html)` rewrites every `<pre><code class="language-x">` block
  of a rendered page. Plain code blocks and inline code are left untouched.

Supported languages are listed in
[formats.md](../../docs/references/formats.md); adding one means adding a
`LangSpec` in `highlight.mbt`.
