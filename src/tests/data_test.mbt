// Regression tests for `_data` nesting and generated URLs.

///|
async test "data: nested data files land at their full path" {
  let root = "_build/build-nested-data"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Data\nsrcDir: content\n",
  )
  @tests.ensure_dir("\{root}/_data/nav")
  @tests.write_file("\{root}/_data/nav/links.yaml", "home: Home\nblog: Blog\n")
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\n---\n[{{ data.nav.links.home }}] [{{ data.nav.links.blog }}]\n",
  )
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.pages, content="1")
  let html = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("[Home] [Blog]"), content="true")
}

///|
async test "build: the root page URL has a single slash" {
  let root = "_build/build-root-url"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Root\n  url: https://example.com\nsrcDir: content\nplugins: [sitemap]\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let sitemap = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/sitemap.xml")
  })
  inspect(sitemap.contains("<loc>https://example.com/</loc>"), content="true")
}
