# Compiled theme change checklist

## Files

| File | Role |
| --- | --- |
| `src/theme/templates/base.mtpl` | `<!doctype>`, `<head>`, `<main>`, slots and metadata |
| `src/theme/templates/post.mtpl` | article wrapper nested inside `base` |
| `src/theme/templates/header.mtpl`, `menu.mtpl`, `footer.mtpl`, `pagination.mtpl` | compiled slot fragments |
| `src/theme/style.css` | the stylesheet asset; plain string, not a template |
| `src/theme/tpl.mbt` | codegen driver |
| `src/theme/tpl.generated.mbt` | checked-in generated code; never edit by hand |
| `src/theme/theme.mbt` | `signature()`, layout/slot names, render helpers, assets |
| `src/theme/eject.mbt` | the Jinja copy written by `theme eject` |
| `src/tests/theme_test.mbt`, `src/tests/eject_test.mbt` | signature and parity regressions |

`head` has no compiled fragment: it is the site's injection point, so there is
no `render_head` function and the build returns an empty string for it.

## Steps

```bash
# 1. edit src/theme/templates/*.mtpl

# 2. regenerate
moonx justjavac/template_codegen --scan src/theme/tpl.mbt -o src/theme/tpl.generated.mbt

# 3. let the regression test print the new signature
moon test --target native src/tests/theme_test.mbt

# 4. update signature() in src/theme/theme.mbt to that value, then re-run
moon check --target native --deny-warn
moon test --target native
moon fmt --check
```

The test asserts `theme_signature()` equals
`fus-theme/<hash of the compiled layouts>`. Bump the value only after
regenerating, and only to the value the failure prints.

## Cache check

The build folds `theme_signature()` into `shared_hash` when the compiled theme
is in use. Changing a layout must invalidate all pages rendered with it. After
the bump:

```bash
moon run src -- check --root examples/sample
moon run src -- build --root examples/sample
moon run src -- build --root examples/sample   # 0 writes, N cached
```

If the second build writes pages, inspect the shared cache sources in
`src/build/site.mbt` before assuming the cache itself is broken.

## Eject parity check

Do not change `eject.mbt` and `templates/*.mtpl` independently. A slot rename,
a new metadata field or a changed wrapper has to land in both, and the parity
test has to cover it. Eject into a scratch copy of `examples/fresh`, build it,
and confirm the shell markup and pagination are present:

```bash
tmp="$(mktemp -d)"; cp -r examples/fresh "$tmp/site"
rm -rf "$tmp/site/_site" "$tmp/site/.fus-cache"
_build/native/release/build/fus.exe theme eject --root "$tmp/site"
_build/native/release/build/fus.exe build --root "$tmp/site"
grep -q 'application/ld+json' "$tmp/site/_site/index.html"
grep -q 'class="pagination"' "$tmp/site/_site/blog/index.html"
```

The `fus-testing` skill has the full CI parity matrix if it is installed.
