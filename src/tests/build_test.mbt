// Integration tests for the build pipeline. Sites are built under `_build/` so
// the repository tree is never touched.

///|
async test "build: page body sees front matter flat and under page" {
  let root = "_build/build-page-context"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Context\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/content/a.md",
    "---\ntitle: Hello\n---\nflat=[{{ title }}] nested=[{{ page.title }}]\n",
  )
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.pages, content="1")
  let html = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/a/index.html")
  })
  inspect(html.contains("flat=[Hello]"), content="true")
  inspect(html.contains("nested=[Hello]"), content="true")
}

///|
async test "build: a globals block keeps the config acyclic" {
  let root = "_build/build-globals"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Globals\nsrcDir: content\nglobals:\n  author: Ada\n",
  )
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\n---\nauthor=[{{ author }}] config=[{{ config.globals.author }}]\n",
  )
  // `globals.config` points back at the config, which contains `globals`. When
  // the two shared one map, `stringify` recursed until the build segfaulted.
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
    |> ignore
  })
  let html = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("author=[Ada]"), content="true")
  inspect(html.contains("config=[Ada]"), content="true")
}

///|
async test "build: skipCollection keeps a page out of every collection" {
  let root = "_build/build-skip-collection"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Collections\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Index\n---\n{% for p in collections.tags.secret %}[{{ p.title }}]{% endfor %}\n",
  )
  @tests.write_file(
    "\{root}/content/a.md",
    "---\ntitle: A\ntags: [secret]\n---\na\n",
  )
  @tests.write_file(
    "\{root}/content/b.md",
    "---\ntitle: B\ntags: [secret]\nskipCollection: true\n---\nb\n",
  )
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
    |> ignore
  })
  let html = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("[A]"), content="true")
  inspect(html.contains("[B]"), content="false")
}
