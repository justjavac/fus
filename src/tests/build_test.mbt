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
async test "build: collection summaries do not carry the site context" {
  // A collection item used to be the page's whole merged context, so every
  // rendered page converted the site config, data and translations once per
  // other page. Only front matter and derived page fields belong here.
  let root = "_build/build-collection-summary"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: HeavySite\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Index\n---\n{% for p in collections.all %}[{{ p.title }}/{{ p.site.title }}]{% endfor %}\n",
  )
  @tests.write_file(
    "\{root}/content/post.md",
    "---\ntitle: Post\nauthor: Ada\n---\npost\n",
  )
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let html = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("[Post/]"), content="true")
  inspect(html.contains("[Post/HeavySite]"), content="false")
}

///|
async test "build: an output name does not hide a content folder" {
  // `dest: public` lives at `<root>/public`; a content folder also called
  // `public` must still be scanned. Ignoring by base name dropped it.
  let root = "_build/build-dest-name"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/content/public")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Dest\nsrcDir: content\ndest: public\n",
  )
  @tests.write_file(
    "\{root}/content/public/post.md",
    "---\ntitle: Post\n---\npost\n",
  )
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.pages, content="1")
  inspect(@fs.exists("\{root}/public/public/post/index.html"), content="true")
}

///|
async test "build: an output folder inside the source is still skipped" {
  let root = "_build/build-dest-inside"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Dest\nsrcDir: .\ndest: out\n",
  )
  @tests.write_file("\{root}/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  // A second build must not treat the first build's `out/index.html` as a page.
  let second = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(second.pages, content="1")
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

///|
async test "build: a site rooted at the site root keeps the config out" {
  // `srcDir` now defaults to `content`, so this test asks for the site root
  // explicitly. The config file and the `static` folder live there too: neither
  // may be copied as content, and `static/app.css` must not be written twice.
  let root = "_build/build-root-src-clean"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/static")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Root\nsrcDir: .\n",
  )
  @tests.write_file("\{root}/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.write_file("\{root}/static/app.css", "body{}\n")
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.pages, content="1")
  inspect(@fs.exists("\{root}/_site/fus.config.yaml"), content="false")
  inspect(@fs.exists("\{root}/_site/static/app.css"), content="false")
  inspect(@fs.exists("\{root}/_site/app.css"), content="true")
}

///|
async test "build: srcDir defaults to content" {
  // A config and a `content` folder are the whole site. With the scan rooted at
  // `.`, `content/index.md` used to publish to `/content/`, which read as a bug
  // to anyone who assumed the conventional layout.
  let root = "_build/build-default-srcdir"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/content")
  @tests.write_file("\{root}/fus.config.yaml", "site:\n  title: Default\n")
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.pages, content="1")
  inspect(@fs.exists("\{root}/_site/index.html"), content="true")
  inspect(@fs.exists("\{root}/_site/content/index.html"), content="false")
}

///|
async test "build: a static folder named like a content folder is copied once" {
  // `static: media` with `srcDir: .` used to copy `media/a.txt` to both
  // `/media/a.txt` (content) and `/a.txt` (asset).
  let root = "_build/build-root-src-media"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/media")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Root\nsrcDir: .\nstatic: media\ntheme: none\n",
  )
  @tests.write_file("\{root}/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.write_file("\{root}/media/a.txt", "asset\n")
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.assets, content="1")
  inspect(@fs.exists("\{root}/_site/a.txt"), content="true")
  inspect(@fs.exists("\{root}/_site/media/a.txt"), content="false")
}

///|
async test "build: a layout renders with the engine of its own file" {
  // `layout: base` names a layout, not a file. A `base.liquid` used to be handed
  // to the default engine, came out as `<!-- template error -->`, and nothing
  // said why. The extension stored at registration now decides.
  let root = "_build/build-layout-engine"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/_layouts")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Engine\nsrcDir: content\nlayout: base\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Hi\n---\nbody\n")
  @tests.write_file(
    "\{root}/_layouts/base.liquid",
    "<html><body>{% assign who = \"liquid\" %}<p>{{ who }}</p>{{ body }}</body></html>",
  )
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("<p>liquid</p>"), content="true")
  inspect(html.contains("template error"), content="false")
}

