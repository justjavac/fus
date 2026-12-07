// Asset fingerprinting is opt-in and rewrites rendered HTML, leaving the
// source asset names alone.

///|
async test "assets: fingerprinted CSS names change with content" {
  let root = "_build/asset-hash"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Assets\nsrcDir: content\nassetHash: true\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><head><link rel=\"stylesheet\" href=\"{{ page.root | safe }}/app.css\"></head><body>{{ body }}</body></html>\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.ensure_dir("\{root}/static")
  @tests.write_file("\{root}/static/app.css", "body{color:red}\n")
  let first = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(first.contains("app."), content="true")
  inspect(first.contains("app.css\""), content="false")
  @tests.write_file("\{root}/static/app.css", "body{color:blue}\n")
  let second = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(first != second, content="true")
  inspect(second.contains("app."), content="true")
}
