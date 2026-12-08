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
async test "cache: a forced build does not invalidate the next ordinary build" {
  let root = "_build/cache-force-flag"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Cache\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  let forced = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
  })
  inspect(forced.skipped, content="0")
  let second = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  // `force` is a build flag, not site content. Leaving it in the cache key made
  // every ordinary build after a forced one re-render the whole site.
  inspect(second.skipped > 0, content="true")
  inspect(second.writes, content="0")
}

///|
async test "cache: deleting a static asset removes the stale copy" {
  let root = "_build/cache-deleted-asset"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Cache\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.ensure_dir("\{root}/static")
  @tests.write_file("\{root}/static/logo.txt", "logo\n")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  inspect(@fs.exists("\{root}/_site/logo.txt"), content="true")
  @fs.remove("\{root}/static/logo.txt", allow_missing=true) |> ignore
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  // Assets are tracked like pages; leaving the old copy behind would keep
  // serving a file the site no longer has.
  inspect(@fs.exists("\{root}/_site/logo.txt"), content="false")
}

///|
async test "cache: turning a generator off removes its output" {
  let root = "_build/cache-disabled-generator"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Cache\n  url: https://example.com\nsrcDir: content\ngenerate:\n  rss: true\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.write_file("\{root}/content/post.md", "---\ntitle: Post\n---\npost\n")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  inspect(@fs.exists("\{root}/_site/feed.xml"), content="true")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Cache\n  url: https://example.com\nsrcDir: content\ngenerate:\n  rss: false\n",
  )
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  inspect(@fs.exists("\{root}/_site/feed.xml"), content="false")
  inspect(@fs.exists("\{root}/_site/sitemap.xml"), content="true")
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

///|
async test "cache: a prose edit only re-renders the edited page" {
  let root = "_build/cache-prose-granularity"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Cache\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/content/one.md",
    "---\ntitle: One\n---\nfirst body\n",
  )
  @tests.write_file(
    "\{root}/content/two.md",
    "---\ntitle: Two\n---\nsecond body\n",
  )
  @tests.write_file(
    "\{root}/content/three.md",
    "---\ntitle: Three\n---\nthird body\n",
  )
  let first = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(first.skipped, content="0")
  // Edit only the body of `one.md`: its title/date/URL are unchanged, so the
  // aggregate signature stays the same and the other two pages are reused.
  @tests.write_file(
    "\{root}/content/one.md",
    "---\ntitle: One\n---\nfirst body, edited\n",
  )
  let second = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  // The two untouched pages (plus the unchanged stylesheet) are reused; only
  // `one.md` is rendered and written again.
  inspect(second.skipped >= 2, content="true")
  inspect(second.writes, content="1")
  let body = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/one/index.html")
  })
  inspect(body.contains("first body, edited"), content="true")
}

///|
async test "cache: a user front matter field named force is not ignored" {
  let root = "_build/cache-user-force"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Cache\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\nforce: alpha\n---\nvalue: {{ page.force }}\n",
  )
  let first = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(first.skipped, content="0")
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\nforce: beta\n---\nvalue: {{ page.force }}\n",
  )
  let second = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(second.writes >= 1, content="true")
}

///|
async test "cache: touching an asset without changing it keeps it cached" {
  let root = "_build/cache-asset-touch"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Cache\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.ensure_dir("\{root}/static")
  @tests.write_file("\{root}/static/logo.txt", "logo\n")
  let first = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(first.writes >= 1, content="true")
  @tests.write_file("\{root}/static/logo.txt", "logo\n")
  let second = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(second.writes, content="0")
  inspect(second.skipped >= 1, content="true")
}