///|
async test "build: a page body renders with the engine of its own file" {
  // The layout fix stopped at layouts: a `.liquid` page body was still handed
  // to the default engine, so `{% assign %}` came out as a template error while
  // the docs promised Liquid. The extension now decides for bodies too, and an
  // explicit `templateEngine` only fills in for extensions no engine owns.
  let root = "_build/build-body-engine"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Engines\nsrcDir: content\ntemplateEngine: liquid\n",
  )
  @tests.write_file(
    "\{root}/content/default.md",
    "---\ntitle: Default\n---\n{% assign who = \"liquid\" %}[{{ who }}]\n",
  )
  @tests.write_file(
    "\{root}/content/strict.jinja",
    "---\ntitle: Strict\n---\n{% set who = \"jinja\" %}[{{ who }}]\n",
  )
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let default = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/default/index.html")
  })
  inspect(default.contains("[liquid]"), content="true")
  inspect(default.contains("template error"), content="false")
  let strict = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/strict/index.html")
  })
  inspect(strict.contains("[jinja]"), content="true")
  inspect(strict.contains("template error"), content="false")
}

///|
async test "build: pages sort by path, not by path length" {
  // `Array::sort()` on strings puts shorter strings first, so a site used to
  // build `b.md` before `aa.md`, and every generator repeated that order. It
  // reaches the sitemap, the feeds and the cache key; build order has to be the
  // obvious one.
  let root = "_build/build-page-order"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Order\n  url: https://ex.test\nsrcDir: content\nplugins: [sitemap]\n",
  )
  @tests.write_file("\{root}/content/aa.md", "---\ntitle: AA\n---\naa\n")
  @tests.write_file("\{root}/content/b.md", "---\ntitle: B\n---\nb\n")
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
    |> ignore
  })
  let sitemap = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/sitemap.xml")
  })
  let aa = sitemap.find("https://ex.test/aa/").unwrap()
  let b = sitemap.find("https://ex.test/b/").unwrap()
  let home = sitemap.find("https://ex.test/</loc>").unwrap()
  inspect(aa < b, content="true")
  inspect(b < home, content="true")
}

///|
async test "build: a config without a content directory is a hard error" {
  // `check` reports it, but the CLI has to refuse the build too: writing zero
  // pages and exiting 0 reads as success to CI.
  let root = "_build/build-no-content"
  @fs.remove(root, recursive=true, allow_missing=true) |> ignore
  @lib.ensure_dir(root) |> ignore
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Guard\n  url: https://example.com\n",
  )
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="1")
  inspect(
    report.issues[0].message.contains("content directory"),
    content="true",
  )

  @tests.within(60, async fn() {
    @lib.dispatch(["fus", "build", "--root", root, "-q"]) |> ignore
  })
  // A refused build leaves no output at all, not even plugin files.
  inspect(@fs.exists("\{root}/_site/index.html"), content="false")
  inspect(@fs.exists("\{root}/_site/robots.txt"), content="false")

  // With the directory present the same command builds normally.
  @tests.ensure_dir("\{root}/content") |> ignore
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.within(60, async fn() {
    @lib.dispatch(["fus", "build", "--root", root, "-q"]) |> ignore
  })
  inspect(@fs.exists("\{root}/_site/index.html"), content="true")
}

///|
async test "build: a template syntax error is reported, not shipped silently" {
  let root = "_build/build-template-error"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Cache\nsrcDir: content\ntemplateEngine: liquid\n",
  )
  // An unclosed `if` fails to compile; the engine renders a visible error
  // comment, and the build must name the page in its warnings.
  @tests.write_file(
    "\{root}/content/bad.md",
    "---\ntitle: Bad\n---\n{% if true %}never closed\n",
  )
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.warnings.length() > 0, content="true")
  let output = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/bad/index.html")
  })
  inspect(output.contains("liquid error"), content="true")
}
