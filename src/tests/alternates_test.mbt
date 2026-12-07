// Alternate outputs expose a page's source next to its HTML and give templates
// a discovery list.

///|
async test "alternates: a page writes its Markdown source and a link" {
  let root = "_build/alternates-md"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Alternates\nsrcDir: content\nalternateOutputs: [md]\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><head>{% for a in page.alternates %}<link rel=\"alternate\" href=\"{{ page.root | safe }}{{ a.url | safe }}\">{% endfor %}</head><body>{{ body }}</body></html>\n",
  )
  @tests.write_file(
    "\{root}/content/post.md",
    "---\ntitle: Post\n---\n# Source body\n",
  )
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let html = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/post/index.html")
  })
  inspect(html.contains("/post.md"), content="true")
  let source = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/post.md")
  })
  inspect(source.contains("# Source body"), content="true")
}
