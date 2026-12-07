// Documentation versioning is driven by the docs/<version> directory layout and
// exposes a version switcher without changing the URL rules for pages.

///|
async test "versions: docs pages expose the configured version switcher" {
  let root = "_build/docs-versions"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Docs\nsrcDir: content\ndocsVersions: [v1, v2]\ndocsLatest: v2\n",
  )
  @tests.ensure_dir("\{root}/content/docs/v1")
  @tests.ensure_dir("\{root}/content/docs/v2")
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><body>{{ page.version }}|{{ page.latest }}|{% for v in page.versions %}{{ v.code }}={{ v.url | safe }}:{{ v.active }};{% endfor %}{{ body }}</body></html>\n",
  )
  @tests.write_file(
    "\{root}/content/docs/v1/guide.md",
    "---\ntitle: Guide v1\n---\nv1\n",
  )
  @tests.write_file(
    "\{root}/content/docs/v2/guide.md",
    "---\ntitle: Guide v2\n---\nv2\n",
  )
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let page = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/docs/v2/guide/index.html")
  })
  inspect(page.contains("v2|True|"), content="true")
  inspect(page.contains("v1=/docs/v1/guide/:False"), content="true")
  inspect(page.contains("v2=/docs/v2/guide/:True"), content="true")
  let old = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/docs/v1/guide/index.html")
  })
  inspect(old.contains("v1|False|"), content="true")
}
