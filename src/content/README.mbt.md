# content

Page formats: how a source file becomes HTML after templating.

Import as `justjavac/fus/content`.

- `ContentFormat::new(name, exts, render)` describes one format. `render`
  receives the already-templated body, so a format never needs to know which
  engine produced it.
- `ContentRegistry` maps extensions to formats: `builtin`, `new`, `register`,
  `find`, `names`, `extensions`, `render`.
- `render_body(body, ext, data, env, registry)` templates the body with the page
  data, then applies the format registered for the extension.

Built in: Markdown (`.md`, `.markdown`) and HTML (`.html`, `.htm`, `.jinja`,
`.j2`, `.liquid`). Adding AsciiDoc or MDX is one `register` call; the build and
the CLI stay untouched.
