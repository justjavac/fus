// Integration tests for the read-only validation pass. Sites are built under
// `_build/` so the repository tree is never touched.

///|
async test "check: a valid site reports no errors" {
  let root = "_build/check-good"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Good\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><body>{{ body }}</body></html>",
  )
  @tests.write_file("\{root}/_includes/note.jinja", "<p>note</p>")
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\nlayout: base\n---\n# Home\n\n{% include \"note\" %}\n",
  )
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="0")
  inspect(report.warnings, content="0")
  inspect(report.pages, content="1")
}

///|
async test "check: broken layouts, permalinks and front matter are reported" {
  let root = "_build/check-bad"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Bad\nsrcDir: content\nlayout: missing\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><body>{{ body }}</body></html>",
  )
  @tests.write_file("\{root}/_includes/note.jinja", "<p>note</p>")
  @tests.write_file(
    "\{root}/content/a.md",
    "---\ntitle: A\nlayout: nope\n---\nbody\n",
  )
  @tests.write_file(
    "\{root}/content/b.md",
    "---\ntitle: B\npermalink: /same/\n---\nbody\n",
  )
  @tests.write_file(
    "\{root}/content/c.md",
    "---\ntitle: C\npermalink: /same/\n---\nbody\n",
  )
  @tests.write_file("\{root}/content/d.md", "---\ntitle: D\nnever closed\n")
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.is_ok(), content="false")
  let mut messages = ""
  for issue in report.issues {
    messages = messages + issue.message + "\n"
  }
  inspect(messages.contains("layout \"nope\" not found"), content="true")
  inspect(
    messages.contains("front matter opens but never closes"),
    content="true",
  )
  inspect(messages.contains("collides with"), content="true")
}

///|
async test "check: unknown generators and drafts are warnings, not errors" {
  let root = "_build/check-warn"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Warn\n  url: https://example.com\nsrcDir: content\ngenerate:\n  sitemap: true\n  fancy: true\n",
  )
  @tests.write_file(
    "\{root}/content/draft.md",
    "---\ntitle: Draft\ndraft: true\n---\nbody\n",
  )
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="0")
  inspect(report.warnings, content="2")
}

///|
async test "check: duplicate detection uses built URLs, language prefix included" {
  // The default language has no URL prefix, so `content/en/about.md` and
  // `content/about.md` are the same output file. Resolving the URL from the raw
  // path put the first one under `/en/about/` and missed the collision.
  let root = "_build/check-i18n"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/content/en")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: I18n\nsrcDir: content\ni18n:\n  default: en\n  languages: [en, zh]\n",
  )
  @tests.write_file(
    "\{root}/content/about.md",
    "---\ntitle: About\n---\nabout\n",
  )
  @tests.write_file(
    "\{root}/content/en/about.md",
    "---\ntitle: About\n---\nabout\n",
  )
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  let mut messages = ""
  for issue in report.issues {
    messages = messages + issue.message + "\n"
  }
  inspect(messages.contains("collides with"), content="true")
}

///|
async test "check: translated pages do not collide" {
  let root = "_build/check-i18n-ok"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/content/en")
  @tests.ensure_dir("\{root}/content/zh")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: I18n\nsrcDir: content\ni18n:\n  default: en\n  languages: [en, zh]\n",
  )
  @tests.write_file(
    "\{root}/content/en/about.md",
    "---\ntitle: About\n---\nen\n",
  )
  @tests.write_file(
    "\{root}/content/zh/about.md",
    "---\ntitle: 关于\n---\nzh\n",
  )
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="0")
}

