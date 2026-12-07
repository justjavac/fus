// Generator overrides: a template named after a plugin owns its output.

///|
async test "plugin: search writes a language-tagged document index" {
  let root = "_build/plugin-search"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Search\nsrcDir: content\nplugins: [search]\n",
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
}

///|
async test "plugin: a site can replace the sitemap" {
  // The default sitemap is built in code; `_includes/sitemap.jinja` replaces the
  // whole file and receives the same page list, so the site controls the order
  // and the fields without a configuration knob.
  let root = "_build/plugin-sitemap"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/_includes")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Maps\n  url: https://example.com\nsrcDir: content\nplugins: [sitemap]\n",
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
async test "plugin: the feed override picks its engine from the extension" {
  // `plugins: [feed]` writes feed.xml; the template is looked up as `rss`, and a
  // `.liquid` file is rendered by Liquid although Jinja is the default.
  let root = "_build/plugin-feed"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/_includes")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Feed\n  url: https://example.com\nsrcDir: content\nplugins: [feed, robots]\n",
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
  // `sitemap` is empty when the sitemap plugin is off, so the value is empty
  // rather than pointing at a file this build never writes.
  inspect(robots.contains("Sitemap: \n"), content="true")
}

///|
async test "plugin: a site url ending in a slash does not double it" {
  // `base` is documented as `site.url` without its trailing slash. It was
  // passed through as written, so `https://example.com/` produced
  // `https://example.com//about/` in the sitemap, the feed and the override's
  // `base` value.
  let root = "_build/plugin-url-slash"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Slash\n  url: https://example.com/\nsrcDir: content\nplugins: [sitemap, rss, robots, llms]\n",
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
async test "plugins: every generator runs without a plugins key" {
  // A site that configures nothing still publishes what a static site is
  // expected to publish. `minify` is the exception: it rewrites page bytes, so
  // it stays opt-in.
  let root = "_build/plugin-defaults"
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
  inspect(result.warnings.length(), content="0")
  // The page keeps its whitespace: no default transform touched it.
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/post/index.html")
  })
  inspect(html.contains("<p>post</p>\n"), content="true")
}

///|
async test "plugins: an empty list turns every generator off" {
  let root = "_build/plugin-none"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: None\n  url: https://example.com\nsrcDir: content\nplugins: []\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
  })
  |> ignore
  for
    name in [
      "sitemap.xml", "feed.xml", "feed.json", "robots.txt", "llms.txt", "llms-full.txt",
    ] {
    inspect(@fs.exists("\{root}/_site/\{name}"), content="false")
  }
}

///|
async test "plugins: a file the site publishes itself is never overwritten" {
  // Plugins run after assets, so a `static/robots.txt` used to lose to the
  // `robots` plugin. The site's own file wins now, and the build says the
  // generator was skipped instead of silently replacing it.
  let root = "_build/plugin-conflict"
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
async test "plugins: generators that need site.url are skipped, and said so" {
  // Naming a generator and getting nothing back is indistinguishable from a
  // broken one, so an explicit `plugins` list gets a warning. The default set
  // stays quiet: a site with no public URL is not broken.
  let root = "_build/plugin-no-url"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Local\nsrcDir: content\nplugins: [sitemap, rss]\n",
  )
  @tests.write_file("\{root}/content/post.md", "---\ntitle: Post\n---\npost\n")
  let explicit = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
  })
  inspect(@fs.exists("\{root}/_site/sitemap.xml"), content="false")
  inspect(@fs.exists("\{root}/_site/feed.xml"), content="false")
  let warned = explicit.warnings.any(fn(w) { w.contains("site.url") })
  inspect(warned, content="true")
  let root2 = "_build/plugin-no-url-default"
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
