# theme

The theme compiled into the binary.

Import as `justjavac/fus/theme`.

`fus` ships with one theme so that a site with a config file and a content folder
still renders a document. It provides two layouts and one stylesheet:

| File | Role |
| --- | --- |
| `base.jinja` | `<!doctype>`, `<head>`, header/nav, `<main>{{ body }}</main>`, footer |
| `post.jinja` | article wrapper extending `base`; title, date, body |
| `style.css` | one column, system fonts, light and dark by `prefers-color-scheme` |

`layouts()` and `assets()` return `(file name, contents)` pairs. The build writes
the stylesheet only when a page actually lands in a built-in layout, and
`fus theme eject` writes the same strings to disk, so there is exactly one copy
of the theme's text in the project.

Resolution lives in `justjavac/fus/build` (`resolve_theme`, `page_shell`), not
here: this package knows what the theme *is*, not when it is used.