///|
async test "check: a layout cycle and a missing include are reported" {
  let root = "_build/check-cycle"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Cycle\nsrcDir: content\nlayout: a\n",
  )
  @tests.write_file(
    "\{root}/_layouts/a.jinja",
    "---\nlayout: b\n---\n{% include \"gone\" %}{{ body }}",
  )
  @tests.write_file(
    "\{root}/_layouts/b.jinja",
    "---\nlayout: a\n---\n{{ body }}",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.is_ok(), content="false")
  let mut messages = ""
  for issue in report.issues {
    messages = messages + issue.message + "\n"
  }
  inspect(messages.contains("is in a cycle"), content="true")
  inspect(messages.contains("includes missing"), content="true")
}

///|
/// A site does not need an existing include file for a reference to one to be
/// a finding: a layout that includes `gone` is broken even when `_includes`
/// is absent. `--no-render` skips template rendering, so the structural scan
/// has to catch it on its own.
async test "check: a missing include is reported with no includes present" {
  let root = "_build/check-missing-include"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Missing\nsrcDir: content\nlayout: base\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><body>{% include \"gone\" %}{{ body }}</body></html>",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  let report = @tests.within(60, async fn() {
    @lib.check_site(
      @lib.make_options(root, None, None, false, false, true),
      render=false,
    )
  })
  inspect(report.errors, content="0")
  inspect(report.warnings, content="1")
  inspect(
    report.issues[0].message.contains(
      "layout \"base\" includes missing \"gone\"",
    ),
    content="true",
  )
}

///|
async test "check: a site with the built-in theme needs no layouts" {
  let root = "_build/check-builtin-theme"
  @tests.reset_dir(root)
  @tests.write_file("\{root}/fus.config.yaml", "title: Bare\nsrcDir: content\n")
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Hi\n---\nhi\n")
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="0")
  inspect(report.warnings, content="0")
}

///|
async test "check: theme none warns about a page with no layout" {
  let root = "_build/check-no-layout"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "title: Bare\nsrcDir: content\ntheme: none\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Hi\n---\nhi\n")
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="0")
  inspect(report.warnings, content="1")
  inspect(report.issues[0].message.contains("HTML fragment"), content="true")
}

///|
async test "check: layout none is a deliberate fragment, not a warning" {
  let root = "_build/check-layout-none"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "title: Bare\nsrcDir: content\ntheme: none\n",
  )
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Hi\nlayout: none\n---\nhi\n",
  )
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="0")
  inspect(report.warnings, content="0")
}

///|
async test "check: an unknown theme name names the built-in ones" {
  let root = "_build/check-unknown-theme"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "title: Bare\nsrcDir: content\ntheme: paper\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Hi\n---\nhi\n")
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="1")
  inspect(
    report.issues[0].message.contains("no built-in theme has that name"),
    content="true",
  )
}

///|
async test "check: a generator template whose generator is off is reported" {
  // Generators run by default, so an override only goes unused when the site
  // switches that generator off under `generate`. That looks like a broken
  // override: the file is loaded, nothing uses it.
  let root = "_build/check-generator-unused"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/_includes")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "title: Bare\nurl: https://example.com\nsrcDir: content\ngenerate:\n  sitemap: false\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Hi\n---\nhi\n")
  @tests.write_file("\{root}/_includes/sitemap.jinja", "<urlset/>")
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.warnings, content="1")
  inspect(
    report.issues[0].message.contains("turn \"sitemap\" on under `generate`"),
    content="true",
  )
  // Every generator on: the override runs, and there is nothing to report.
  let root2 = "_build/check-generator-used"
  @tests.reset_dir(root2)
  @tests.ensure_dir("\{root2}/_includes")
  @tests.write_file(
    "\{root2}/fus.config.yaml",
    "title: Bare\nsrcDir: content\n",
  )
  @tests.write_file("\{root2}/content/index.md", "---\ntitle: Hi\n---\nhi\n")
  @tests.write_file("\{root2}/_includes/sitemap.jinja", "<urlset/>")
  let ok = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root2, None, None, false, false, true))
  })
  inspect(ok.warnings, content="0")
  // `_layouts` is accepted for a generator template too, so the warning has to
  // look there as well.
  let root3 = "_build/check-generator-layout"
  @tests.reset_dir(root3)
  @tests.ensure_dir("\{root3}/_layouts")
  @tests.write_file(
    "\{root3}/fus.config.yaml",
    "title: Bare\nurl: https://example.com\nsrcDir: content\ngenerate:\n  sitemap: false\n",
  )
  @tests.write_file("\{root3}/content/index.md", "---\ntitle: Hi\n---\nhi\n")
  @tests.write_file("\{root3}/_layouts/sitemap.jinja", "<urlset/>")
  let layout_report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root3, None, None, false, false, true))
  })
  inspect(layout_report.warnings, content="1")
  inspect(
    layout_report.issues[0].message.contains(
      "turn \"sitemap\" on under `generate`",
    ),
    content="true",
  )
}

