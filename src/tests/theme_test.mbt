// Regression tests for theme fallbacks and site overrides.

///|
async test "theme: layouts, includes, data and assets are overridden by the site" {
  let root = "_build/theme-basic"
  @tests.reset_dir(root)
  for
    dir in [
      "themes/basic/_layouts", "themes/basic/_includes", "themes/basic/_data", "themes/basic/static",
      "_data", "static",
    ] {
    @tests.ensure_dir("\{root}/\{dir}")
  }
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Theme\ntheme: basic\nsrcDir: content\nlayout: base\n",
  )
  @tests.write_file(
    "\{root}/themes/basic/_layouts/base.jinja",
    "THEME[{% include \"note\" %}]{{ body }}",
  )
  @tests.write_file("\{root}/themes/basic/_includes/note.jinja", "theme-note")
  @tests.write_file(
    "\{root}/themes/basic/_data/site.yaml",
    "author: Theme\nheadline: FromTheme\n",
  )
  @tests.write_file("\{root}/themes/basic/static/theme.txt", "theme-asset")
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "SITE[{% include \"note.jinja\" %}]{{ body }}",
  )
  @tests.write_file("\{root}/_includes/note.jinja", "site-note")
  @tests.write_file("\{root}/_data/site.yaml", "author: Site\n")
  @tests.write_file("\{root}/static/theme.txt", "site-asset")
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\n---\n{{ data.site.author }}/{{ data.site.headline }}\n",
  )
  let result = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.pages, content="1")
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("SITE[site-note]"), content="true")
  inspect(html.contains("Site/FromTheme"), content="true")
  let asset = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/theme.txt")
  })
  inspect(asset, content="site-asset")
  // A second, cached build must not restore the theme version of the asset.
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let asset_again = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/theme.txt")
  })
  inspect(asset_again, content="site-asset")
}

///|
async test "theme: a theme-only layout and path-style themes work" {
  let root = "_build/theme-path"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/shared/_layouts")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Theme\ntheme: ./shared\nsrcDir: content\nlayout: base\n",
  )
  @tests.write_file(
    "\{root}/shared/theme.yaml",
    "layout: base\npermalink: /pages/:path/\n",
  )
  @tests.write_file(
    "\{root}/shared/_layouts/base.jinja",
    "<main>{{ body }}</main>",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nbody\n")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let html = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/pages/index.html")
  })
  inspect(html.contains("<p>body</p>"), content="true")
}

///|
async test "check: a missing theme directory is an error" {
  let root = "_build/theme-missing"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Theme\ntheme: absent\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nbody\n")
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.is_ok(), content="false")
  let found = report.issues.any(fn(issue) {
    issue.message.contains("theme directory")
  })
  inspect(found, content="true")
}

///|
async test "theme: a config and a content folder get the built-in theme" {
  // The whole point of the built-in theme: no `_layouts`, no `theme:` key, and
  // the page still comes out as a document with a stylesheet behind it.
  let root = "_build/theme-builtin-minimal"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "title: Minimal\ndescription: Two files\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Hello\n---\n# Hello\n",
  )
  let result = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.pages, content="1")
  inspect(result.assets, content="1")
  inspect(result.warnings.length(), content="0")
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("<!doctype html>"), content="true")
  inspect(html.contains("<title>Hello · Minimal</title>"), content="true")
  inspect(html.contains("href=\"/style.css\""), content="true")
  inspect(@fs.exists("\{root}/_site/style.css"), content="true")
}

///|
async test "theme: a page inheriting the site title is not suffixed twice" {
  // A page without front matter inherits `site.title` through the context
  // merge. The shell must not turn that into "SiteTitle · SiteTitle".
  let root = "_build/theme-title-inherit"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: SiteTitle\n  url: https://example.com\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/about.md", "# No front matter\n\nBody.\n")
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/about/index.html")
  })
  inspect(html.contains("<title>SiteTitle</title>"), content="true")
  inspect(html.contains("SiteTitle · SiteTitle"), content="false")
  // The structured-data name uses the same value and stays unsuffixed too.
  inspect(html.contains("\"name\":\"SiteTitle\""), content="true")
}

