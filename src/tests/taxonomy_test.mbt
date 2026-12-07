// Taxonomy pages are derived from front matter and are opt-in through the
// `taxonomies` config key.

///|
async test "taxonomy: tags produce index and term pages and page links" {
  let root = "_build/taxonomy-tags"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Tags\nsrcDir: content\ntaxonomies:\n  - tags\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.write_file(
    "\{root}/content/a.md",
    "---\ntitle: A\ntags:\n  - Fus\n  - MoonBit\n---\n{% for t in page.taxonomies.tags %}[{{ t.label }}]({{ t.url }}){% endfor %}\n",
  )
  @tests.write_file(
    "\{root}/content/b.md",
    "---\ntitle: B\ntags:\n  - Fus\n---\nb\n",
  )
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  // Three source pages plus /tags/ and two term pages.
  inspect(result.pages, content="6")
  let index = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/tags/index.html")
  })
  inspect(index.contains("Fus"), content="true")
  inspect(index.contains("(2)"), content="true")
  inspect(index.contains("/tags/moonbit/"), content="true")
  let term = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/tags/fus/index.html")
  })
  inspect(term.contains("/a/"), content="true")
  inspect(term.contains("/b/"), content="true")
  let page = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/a/index.html")
  })
  inspect(page.contains("/tags/fus/"), content="true")
  inspect(page.contains("/tags/moonbit/"), content="true")
}
