// Generator overrides: a template named after a plugin owns its output.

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
