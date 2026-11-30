// Regression tests for incremental cache invalidation.

///|
async test "cache: editing a page updates lists rendered on other pages" {
  let root = "_build/cache-cross-page"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Cache\nsrcDir: content\nlayout: base\n",
  )
  @tests.write_file("\{root}/_layouts/base.jinja", "{{ body }}")
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\n---\n{% for p in collections.all %}[{{ p.title }}]{% endfor %}\n",
  )
  @tests.write_file("\{root}/content/post.md", "---\ntitle: First\n---\npost\n")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let before = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(before.contains("[First]"), content="true")
  @tests.write_file(
    "\{root}/content/post.md",
    "---\ntitle: Second\n---\npost\n",
  )
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let after = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(after.contains("[Second]"), content="true")
  inspect(after.contains("[First]"), content="false")
}

///|
async test "cache: deleting a page removes its generated file" {
  let root = "_build/cache-deleted-page"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Cache\nsrcDir: content\nlayout: base\n",
  )
  @tests.write_file("\{root}/_layouts/base.jinja", "{{ body }}")
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.write_file("\{root}/content/post.md", "---\ntitle: Post\n---\npost\n")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  inspect(@fs.exists("\{root}/_site/post/index.html"), content="true")
  @fs.remove("\{root}/content/post.md", allow_missing=true) |> ignore
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  inspect(@fs.exists("\{root}/_site/post/index.html"), content="false")
}
