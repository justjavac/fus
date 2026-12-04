# theme

The theme compiled into the binary.

Import as `justjavac/fus/theme`.

`fus` ships with one theme so that a site with a config file and a content folder
still renders a document. The layouts are `.mtpl` files compiled by
`justjavac/template` — rendering a page parses no template at all. One stylesheet
carries the whole look:

| File | Role |
| --- | --- |
| `templates/base.mtpl` | `<!doctype>`, `<head>`, header/nav, `<main>`, footer |
| `templates/post.mtpl` | article wrapper; title, date, body. `base` wraps it |
| `style.css` | one column, system fonts, light and dark by `prefers-color-scheme` |

`layout_names()` lists the layouts, `has_layout(name)` answers whether one is
compiled, and `render_shell` / `render_article` render them from plain strings.
`assets()` returns `(file name, contents)` pairs for the stylesheet, which the
build writes only when a page actually landed in a compiled layout.

A site overrides a layout by name: put `_layouts/base.jinja` (or `.liquid`, or any
registered engine) in the site and it replaces the compiled `base` while `post`
keeps coming from the binary.

Resolution lives in `justjavac/fus/build` (`resolve_theme`, `page_shell`,
`render_builtin`), not here: this package knows what the theme *is*, not when it
is used.

## Regenerating the layouts

`tpl.generated.mbt` is checked in. After editing a `.mtpl`:

```bash
moonx justjavac/template_codegen --scan src/theme/tpl.mbt -o src/theme/tpl.generated.mbt
```

Then update `signature()` to the value the `theme_test.mbt` failure prints: the
build folds that string into its cache key, and a stale value leaves cached pages
with the previous markup.