///|
async test "check: include syntax inside code is not a missing include" {
  // A docs page that shows `{% include "menu.jinja" %}` is displaying syntax.
  // Reporting it makes the warning list noise, and noise is what people learn
  // to skip.
  let root = "_build/check-code-include"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/_includes")
  @tests.write_file("\{root}/_includes/real.jinja", "note")
  @tests.write_file("\{root}/fus.config.yaml", "title: Docs\nsrcDir: content\n")
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Docs\n---\nFenced:\n\n```jinja\n{% include \"gone.jinja\" %}\n```\n\nInline: `{% include \"also-gone.jinja\" %}`.\n",
  )
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.warnings, content="0")
  let root2 = "_build/check-real-include"
  @tests.reset_dir(root2)
  @tests.ensure_dir("\{root2}/_includes")
  @tests.write_file("\{root2}/_includes/real.jinja", "note")
  @tests.write_file(
    "\{root2}/fus.config.yaml",
    "title: Docs\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root2}/content/index.md",
    "---\ntitle: Docs\n---\n{% include \"gone.jinja\" %}\n",
  )
  let real = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root2, None, None, false, false, true))
  })
  inspect(real.warnings, content="1")
}

///|
async test "check: an include that includes a missing file is reported" {
  // With the built-in theme, slots are includes: `header.jinja` renders
  // `menu.jinja`. Checking only layouts and pages let a renamed partial fail at
  // render time, where the engine writes `<!-- missing template -->` into HTML.
  let root = "_build/check-include-in-include"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/_includes")
  @tests.write_file("\{root}/fus.config.yaml", "title: Docs\nsrcDir: content\n")
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Docs\n---\nhi\n")
  @tests.write_file(
    "\{root}/_includes/header.jinja",
    "{% include \"menu.jinja\" %}",
  )
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.warnings, content="1")
  inspect(
    report.issues[0].message.contains(
      "include \"header\" includes missing \"menu.jinja\"",
    ),
    content="true",
  )
}

///|
async test "check: a missing configuration file is an error" {
  // A site is defined by its config. Falling back to defaults built zero pages
  // and exited `0`, which CI read as success, so the absence is now fatal.
  let root = "_build/check-no-config"
  @tests.reset_dir(root)
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="1")
  inspect(
    report.issues[0].message.contains("no configuration at"),
    content="true",
  )
}

///|
async test "check: an empty configuration file is an error too" {
  let root = "_build/check-empty-config"
  @tests.reset_dir(root)
  @tests.write_file("\{root}/fus.config.yaml", "\n")
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="1")
}

///|
/// A config file with only comments is valid YAML and means "all defaults";
/// it must not be reported as unparsable just because the parser yields no
/// document.
async test "check: a comment-only configuration file parses as defaults" {
  let root = "_build/check-comment-config"
  @tests.reset_dir(root)
  @tests.write_file("\{root}/fus.config.yaml", "# defaults only\n")
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  let report = @tests.within(60, async fn() {
    @lib.check_site(
      @lib.make_options(root, None, None, false, false, true),
      render=false,
    )
  })
  inspect(report.errors, content="0")
}