///|
async test "theme: the site keeps its own layout over the built-in one" {
  let root = "_build/theme-builtin-override"
  @tests.reset_dir(root)
  @tests.write_file("\{root}/fus.config.yaml", "title: Own\nsrcDir: content\n")
  @tests.write_file("\{root}/_layouts/base.jinja", "OWN[{{ body }}]")
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Hi\n---\nhi\n")
  let result = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html, content="OWN[<p>hi</p>\n]")
  // Nothing links the built-in stylesheet, so it is not written either.
  inspect(result.assets, content="0")
  inspect(@fs.exists("\{root}/_site/style.css"), content="false")
}

///|
async test "theme: none reports pages that end up as fragments" {
  let root = "_build/theme-none-warning"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "title: Bare\nsrcDir: content\ntheme: none\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Hi\n---\nhi\n")
  let result = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.warnings.length(), content="1")
  inspect(result.warnings[0].contains("have no layout"), content="true")
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html, content="<p>hi</p>\n")
}

///|
async test "theme: a page that brings a doctype is not wrapped again" {
  let root = "_build/theme-builtin-document"
  @tests.reset_dir(root)
  @tests.write_file("\{root}/fus.config.yaml", "title: Doc\nsrcDir: content\n")
  @tests.write_file(
    "\{root}/content/index.jinja",
    "---\ntitle: Full\n---\n<!doctype html>\n<html><body>full</body></html>\n",
  )
  let result = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.warnings.length(), content="0")
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("<html><body>full</body></html>"), content="true")
  inspect(html.contains("<main class=\"site-main\">"), content="false")
}

///|
async test "theme: the compiled shell escapes, links and dates" {
  // The built-in layouts come from `.mtpl` files compiled into the binary. This
  // pins what they produce: an escaped title, a canonical link, the blog entry
  // in the nav and a formatted post date.
  let root = "_build/theme-compiled"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/content/blog")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Demo\n  url: https://example.com\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: A \"quoted\" <title>\n---\nhi\n",
  )
  @tests.write_file(
    "\{root}/content/blog/first.md",
    "---\ntitle: First\ndate: 2026-12-01\nlayout: post\n---\npost\n",
  )
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let home = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(
    home.contains("<title>A &quot;quoted&quot; &lt;title&gt; · Demo</title>"),
    content="true",
  )
  inspect(
    home.contains("<link rel=\"canonical\" href=\"https://example.com/\">"),
    content="true",
  )
  inspect(home.contains("<a href=\"/blog/\">Blog</a>"), content="true")
  let post = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/blog/first/index.html")
  })
  inspect(post.contains("<h1>First</h1>"), content="true")
  inspect(
    post.contains("<time datetime=\"2026-12-01\">Dec 1, 2026</time>"),
    content="true",
  )
}

///|
async test "theme: the cache signature tracks the compiled templates" {
  // The templates are compiled into the binary, so the build cannot hash their
  // text: `theme_signature()` stands in for it. A `.mtpl` edit without a bump
  // would leave cached pages with the previous markup.
  let names = [
    "base.mtpl", "footer.mtpl", "header.mtpl", "menu.mtpl", "pagination.mtpl", "post.mtpl",
  ]
  let mut joined = ""
  for name in names {
    let text = @fs.read_text("src/theme/templates/\{name}") catch { _ => "" }
    joined = joined + name + "\n" + text
  }
  inspect(@lib.theme_signature(), content="fus-theme/\{@lib.hash(joined)}")
}

///|
async test "theme: a cached rebuild keeps the built-in stylesheet" {
  // The stylesheet is written by the asset pass, but only the compiled `base`
  // links it. When every page is a cache hit nothing renders, so a build that
  // keyed the asset off "did a page use the theme" stopped claiming it — and the
  // stale-output pass deleted a file the site still references.
  let root = "_build/theme-builtin-cached-asset"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "title: Cached\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Hi\n---\nhi\n")
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
    |> ignore
  })
  inspect(@fs.exists("\{root}/_site/style.css"), content="true")
  let second = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(second.writes, content="0")
  inspect(@fs.exists("\{root}/_site/style.css"), content="true")
}

///|
async test "theme: assetBase prefixes links, pagination and the stylesheet" {
  // `page.root` is where the site is served. The compiled theme used to link
  // `/style.css` and `/` regardless, breaking a project-page deployment where
  // the site lives under `/sub`.
  let root = "_build/theme-asset-base"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/content/blog")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Sub\nsrcDir: content\nassetBase: /sub\n",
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
  let home = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/blog/index.html")
  })
  inspect(home.contains("href=\"/sub/style.css\""), content="true")
  inspect(home.contains("class=\"site-title\" href=\"/sub/\""), content="true")
  inspect(
    home.contains("pagination-next\" rel=\"next\" href=\"/sub/blog/page/2/\""),
    content="true",
  )
}

