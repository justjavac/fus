// Built-in output generators: the default set, the `generate` switches, and the
// template overrides that replace one whole output.

///|
test "generator: every shipped name answers to the build" {
  // The name list lives in `config` because it parses the switches, while the
  // outputs and the code live in `build`. A name without either is exactly the
  // bug that reported `search` as unknown while the build happily ran it.
  for name in @lib.generator_names() {
    if name == "minify" {
      continue
    }
    inspect(@lib.generator_outputs(name).length() > 0, content="true")
  }
}

///|
async test "generator: search is a built-in generator, not an extra" {
  let root = "_build/generator-search"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Search\n  url: https://example.com\nsrcDir: content\ngenerate:\n  search: true\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.write_file(
    "\{root}/content/post.md",
    "---\ntitle: Post\ndescription: A post\ntags: [Fus]\n---\npost body\n",
  )
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let index = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/search.json")
  })
  inspect(index.contains("\"documents\""), content="true")
  inspect(index.contains("\"url\": \"/post/\""), content="true")
  inspect(index.contains("\"body\": \"post body\""), content="true")
  inspect(index.contains("\"tags\""), content="true")
  inspect(index.contains("<html"), content="false")
  // One switch turns one generator on: the rest of the default set still runs.
  inspect(@fs.exists("\{root}/_site/sitemap.xml"), content="true")
  inspect(@fs.exists("\{root}/_site/llms.txt"), content="true")
  // And `check` accepts it: `search` is a generator, not a misspelling.
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.warnings, content="0")
}

///|
async test "generator: false switches one generator off and leaves the rest" {
  let root = "_build/generator-search-off"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Search\n  url: https://example.com\nsrcDir: content\ngenerate:\n  search: false\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  inspect(@fs.exists("\{root}/_site/search.json"), content="false")
  inspect(@fs.exists("\{root}/_site/sitemap.xml"), content="true")
}

///|
async test "generator: a site can replace the sitemap" {
  // The default sitemap is built in code; `_includes/sitemap.jinja` replaces the
  // whole file and receives the same page list, so the site controls the order
  // and the fields without a configuration knob.
  let root = "_build/generator-sitemap"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/_includes")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Maps\n  url: https://example.com\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.write_file(
    "\{root}/content/about.md",
    "---\ntitle: About\n---\nabout\n",
  )
  @tests.write_file(
    "\{root}/_includes/sitemap.jinja",
    "<?xml version=\"1.0\"?>\n<urlset>{% for page in pages %}<loc>{{ page.link | safe }}</loc>{% endfor %}</urlset>\n",
  )
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let xml = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/sitemap.xml")
  })
  inspect(xml.contains("<loc>https://example.com/about/</loc>"), content="true")
  // The built-in header is gone: the override is the whole file.
  inspect(xml.contains("urlset xmlns"), content="false")
}

///|
async test "generator: the feed override picks its engine from the extension" {
  // `rss` writes feed.xml; the template is looked up as `rss`, and a `.liquid`
  // file is rendered by Liquid although Jinja is the default.
  let root = "_build/generator-feed"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/_includes")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Feed\n  url: https://example.com\nsrcDir: content\ngenerate:\n  rss: true\n  robots: true\n  sitemap: false\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.write_file(
    "\{root}/content/post.md",
    "---\ntitle: Post\ndate: 2026-12-01\ndescription: A post\n---\npost\n",
  )
  @tests.write_file(
    "\{root}/_includes/rss.liquid",
    "{% for page in pages %}<item>{{ page.title }} | {{ page.link }}</item>{% endfor %}",
  )
  @tests.write_file(
    "\{root}/_includes/robots.liquid",
    "User-agent: *\nDisallow: /private/\nSitemap: {{ sitemap }}\n",
  )
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let feed = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/feed.xml")
  })
  inspect(
    feed.contains("<item>Post | https://example.com/post/</item>"),
    content="true",
  )
  // The listing (`index.md`) is not an article and stays out.
  inspect(feed.contains(">Home |"), content="false")
  let robots = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/robots.txt")
  })
  inspect(robots.contains("Disallow: /private/"), content="true")
  // `sitemap` is empty when the sitemap generator is off, so the value is empty
  // rather than pointing at a file this build never writes.
  inspect(robots.contains("Sitemap: \n"), content="true")
}

///|
async test "generator: a site url ending in a slash does not double it" {
  // `base` is documented as `site.url` without its trailing slash. It was
  // passed through as written, so `https://example.com/` produced
  // `https://example.com//about/` in the sitemap, the feed and the override's
  // `base` value.
  let root = "_build/generator-url-slash"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Slash\n  url: https://example.com/\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.write_file(
    "\{root}/content/about.md",
    "---\ntitle: About\n---\nabout\n",
  )
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let sitemap = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/sitemap.xml")
  })
  inspect(
    sitemap.contains("<loc>https://example.com/about/</loc>"),
    content="true",
  )
  inspect(sitemap.contains("example.com//"), content="false")
  let feed = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/feed.xml")
  })
  inspect(feed.contains("example.com//"), content="false")
  let robots = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/robots.txt")
  })
  inspect(
    robots.contains("Sitemap: https://example.com/sitemap.xml"),
    content="true",
  )
  let llms = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/llms.txt")
  })
  inspect(llms.contains("example.com//"), content="false")
}