///|
async test "check: an unparsable configuration file is an error" {
  let root = "_build/check-broken-config"
  @tests.reset_dir(root)
  @tests.write_file("\{root}/fus.config.yaml", "site:\n\ttitle: Bad\n")
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="1")
  inspect(report.issues[0].message.contains("cannot parse"), content="true")
}

///|
async test "check: a file that collides with a generator output is reported" {
  // The build keeps `static/robots.txt` and skips the generator, so the file
  // the site thinks it has is not the one writing the output.
  let root = "_build/check-generator-conflict"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/static")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Mine\n  url: https://example.com\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  @tests.write_file("\{root}/static/robots.txt", "User-agent: *\nDisallow: /\n")
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.warnings, content="1")
  let found = report.issues.any(fn(issue) {
    issue.message.contains("robots.txt") && issue.message.contains("robots")
  })
  inspect(found, content="true")
}

///|
async test "check: generators that need site.url are reported" {
  let root = "_build/check-generator-url"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Local\nsrcDir: content\ngenerate:\n  sitemap: true\n  rss: true\n",
  )
  @tests.write_file("\{root}/content/post.md", "---\ntitle: Post\n---\npost\n")
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.warnings, content="1")
  inspect(report.issues[0].message.contains("site.url"), content="true")
  // The default set runs on sites without a public URL; saying so would be noise.
  let root2 = "_build/check-generator-url-default"
  @tests.reset_dir(root2)
  @tests.write_file(
    "\{root2}/fus.config.yaml",
    "site:\n  title: Local\nsrcDir: content\n",
  )
  @tests.write_file("\{root2}/content/post.md", "---\ntitle: Post\n---\npost\n")
  let quiet = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root2, None, None, false, false, true))
  })
  inspect(quiet.warnings, content="0")
}

///|
async test "check: internal links to pages and assets resolve" {
  let root = "_build/check-links-good"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/content/blog")
  @tests.ensure_dir("\{root}/static")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Links\nsrcDir: content\nlayout: base\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><body>{{ body }}</body></html>",
  )
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\nlayout: base\n---\n[about](/about/) [asset](/logo.png) [external](https://example.com/x)\n\n```md\n[not a link](/nope/)\n```\n",
  )
  @tests.write_file(
    "\{root}/content/about.md",
    "---\ntitle: About\nlayout: base\n---\nabout\n",
  )
  @tests.write_file(
    "\{root}/content/blog/index.md",
    "---\ntitle: Blog\nlayout: base\n---\n[post](post/)\n",
  )
  @tests.write_file(
    "\{root}/content/blog/post.md",
    "---\ntitle: Post\nlayout: base\n---\npost\n",
  )
  @tests.write_file("\{root}/static/logo.png", "png")
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="0")
  inspect(report.warnings, content="0")
}

///|
async test "check: a broken internal link is an error" {
  let root = "_build/check-links-bad"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Links\nsrcDir: content\nlayout: base\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><body>{{ body }}</body></html>",
  )
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\nlayout: base\n---\n[missing](/missing/)\n",
  )
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="1")
  inspect(
    report.issues[0].message.contains("broken internal link"),
    content="true",
  )
}

///|
async test "check: template expressions in link targets are not broken links" {
  // The URL is decided at render time, so the read-only pass cannot resolve it.
  // Reporting it makes every site with a templated menu fail `fus check`.
  let root = "_build/check-links-template"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Links\nsrcDir: content\nlayout: base\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><body>{{ body }}</body></html>",
  )
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\nlayout: base\n---\n[gallery]({{ page.base | safe }}/themes/) [conditional]({% if page.tag %}/tags/{% endif %})\n\n<a href=\"{{ page.base | safe }}/docs/\">docs</a> [about](/about/)\n",
  )
  @tests.write_file(
    "\{root}/content/about.md",
    "---\ntitle: About\nlayout: base\n---\nabout\n",
  )
  let report = @tests.within(60, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="0")
  inspect(report.warnings, content="0")
}

