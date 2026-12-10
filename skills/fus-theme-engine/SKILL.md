---
name: fus-theme-engine
description: Change, regenerate, eject or debug the Fus built-in theme and template engines. Use when editing .mtpl layouts, slots or metadata, bumping the theme signature, keeping theme eject byte-for-byte in sync, adding a Jinja/Liquid filter or shortcode, or resolving why a site layout overrides the compiled theme. Also use for "Fus 主题", "template filter", "theme eject", "mtpl codegen".
license: MIT
metadata:
  author: justjavac
  version: "1.0.0"
---

# Fus theme and template engine work

## Two themes, one resolution order

Fus ships a theme **compiled into the binary**: `src/theme/templates/*.mtpl`
files are compiled by `justjavac/template`, so rendering a page parses no
template. A site can also own theme files under `themes/<name>/`.

Resolution is site first, compiled second:

- `_layouts/base.jinja` replaces the whole shell including canonical,
  Open Graph and JSON-LD; prefer `_layouts/head.jinja` when you only want to
  add tags. `_layouts/post.jinja` replaces just the article wrapper.
- `theme: fus` selects the built-in theme; omitting `theme` picks it by
  default; `theme: none` renders bodies with no shell.
- A directory named `themes/fus/` beats the compiled theme of the same name.
  A leftover eject is therefore a common reason a theme fix "does nothing".
- Names carry no extension: `_layouts/base.liquid` can replace the compiled
  `base`. The engine is chosen per file by extension — `.jinja` / `.j2` use
  Jinja, `.liquid` uses Liquid.

Slots are fragments of the compiled `base`: `head`, `header`, `menu`, `footer`,
`pagination`. `head` is an injection point with no compiled fragment. Slot
resolution lives in the build (`src/build/theme.mbt`), not in `src/theme`,
because it needs the template environment.

## Changing the compiled theme

1. Edit `src/theme/templates/*.mtpl` (or the stylesheet in `src/theme/`).
2. Regenerate the checked-in template code:

   ```bash
   moonx justjavac/template_codegen --scan src/theme/tpl.mbt -o src/theme/tpl.generated.mbt
   ```

3. Run `moon test --target native` and read the `theme_test.mbt` failure: it
   prints the new signature. Bump `@theme.signature()` to that value.
4. Build a site twice. The compiled theme revision is part of the shared cache
   key, so a stale signature leaves cached pages with the old markup.

A compiled-layout change is not just a source edit: without steps 2 and 3 the
code compiles but the binary still renders the previous theme. See
[references/theme-codegen.md](references/theme-codegen.md).

## Eject parity

`fus theme eject` writes the compiled theme as editable Jinja files. The Jinja
copy must render **byte-for-byte** what the compiled layout renders, including
shell, metadata and pagination. `src/theme/eject.mbt` owns that copy;
`src/tests/eject_test.mbt` builds both and compares.

- Eject into a scratch directory or a disposable site copy, never into
  `examples/sample/themes/` or `examples/fresh/themes/` — that changes what
  those committed examples build.
- Ejected files are a copy, not a link. After a Fus upgrade, eject into an
  empty directory and diff against the site's copy.
- Verify ejected builds contain `application/ld+json`, `rel="canonical"`,
  `class="site-header"` and `class="pagination"` before calling parity done.

## Adding filters or engines

- Register site-wide filters in `src/engine/engine.mbt` / `filters.mbt`;
  `builtin.mbt` holds defaults. `register_filter` exposes them to both engines.
- Liquid 0.2.0 has no custom-filter hook, so `liquid_filters.mbt` rewrites
  filtered expressions into registered functions. Keep that path in sync when
  adding a filter; `src/tests/engine_test.mbt` guards it.
- `safe_html` marks trusted markup; the `markdown` filter marks its own output
  safe. Template output is escaped by default.
- A new data format extends `FormatRegistry`; a new page body format extends
  `ContentRegistry`. Neither belongs in the build pipeline.

## Debugging template output

Templates expand **before** Markdown conversion. A literal
`{% include "menu.jinja" %}` in a documentation page is executed; wrap such
examples in `{% raw %} … {% endraw %}` or a fenced code block. A failed template
renders as a visible `<!-- template error: … -->` comment, and `build` reports
`template errors in N page(s)`. `fus check` ignores examples inside code spans
and can therefore be clean while the build still fails.

Use `{{ page | json }}` in a scratch page to inspect the available context:
front matter is under `page.*`, site metadata under `site.*`, full config under
`config.*`, data files under `data.*`. Missing `get_path` segments return null,
so a typo looks like an empty value.
