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

///|
async test "theme: a config and a content folder get the built-in theme" {
  // The whole point of the built-in theme: no `_layouts`, no `theme:` key, and
  // the page still comes out as a document with a stylesheet behind it.
  let root = "_build/theme-builtin-minimal"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "title: Minimal\ndescription: Two files\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Hello\n---\n# Hello\n",
  )
  let result = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.pages, content="1")
  inspect(result.assets, content="1")
  inspect(result.warnings.length(), content="0")
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("<!doctype html>"), content="true")
  inspect(html.contains("<title>Hello · Minimal</title>"), content="true")
  inspect(html.contains("href=\"/style.css\""), content="true")
  inspect(@fs.exists("\{root}/_site/style.css"), content="true")
}

///|
async test "theme: the site keeps its own layout over the built-in one" {
  let root = "_build/theme-builtin-override"
  @tests.reset_dir(root)
  @tests.write_file("\{root}/fus.config.yaml", "title: Own\nsrcDir: content\n")
  @tests.write_file("\{root}/_layouts/base.jinja", "OWN[{{ body }}]")
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Hi\n---\nhi\n")
  let result = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html, content="OWN[<p>hi</p>\n]")
  // Nothing links the built-in stylesheet, so it is not written either.
  inspect(result.assets, content="0")
  inspect(@fs.exists("\{root}/_site/style.css"), content="false")
}

///|
async test "theme: none reports pages that end up as fragments" {
  let root = "_build/theme-none-warning"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "title: Bare\nsrcDir: content\ntheme: none\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Hi\n---\nhi\n")
  let result = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.warnings.length(), content="1")
  inspect(result.warnings[0].contains("have no layout"), content="true")
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html, content="<p>hi</p>\n")
}

///|
async test "theme: a page that brings a doctype is not wrapped again" {
  let root = "_build/theme-builtin-document"
  @tests.reset_dir(root)
  @tests.write_file("\{root}/fus.config.yaml", "title: Doc\nsrcDir: content\n")
  @tests.write_file(
    "\{root}/content/index.jinja",
    "---\ntitle: Full\n---\n<!doctype html>\n<html><body>full</body></html>\n",
  )
  let result = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.warnings.length(), content="0")
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("<html><body>full</body></html>"), content="true")
  inspect(html.contains("<main class=\"site-main\">"), content="false")
}

///|
async test "theme: eject writes a theme the next build uses" {
  let root = "_build/theme-eject"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "title: Eject\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Hi\n---\nhi\n")
  let ok = @tests.within(60, async fn() {
    @lib.eject_theme(
      @lib.make_options(root, None, None, false, false, true),
      "themes/fus",
    )
  })
  inspect(ok, content="true")
  inspect(@fs.exists("\{root}/themes/fus/_layouts/base.jinja"), content="true")
  inspect(@fs.exists("\{root}/themes/fus/static/style.css"), content="true")
  // Editing the ejected layout must reach the output: the copy now wins.
  @tests.write_file(
    "\{root}/themes/fus/_layouts/base.jinja",
    "EJECTED[{{ body }}]",
  )
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
  })
  |> ignore
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html, content="EJECTED[<p>hi</p>\n]")
}