///|
/// A layout that does not compile writes `<!-- template error -->` into the
/// page instead of raising, so a build ships a broken page with only a warning.
/// `check` renders the site in memory and fails on it before the deploy.
async test "check: a broken layout is an error, not a green build" {
  let root = "_build/check-template-error"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Broken\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><body>{% if page.title %}{{ body }}</body></html>",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.is_ok(), content="false")
  let found = report.issues.any(fn(issue) {
    issue.message.contains("index.md") &&
    issue.message.contains("template error")
  })
  inspect(found, content="true")
  // The structural pass alone still passes: that is what `--no-render` runs.
  let structural = @tests.within(90, async fn() {
    @lib.check_site(
      @lib.make_options(root, None, None, false, false, true),
      render=false,
    )
  })
  inspect(structural.is_ok(), content="true")
  // And `build` keeps its old contract: a warning, exit 0, page written.
  let built = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(built.writes, content="1")
  assert_eq(built.template_errors.length(), 1)
}

///|
/// A Liquid include that fails to compile fails every page that renders it.
async test "check: a broken liquid include names the page" {
  let root = "_build/check-template-error-liquid"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Liquid\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.liquid",
    "<html><body>{% include \"nav\" %}{{ body }}</body></html>",
  )
  @tests.write_file("\{root}/_includes/nav.liquid", "{% for item in %}")
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.is_ok(), content="false")
  let found = report.issues.any(fn(issue) {
    issue.message.contains("index.md") &&
    issue.message.contains("template error")
  })
  inspect(found, content="true")
}

///|
/// `check` renders, so it must leave the site exactly as it found it: no
/// `_site`, no `.fus-cache`, and no new bytes in either after a build.
async test "check: rendering writes nothing" {
  let root = "_build/check-read-only"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Untouched\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.is_ok(), content="true")
  inspect(@fs.exists("\{root}/_site"), content="false")
  inspect(@fs.exists("\{root}/.fus-cache"), content="false")
  // After a build, the same pass leaves the manifest and the output alone.
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
    |> ignore
  })
  let page_before = @tests.within(30, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  let manifest_path = "\{root}/.fus-cache/manifest.json"
  let manifest_before = @tests.within(30, async fn() {
    @fs.read_text(manifest_path)
  })
  @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
    |> ignore
  })
  let page_after = @tests.within(30, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  let manifest_after = @tests.within(30, async fn() {
    @fs.read_text(manifest_path)
  })
  assert_eq(page_after, page_before)
  assert_eq(manifest_after, manifest_before)
}

///|
/// `check` and `build` must report the same `assets` for the same site. They
/// used to count different things — files copied this run against files
/// scanned — so a CI gate comparing the two numbers saw a mismatch that was
/// not a real difference. The set is: theme `static/`, site `static/`,
/// non-page files under the content root and the built-in stylesheet.
async test "check: the asset count matches the build" {
  let root = "_build/check-assets-parity"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Parity\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.ensure_dir("\{root}/static")
  @tests.write_file("\{root}/static/app.txt", "asset\n")
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  // `app.txt` and the built-in stylesheet the compiled shell links.
  inspect(result.assets, content="2")
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  assert_eq(report.assets, result.assets)
  // A second build copies nothing but reports the same set.
  let again = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(again.writes, content="0")
  inspect(again.assets, content="2")
}

///|
/// A site that brings its own `base` layout links its own CSS, so the built-in
/// stylesheet is not written. `check` has to drop it from the count too.
async test "check: a site base layout drops the built-in stylesheet" {
  let root = "_build/check-assets-base"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Own\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><body>{{ body }}</body></html>",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Hi\n---\nhi\n")
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.assets, content="0")
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  assert_eq(report.assets, result.assets)
}
