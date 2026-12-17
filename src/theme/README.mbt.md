# theme

The theme compiled into the binary.

Import as `justjavac/fus/theme`.

`fus` ships with one theme so that a site with a config file and a content folder
still renders a document. The layouts are `.mtpl` files compiled by
`justjavac/template` — rendering a page parses no template at all. One stylesheet
carries the whole look:

| File | Role |
| --- | --- |
| `templates/base.mtpl` | `<!doctype>`, `<head>`, `<main>`; assembles the slots and writes the metadata |
| `templates/post.mtpl` | article wrapper; title, date, body. `base` wraps it |
| `templates/header.mtpl` | site title and the nav container |
| `templates/menu.mtpl` | nav items: Home, and Blog when a `blog` collection exists |
| `templates/footer.mtpl` | description and the "Built with Fus" line |
| `templates/pagination.mtpl` | previous/next links of a paginated listing |
| `style.css` | one column, system fonts, light and dark by `prefers-color-scheme` |

`base` is split into slots so a site can replace one fragment instead of copying
the shell. A slot is a file named `head`, `header`, `menu`, `footer` or
`pagination` in `_layouts` or `_includes`; it wins over the compiled default
and the rest of the shell stays. The resolution lives in the build
(`theme_slot`), because it needs the template environment.
`head` has no compiled fragment: it is the injection point, so `render_*` has no
function for it and the build returns an empty string.

`base` also writes the document metadata, so a site with no layouts still has a
complete `<head>`: title, description, canonical, one `hreflang` link per real
translation (plus an `x-default` entry), Open Graph and Twitter tags, and a
JSON-LD block whose `@type` follows the page — language root, dated post,
paginated listing, plain page. `ThemeMeta` groups those fields, so `render_shell`
takes one struct and the six fragments instead of fifteen positional strings.

`layout_names()` lists the layouts, `has_layout(name)` answers whether one is
compiled, and `render_shell` / `render_article` render them from plain strings.
`assets()` returns `(file name, contents)` pairs for the stylesheet. The build
writes it whenever the compiled `base` can still be used — that is, when the site
has not replaced `base` — because only that layout links it.

A site overrides a layout or a slot by name: put `_layouts/base.jinja` (or
`.liquid`, or any registered engine) in the site and it replaces the compiled
`base` while `post` keeps coming from the binary. The same goes for
`_includes/header.jinja` and the other slots.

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
