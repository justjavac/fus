// Slot overrides: replacing one piece of the built-in shell.

///|
async test "theme: a site replaces one slot and keeps the rest of the shell" {
  // `base` is split into slots. Replacing `footer` must leave the compiled
  // header, menu and document shell alone — that is the whole point of the
  // split: changing one piece no longer means copying the shell.
  let root = "_build/theme-slot-footer"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/_includes")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Slots\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nbody\n")
  @tests.write_file(
    "\{root}/_includes/footer.jinja",
    "  <footer class=\"site-footer\"><p>custom footer</p></footer>",
  )
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("custom footer"), content="true")
  inspect(html.contains("Built with"), content="false")
  inspect(
    html.contains("<a class=\"site-title\" href=\"/\">Slots</a>"),
    content="true",
  )
  inspect(html.contains("<a href=\"/\">Home</a>"), content="true")
}

///|
async test "theme: a slot renders with the engine of its own file" {
  // A slot is a regular template: the extension picks the engine, so a
  // `menu.liquid` is rendered by Liquid even when Jinja is the default.
  let root = "_build/theme-slot-engine"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/_includes")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Engine\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nbody\n")
  @tests.write_file(
    "\{root}/_includes/menu.liquid",
    "{% assign label = \"Liquid\" %}<a href=\"/x/\">{{ label }}</a>",
  )
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains(">Liquid</a>"), content="true")
  inspect(html.contains("template error"), content="false")
  // The default menu is gone: the slot replaced it, it did not add to it.
  inspect(html.contains("<a href=\"/\">Home</a>"), content="false")
}

///|
async test "theme: the head slot injects without taking metadata away" {
  // `head` is the one slot with no compiled default. Putting analytics or a font
  // there must not drop the description and canonical link `base` emits.
  let root = "_build/theme-slot-head"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/_includes")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Head\n  description: Described\n  url: https://example.com\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nbody\n")
  @tests.write_file(
    "\{root}/_includes/head.jinja",
    "  <script>window.analytics = 1</script>",
  )
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(
    html.contains("<script>window.analytics = 1</script>"),
    content="true",
  )
  inspect(
    html.contains("<meta name=\"description\" content=\"Described\">"),
    content="true",
  )
  inspect(
    html.contains("<link rel=\"canonical\" href=\"https://example.com/\">"),
    content="true",
  )
  // The injection sits inside <head>.
  inspect(
    html.find("<script>").unwrap() < html.find("</head>").unwrap(),
    content="true",
  )
}

///|
async test "theme: listing pages get previous and next links" {
  // The shell renders the pagination slot only on a page that carries a
  // `pagination` object, and `paginationLinks: false` turns it off for a
  // listing that draws its own.
  let root = "_build/theme-slot-pagination"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/content/blog")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Pager\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/content/blog/index.md",
    "---\ntitle: Blog\npaginate: 1\ncollectionSrc: blog\n---\nlisting\n",
  )
  @tests.write_file(
    "\{root}/content/blog/a.md",
    "---\ntitle: A\ndate: 2026-12-01\nlayout: post\n---\na\n",
  )
  @tests.write_file(
    "\{root}/content/blog/b.md",
    "---\ntitle: B\ndate: 2026-12-02\nlayout: post\n---\nb\n",
  )
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let page2 = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/blog/page/2/index.html")
  })
  inspect(page2.contains("class=\"pagination-prev\""), content="true")
  inspect(page2.contains("href=\"/blog/\""), content="true")
  let root2 = "_build/theme-slot-pagination-off"
  @tests.reset_dir(root2)
  @tests.ensure_dir("\{root2}/content/blog")
  @tests.ensure_dir("\{root2}/content/blog")
  @tests.write_file(
    "\{root2}/fus.config.yaml",
    "site:\n  title: Pager\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root2}/content/blog/index.md",
    "---\ntitle: Blog\npaginate: 1\ncollectionSrc: blog\npaginationLinks: false\n---\nlisting\n",
  )
  @tests.write_file(
    "\{root2}/content/blog/a.md",
    "---\ntitle: A\ndate: 2026-12-01\nlayout: post\n---\na\n",
  )
  @tests.write_file(
    "\{root2}/content/blog/b.md",
    "---\ntitle: B\ndate: 2026-12-02\nlayout: post\n---\nb\n",
  )
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root2, None, None, true, false, true))
    |> ignore
  })
  let home = @tests.within(60, async fn() {
    @fs.read_text("\{root2}/_site/blog/index.html")
  })
  inspect(home.contains("pagination-next"), content="false")
}
