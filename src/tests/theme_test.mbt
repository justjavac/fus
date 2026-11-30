// Regression tests for theme fallbacks and site overrides.

///|
async test "theme: layouts, includes, data and assets are overridden by the site" {
  let root = "_build/theme-basic"
  @tests.reset_dir(root)
  for
    dir in [
      "themes/basic/_layouts", "themes/basic/_includes", "themes/basic/_data", "themes/basic/static",
      "_data", "static",
    ] {
    @tests.ensure_dir("\{root}/\{dir}")
  }
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Theme\ntheme: basic\nsrcDir: content\nlayout: base\n",
  )
  @tests.write_file(
    "\{root}/themes/basic/_layouts/base.jinja",
    "THEME[{% include \"note\" %}]{{ body }}",
  )
  @tests.write_file("\{root}/themes/basic/_includes/note.jinja", "theme-note")
  @tests.write_file(
    "\{root}/themes/basic/_data/site.yaml",
    "author: Theme\nheadline: FromTheme\n",
  )
  @tests.write_file("\{root}/themes/basic/static/theme.txt", "theme-asset")
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "SITE[{% include \"note.jinja\" %}]{{ body }}",
  )
  @tests.write_file("\{root}/_includes/note.jinja", "site-note")
  @tests.write_file("\{root}/_data/site.yaml", "author: Site\n")
  @tests.write_file("\{root}/static/theme.txt", "site-asset")
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\n---\n{{ data.site.author }}/{{ data.site.headline }}\n",
  )
  let result = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.pages, content="1")
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("SITE[site-note]"), content="true")
  inspect(html.contains("Site/FromTheme"), content="true")
  let asset = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/theme.txt")
  })
  inspect(asset, content="site-asset")
  // A second, cached build must not restore the theme version of the asset.
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let asset_again = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/theme.txt")
  })
  inspect(asset_again, content="site-asset")
}

///|
async test "theme: a theme-only layout and path-style themes work" {
  let root = "_build/theme-path"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/shared/_layouts")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Theme\ntheme: ./shared\nsrcDir: content\nlayout: base\n",
  )
  @tests.write_file(
    "\{root}/shared/theme.yaml",
    "layout: base\npermalink: /pages/:path/\n",
  )
  @tests.write_file(
    "\{root}/shared/_layouts/base.jinja",
    "<main>{{ body }}</main>",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nbody\n")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let html = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/pages/index.html")
  })
  inspect(html.contains("<p>body</p>"), content="true")
}

///|
async test "check: a missing theme directory is an error" {
  let root = "_build/theme-missing"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Theme\ntheme: absent\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nbody\n")
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.is_ok(), content="false")
  let found = report.issues.any(fn(issue) {
    issue.message.contains("theme directory")
  })
  inspect(found, content="true")
}