///|
async test "generator: the default set runs without any configuration" {
  // A site that configures nothing still publishes what a static site is
  // expected to publish. `search` and `minify` are the exceptions: they add
  // output or rewrite page bytes, so they stay opt-in.
  let root = "_build/generator-defaults"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Defaults\n  url: https://example.com\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.write_file(
    "\{root}/content/post.md",
    "---\ntitle: Post\ndate: 2026-12-01\n---\npost\n",
  )
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
  })
  for
    name in [
      "sitemap.xml", "feed.xml", "feed.json", "robots.txt", "llms.txt", "llms-full.txt",
    ] {
    inspect(@fs.exists("\{root}/_site/\{name}"), content="true")
  }
  inspect(@fs.exists("\{root}/_site/search.json"), content="false")
  inspect(result.warnings.length(), content="0")
  // The page keeps its whitespace: no default transform touched it.
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/post/index.html")
  })
  inspect(html.contains("<p>post</p>\n"), content="true")
}

///|
async test "generator: false turns every generator off" {
  let root = "_build/generator-none"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: None\n  url: https://example.com\nsrcDir: content\ngenerate: false\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
  })
  |> ignore
  for
    name in [
      "sitemap.xml", "feed.xml", "feed.json", "robots.txt", "llms.txt", "llms-full.txt",
      "search.json",
    ] {
    inspect(@fs.exists("\{root}/_site/\{name}"), content="false")
  }
}

///|
async test "generator: a file the site publishes itself is never overwritten" {
  // Generators run after assets, so a `static/robots.txt` used to lose to the
  // `robots` generator. The site's own file wins now, and the build says the
  // generator was skipped instead of silently replacing it.
  let root = "_build/generator-conflict"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/static")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Mine\n  url: https://example.com\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.write_file("\{root}/static/robots.txt", "User-agent: *\nDisallow: /\n")
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
  })
  let robots = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/robots.txt")
  })
  inspect(robots.contains("Disallow: /"), content="true")
  inspect(robots.contains("Allow: /"), content="false")
  let warned = result.warnings.any(fn(w) { w.contains("robots.txt") })
  inspect(warned, content="true")
}

///|
async test "generator: generators that need site.url are skipped, and said so" {
  // Switching a generator on and getting nothing back is indistinguishable from
  // a broken one, so an explicit switch gets a warning. The default set stays
  // quiet: a site with no public URL is not broken.
  let root = "_build/generator-no-url"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Local\nsrcDir: content\ngenerate:\n  sitemap: true\n  rss: true\n",
  )
  @tests.write_file("\{root}/content/post.md", "---\ntitle: Post\n---\npost\n")
  let explicit = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
  })
  inspect(@fs.exists("\{root}/_site/sitemap.xml"), content="false")
  inspect(@fs.exists("\{root}/_site/feed.xml"), content="false")
  let warned = explicit.warnings.any(fn(w) { w.contains("site.url") })
  inspect(warned, content="true")
  let root2 = "_build/generator-no-url-default"
  @tests.reset_dir(root2)
  @tests.write_file(
    "\{root2}/fus.config.yaml",
    "site:\n  title: Local\nsrcDir: content\n",
  )
  @tests.write_file("\{root2}/content/post.md", "---\ntitle: Post\n---\npost\n")
  let implicit = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root2, None, None, true, false, true))
  })
  inspect(@fs.exists("\{root2}/_site/sitemap.xml"), content="false")
  // `robots.txt` and the llms files need no absolute URL, so they still ship.
  inspect(@fs.exists("\{root2}/_site/robots.txt"), content="true")
  inspect(@fs.exists("\{root2}/_site/llms.txt"), content="true")
  // Without a sitemap to point at, robots.txt must not advertise one.
  let robots = @tests.within(60, async fn() {
    @fs.read_text("\{root2}/_site/robots.txt")
  })
  inspect(robots.contains("Sitemap:"), content="false")
  inspect(implicit.warnings.length(), content="0")
}

///|
async test "generator: feed is still accepted as the other name of rss" {
  let root = "_build/generator-feed-alias"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Alias\n  url: https://example.com\nsrcDir: content\ngenerate:\n  feed: true\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.write_file(
    "\{root}/content/post.md",
    "---\ntitle: Post\ndate: 2026-12-01\n---\npost\n",
  )
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
  })
  inspect(@fs.exists("\{root}/_site/feed.xml"), content="true")
  inspect(result.warnings.length(), content="0")
}

///|
async test "generator: a list under generate is refused with the shape that works" {
  // The 0.1.x habit. Quietly building the default set would leave the site with
  // a sitemap it thought it had turned off, so the value is refused.
  let root = "_build/generator-list-shape"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Wrong\n  url: https://example.com\nsrcDir: content\ngenerate: [sitemap]\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.warnings, content="1")
  inspect(
    report.issues[0].message.contains("block of switches"),
    content="true",
  )
  inspect(@fs.exists("\{root}/_site/sitemap.xml"), content="false")
}

///|
async test "generator: the deprecated plugins list still selects an exact set" {
  // 0.1.x sites wrote `plugins:`. It keeps building — the list means exactly
  // the names in it — but both `check` and the build point at `generate`.
  let root = "_build/generator-legacy"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Legacy\n  url: https://example.com\nsrcDir: content\nplugins: [sitemap]\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
  })
  inspect(@fs.exists("\{root}/_site/sitemap.xml"), content="true")
  inspect(@fs.exists("\{root}/_site/feed.xml"), content="false")
  inspect(@fs.exists("\{root}/_site/llms.txt"), content="false")
  let deprecated = result.warnings.any(fn(w) { w.contains("deprecated") })
  inspect(deprecated, content="true")
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="0")
  inspect(
    report.issues.any(fn(issue) { issue.message.contains("deprecated") }),
    content="true",
  )
}
