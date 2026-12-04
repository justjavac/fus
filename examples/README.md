# Examples

Two buildable sites, both exercised by CI on every push:

- `sample/` — the sample site the docs point at. Run
  `fus check --root examples/sample` and `fus build --root examples/sample`.
- `fresh/` — the verbatim output of `fus new`. CI re-runs the scaffold into a
  temporary directory and `diff -r`s it against this one, so a change to the
  `init` template must land here in the same commit.

Both render through the built-in `fus` theme: the shell, the stylesheet and the
SEO tags come from the binary, and the only layout file they own is
`_layouts/head.jinja`, which adds a `<meta name="author">` to one slot.

Neither directory is published. The live site at https://fus.justjavac.com is
built from `site/`.
