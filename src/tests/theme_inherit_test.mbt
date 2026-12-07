// A theme may extend another theme through `theme.yaml`. The parent supplies
// layouts, includes, data and assets; the child overrides only what it changes,
// so a site can ship a small theme on top of a shared one.

///|
async test "theme: extends inherits layouts, includes, data and assets" {
  let root = "_build/theme-extends"
  @tests.reset_dir(root)
  for
    dir in [
      "themes/base/_layouts", "themes/base/_includes", "themes/base/_data", "themes/base/static",
      "themes/child/_layouts", "themes/child/_includes", "themes/child/_data", "themes/child/static",
    ] {
    @tests.ensure_dir("\{root}/\{dir}")
  }
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Child\ntheme: child\nsrcDir: content\nlayout: base\n",
  )
  @tests.write_file("\{root}/themes/child/theme.yaml", "extends: base\n")
  // The parent owns the shell; the child only replaces the include it cares
  // about, and keeps the parent's other data key.
  @tests.write_file(
    "\{root}/themes/base/_layouts/base.jinja",
    "PARENT[{% include \"note\" %}]{{ body }}",
  )
  @tests.write_file("\{root}/themes/base/_includes/note.jinja", "parent-note")
  @tests.write_file(
    "\{root}/themes/base/_data/site.yaml",
    "author: Parent\nheadline: ParentHeadline\n",
  )
  @tests.write_file("\{root}/themes/base/static/brand.txt", "parent-brand")
  @tests.write_file("\{root}/themes/child/_includes/note.jinja", "child-note")
  @tests.write_file("\{root}/themes/child/_data/site.yaml", "author: Child\n")
  @tests.write_file("\{root}/themes/child/static/brand.txt", "child-brand")
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\n---\n{{ data.site.author }}/{{ data.site.headline }}\n",
  )
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.pages, content="1")
  let html = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  // The layout comes from the parent, the include from the child.
  inspect(html.contains("PARENT[child-note]"), content="true")
  // Data merges key by key: the child's `author` wins, the parent's `headline`
  // survives.
  inspect(html.contains("Child/ParentHeadline"), content="true")
  let asset = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/brand.txt")
  })
  inspect(asset, content="child-brand")
  // The overridden parent file must not be left behind by a second build.
  let second = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(second.writes, content="0")
  let asset_again = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/brand.txt")
  })
  inspect(asset_again, content="child-brand")
}

///|
async test "theme: check sees the layouts and includes of a parent theme" {
  // `check` reads the same chain as the build. When it looked only at the
  // active theme directory, every layout inherited from a parent was reported
  // as missing and the site failed validation while it built fine.
  let root = "_build/theme-extends-check"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/themes/base/_layouts")
  @tests.ensure_dir("\{root}/themes/base/_includes")
  @tests.ensure_dir("\{root}/themes/base/static")
  @tests.ensure_dir("\{root}/themes/child")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Child\ntheme: child\nsrcDir: content\nlayout: base\n",
  )
  @tests.write_file("\{root}/themes/child/theme.yaml", "extends: base\n")
  @tests.write_file(
    "\{root}/themes/base/_layouts/base.jinja",
    "PARENT[{% include \"note\" %}]{{ body }}",
  )
  @tests.write_file("\{root}/themes/base/_includes/note.jinja", "parent-note")
  @tests.write_file("\{root}/themes/base/static/brand.txt", "parent-brand")
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\n---\n{% include \"note.jinja\" %}\n",
  )
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="0")
  inspect(report.warnings, content="0")
  inspect(report.pages, content="1")
}

///|
async test "theme: a theme may not extend itself" {
  // A cycle in `extends` would recurse forever. The chain stops at the first
  // repeated path, so the theme still builds on its own.
  let root = "_build/theme-extends-cycle"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/themes/loop/_layouts")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Loop\ntheme: loop\nsrcDir: content\nlayout: base\n",
  )
  @tests.write_file("\{root}/themes/loop/theme.yaml", "extends: loop\n")
  @tests.write_file(
    "\{root}/themes/loop/_layouts/base.jinja",
    "LOOP[{{ body }}]",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.pages, content="1")
  let html = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html, content="LOOP[<p>hi</p>\n]")
}
