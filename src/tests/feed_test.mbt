// The `rss` and `robots` generators: which pages reach a feed, and what robots
// points at.

///|
async test "generator: rss keeps articles and drops the home page and archives" {
  let root = "_build/feed-rss"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/content/blog")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Example\n  url: https://example.com\nsrcDir: content\nlayout: base\ngenerate:\n  rss: true\n",
  )
  @tests.write_file("\{root}/_layouts/base.jinja", "{{ body }}")
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.write_file(
    "\{root}/content/blog/index.md",
    "---\ntitle: Archive\ncollectionSrc: blog\npaginate: 2\n---\narchive\n",
  )
  @tests.write_file(
    "\{root}/content/blog/one.md",
    "---\ntitle: One\ndate: 2026-12-01\n---\none\n",
  )
  @tests.write_file(
    "\{root}/content/blog/two.md",
    "---\ntitle: Two\ndate: 2026-11-01\n---\ntwo\n",
  )
  // Alphabetically first, chronologically last: the feed follows the date, not
  // the build order it receives.
  @tests.write_file(
    "\{root}/content/blog/alpha.md",
    "---\ntitle: Alpha\ndate: 2026-10-01\n---\nalpha\n",
  )
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let feed = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/feed.xml")
  })
  inspect(feed.contains("<title>One</title>"), content="true")
  inspect(feed.contains("<title>Two</title>"), content="true")
  let one = feed.find("<title>One</title>").unwrap()
  let two = feed.find("<title>Two</title>").unwrap()
  let alpha = feed.find("<title>Alpha</title>").unwrap()
  inspect(one < two, content="true")
  inspect(two < alpha, content="true")
  // The home page and the paginated archive are files named `index`; a feed
  // carries articles, not listings.
  inspect(feed.contains("<title>Home</title>"), content="false")
  inspect(feed.contains("<title>Archive</title>"), content="false")
}

///|
async test "generator: jsonfeed lists articles with absolute urls" {
  let root = "_build/feed-json"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/content/blog")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Example\n  url: https://example.com\nsrcDir: content\nlayout: base\ngenerate:\n  jsonfeed: true\n",
  )
  @tests.write_file("\{root}/_layouts/base.jinja", "{{ body }}")
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.write_file(
    "\{root}/content/blog/index.md",
    "---\ntitle: Archive\ncollectionSrc: blog\npaginate: 2\n---\narchive\n",
  )
  @tests.write_file(
    "\{root}/content/blog/one.md",
    "---\ntitle: One\ndate: 2026-12-01\n---\none\n",
  )
  @tests.write_file(
    "\{root}/content/blog/two.md",
    "---\ntitle: Two\ndate: 2026-11-01\n---\ntwo\n",
  )
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let feed = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/feed.json")
  })
  inspect(feed.contains("\"title\": \"One\""), content="true")
  inspect(feed.contains("\"title\": \"Two\""), content="true")
  // Same rule as the RSS feed: a listing is not an item, and JSON Feed wants
  // absolute URLs.
  inspect(feed.contains("\"title\": \"Home\""), content="false")
  inspect(feed.contains("\"title\": \"Archive\""), content="false")
  inspect(feed.contains("https://example.com/blog/one/"), content="true")
}

///|
async test "generator: robots.txt points at the sitemap" {
  let root = "_build/feed-robots"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Example\n  url: https://example.com\nsrcDir: content\ngenerate:\n  sitemap: true\n  robots: true\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let robots = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/robots.txt")
  })
  inspect(
    robots,
    content="User-agent: *\nAllow: /\nSitemap: https://example.com/sitemap.xml\n",
  )
}

///|
async test "generator: robots.txt omits a sitemap it does not write" {
  let root = "_build/feed-robots-only"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Example\n  url: https://example.com\nsrcDir: content\ngenerate:\n  robots: true\n  sitemap: false\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let robots = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/robots.txt")
  })
  inspect(robots, content="User-agent: *\nAllow: /\n")
}
