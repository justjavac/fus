// Regression tests for pagination defaults and archive pages.

///|
async test "pagination: config paginate is the default for archive pages" {
  let root = "_build/pagination-config"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/content/blog")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Pagination\nsrcDir: content\nlayout: base\npaginate: 1\n",
  )
  @tests.write_file("\{root}/_layouts/base.jinja", "{{ body }}")
  @tests.write_file(
    "\{root}/content/blog/index.md",
    "---\ntitle: Archive\ncollectionSrc: blog\n---\n{% for p in pagination.pages %}[{{ p.title }}]{% endfor %}\n",
  )
  @tests.write_file(
    "\{root}/content/blog/one.md",
    "---\ntitle: One\n---\none\n",
  )
  @tests.write_file(
    "\{root}/content/blog/two.md",
    "---\ntitle: Two\n---\ntwo\n",
  )
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.generated, content="1")
  let first = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/blog/index.html")
  })
  let second = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/blog/page/2/index.html")
  })
  inspect(first.contains("[One]"), content="true")
  inspect(second.contains("[Two]"), content="true")
}