///|
async test "theme: a listing with one page renders no pagination" {
  // `paginate: 10` over two posts still gives the page a `pagination` object,
  // with no previous or next link. Rendering it left an empty `<nav>`.
  let root = "_build/theme-pagination-empty"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/content/blog")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Pager\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/content/blog/index.md",
    "---\ntitle: Blog\npaginate: 10\ncollectionSrc: blog\n---\nlisting\n",
  )
  @tests.write_file(
    "\{root}/content/blog/a.md",
    "---\ntitle: A\ndate: 2026-12-01\nlayout: post\n---\na\n",
  )
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let home = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/blog/index.html")
  })
  inspect(home.contains("class=\"pagination\""), content="false")
}

///|
async test "theme: head carries hreflang, Open Graph and JSON-LD" {
  // Search engines and link previews read these from the shell, so a site with
  // only a config file and a content folder should not have to author them.
  let root = "_build/theme-seo"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/content/en/blog")
  @tests.ensure_dir("\{root}/content/zh/blog")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Alpha\n  description: A demo site\n  url: https://alpha.test\nsrcDir: content\ni18n:\n  default: en\n  languages: [en, zh]\n",
  )
  @tests.write_file(
    "\{root}/content/en/index.md",
    "---\ntitle: Home\n---\nhi\n",
  )
  @tests.write_file(
    "\{root}/content/zh/index.md",
    "---\ntitle: 首页\n---\nhi\n",
  )
  @tests.write_file(
    "\{root}/content/en/blog/post.md",
    "---\ntitle: A \"quoted\" <post>\ndate: 2026-12-01\nlayout: post\n---\nbody\n",
  )
  @tests.write_file(
    "\{root}/content/zh/blog/post.md",
    "---\ntitle: 文章\ndate: 2026-12-01\nlayout: post\n---\nbody\n",
  )
  @tests.write_file(
    "\{root}/content/en/only.md",
    "---\ntitle: Solo\n---\nsolo\n",
  )
  @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let post = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/blog/post/index.html")
  })
  inspect(
    post.contains(
      "<link rel=\"alternate\" hreflang=\"zh\" href=\"https://alpha.test/zh/blog/post/\">",
    ),
    content="true",
  )
  inspect(
    post.contains(
      "<link rel=\"alternate\" hreflang=\"x-default\" href=\"https://alpha.test/blog/post/\">",
    ),
    content="true",
  )
  inspect(
    post.contains("<meta property=\"og:type\" content=\"article\">"),
    content="true",
  )
  inspect(
    post.contains(
      "<meta property=\"og:title\" content=\"A &quot;quoted&quot; &lt;post&gt;\">",
    ),
    content="true",
  )
  inspect(post.contains("\"@type\":\"BlogPosting\""), content="true")
  inspect(post.contains("\"datePublished\":\"2026-12-01\""), content="true")
  // The title's `<` must not be able to close the script element; a raw
  // `<post>` would, so the escaped text is what has to be there.
  inspect(post.contains("u003cpost"), content="true")
  inspect(post.contains("<post>"), content="false")
  let zh = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/zh/blog/post/index.html")
  })
  inspect(
    zh.contains("<meta property=\"og:locale\" content=\"zh_CN\">"),
    content="true",
  )
  inspect(zh.contains("\"inLanguage\":\"zh\""), content="true")
  // A page that exists in one language declares no alternates rather than a
  // lone self-link.
  let solo = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/only/index.html")
  })
  inspect(solo.contains("hreflang"), content="false")
}

///|
async test "theme: defaults load from theme.toml" {
  let root = "_build/theme-toml"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/themes/toml/_layouts")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Theme\ntheme: toml\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/themes/toml/theme.toml",
    "layout = \"base\"\npermalink = \"/pages/:path/\"\n",
  )
  @tests.write_file(
    "\{root}/themes/toml/_layouts/base.jinja",
    "<main>{{ body }}</main>",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nbody\n")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let html = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/pages/index.html")
  })
  inspect(html.contains("<p>body</p>"), content="true")
}
