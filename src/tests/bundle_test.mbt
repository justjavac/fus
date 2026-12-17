// Bundling: `bundles:` concatenates CSS or JavaScript files from the static
// directories into one output. These cover order, minification reuse, the
// fingerprint name, the asset count parity with `check`, and the refusals.

///|
async test "build: bundles concatenate in order and keep their sources" {
  let root = "_build/bundle-order"
  @tests.reset_dir(root)
  @tests.within(30, async fn() { @lib.ensure_dir("\{root}/static") })
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Bundle\n  url: https://example.com\nsrcDir: content\nlayout: base\ngenerate:\n  minify: true\nbundles:\n  - output: app.css\n    files: [a.css, b.css]\n  - output: app.js\n    files: [nav.js, extra.js]\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><head><link rel=\"stylesheet\" href=\"/app.css\"><script src=\"/app.js\"></script></head><body>{{ body }}</body></html>",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  @tests.write_file("\{root}/static/a.css", "/* one */\na { x: y; }\n")
  @tests.write_file("\{root}/static/b.css", "b { z: w; }\n")
  @tests.write_file("\{root}/static/nav.js", "// nav\nvar a = 1;\n")
  @tests.write_file("\{root}/static/extra.js", "var b = 2;\n")
  let result = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
  })
  // Four sources, two bundles; the layout overrides the built-in theme, so no
  // built-in stylesheet is planned.
  inspect(result.assets, content="6")
  inspect(result.warnings.length(), content="0")
  let css = @tests.within(30, async fn() {
    @fs.read_text("\{root}/_site/app.css")
  })
  inspect(css, content="a{x:y}\nb{z:w}\n")
  let js = @tests.within(30, async fn() {
    @fs.read_text("\{root}/_site/app.js")
  })
  inspect(js, content="var a = 1;\nvar b = 2;\n")
  // The inputs are still published: a page may keep linking one of them.
  let source = @tests.within(30, async fn() {
    @fs.read_text("\{root}/_site/a.css")
  })
  inspect(source, content="a{x:y}")
  // `check` counts the same assets as the build.
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.errors, content="0")
  inspect(report.assets, content="6")
  let second = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(second.writes, content="0")
  inspect(second.skipped, content="7")
}

///|
/// Every refusal names the bundle and the file, and `check` reports each as an
/// error rather than letting the build quietly produce nothing.
async test "check: bundle problems are errors" {
  let root = "_build/bundle-bad"
  @tests.reset_dir(root)
  @tests.within(30, async fn() { @lib.ensure_dir("\{root}/static/css") })
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Bad bundle\nsrcDir: content\nlayout: base\nbundles:\n  - output: app.css\n    files: [missing.css]\n  - output: bundle.js\n    files: [mod.js]\n  - output: all.css\n    files: [css/theme.css]\n  - output: a.css\n    files: [a.css]\n  - output: notes.txt\n    files: [a.css]\n  - output: two.css\n    files: [a.css]\n    minify: maybe\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><body>{{ body }}</body></html>",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  @tests.write_file("\{root}/static/a.css", "a { x: y; }\n")
  @tests.write_file("\{root}/static/mod.js", "export const a = 1;\n")
  @tests.write_file(
    "\{root}/static/css/theme.css",
    "body { background: url(../img/bg.png); }\n",
  )
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.is_ok(), content="false")
  let mut messages = ""
  for issue in report.issues {
    messages = messages + issue.message + "\n"
  }
  inspect(
    messages.contains(
      "bundle app.css: input missing.css not found under the content directory, static/ or the theme",
    ),
    content="true",
  )
  inspect(
    messages.contains("bundle bundle.js: mod.js is an ES module"),
    content="true",
  )
  // A relative `url()` is rewritten, not refused: `all.css` is a valid bundle.
  inspect(messages.contains("all.css"), content="false")
  inspect(
    messages.contains("bundle a.css: output collides with a file"),
    content="true",
  )
  inspect(
    messages.contains("bundle notes.txt: `output` must end in `.css` or `.js`"),
    content="true",
  )
  // An unrecognised `minify` value falls back to the site default rather than
  // turning the bundle off.
  inspect(messages.contains("two.css"), content="false")
}

///|
/// A relative `url()` is only refused when the bundle moves the file to another
/// directory; a stylesheet in the same directory as its output keeps it.
async test "check: relative urls in the same directory are fine" {
  let root = "_build/bundle-same-dir"
  @tests.reset_dir(root)
  @tests.within(30, async fn() { @lib.ensure_dir("\{root}/static") })
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Same dir\nsrcDir: content\nlayout: base\nbundles:\n  - output: app.css\n    files: [a.css]\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><body>{{ body }}</body></html>",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  @tests.write_file(
    "\{root}/static/a.css",
    "a { background: url(img/bg.png); }\n",
  )
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.is_ok(), content="true")
}

///|
/// A stylesheet in the same directory as its output keeps its relative URLs
/// untouched, and a cross-directory bundle rewrites them to resolve to the same
/// files: `@import`, quoted and unquoted `url()`, with query and fragment tails
/// kept, while absolute, root-relative and `data:` URLs stay as written.
async test "build: a bundle rewrites relative css urls for its output directory" {
  let root = "_build/bundle-rewrite"
  @tests.reset_dir(root)
  @tests.within(30, async fn() { @lib.ensure_dir("\{root}/static/css") })
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Rewrite\nsrcDir: content\nlayout: base\nbundles:\n  - output: all.css\n    files: [css/theme.css]\n  - output: assets/app.css\n    files: [css/theme.css]\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><body>{{ body }}</body></html>",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  @tests.write_file(
    "\{root}/static/css/theme.css",
    "@import \"base.css\";\n.a { background: url(../img/bg.png?v=1); }\n.b { background: url(\"../img/bg.png#x\"); }\n.c { background: url(data:image/png;base64,AAAA); }\n.d { background: url(/root.png); }\n",
  )
  @tests.write_file("\{root}/static/css/base.css", "body { margin: 0; }\n")
  let result = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
  })
  inspect(result.warnings.length(), content="0")
  let root_css = @tests.within(30, async fn() {
    @fs.read_text("\{root}/_site/all.css")
  })
  inspect(root_css.contains("@import \"css/base.css\";"), content="true")
  inspect(root_css.contains("url(img/bg.png?v=1)"), content="true")
  inspect(root_css.contains("url(\"img/bg.png#x\")"), content="true")
  inspect(root_css.contains("url(data:image/png;base64,AAAA)"), content="true")
  inspect(root_css.contains("url(/root.png)"), content="true")
  let sub_css = @tests.within(30, async fn() {
    @fs.read_text("\{root}/_site/assets/app.css")
  })
  inspect(sub_css.contains("@import \"../css/base.css\";"), content="true")
  inspect(sub_css.contains("url(../img/bg.png?v=1)"), content="true")
  inspect(sub_css.contains("url(\"../img/bg.png#x\")"), content="true")
  inspect(sub_css.contains("url(/root.png)"), content="true")
}

///|
/// With `assetHash` on, the bundle is renamed like any other asset and the page
/// that links `/app.css` follows the fingerprinted name.
async test "build: a fingerprinted bundle is renamed and pages follow" {
  let root = "_build/bundle-hash"
  @tests.reset_dir(root)
  @tests.within(30, async fn() { @lib.ensure_dir("\{root}/static") })
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Bundle hash\nsrcDir: content\nlayout: base\nassetHash: true\nbundles:\n  - output: app.css\n    files: [a.css]\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><head><link rel=\"stylesheet\" href=\"/app.css\"></head><body>{{ body }}</body></html>",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  @tests.write_file("\{root}/static/a.css", "a { x: y; }\n")
  let result = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
  })
  inspect(result.assets, content="2")
  let outputs = @tests.within(30, async fn() {
    @lib.collect_files("\{root}/_site", fn(_) { false })
  })
  let mut bundle_name = ""
  for name in outputs {
    if name.has_prefix("app.") && name.has_suffix(".css") {
      bundle_name = name
    }
  }
  inspect(bundle_name.length() > "app.css".length(), content="true")
  let html = @tests.within(30, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("/\{bundle_name}"), content="true")
  // The next build recognises the fingerprinted bundle and rewrites nothing.
  let second = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(second.writes, content="0")
}

///|
/// A malformed entry in `files` must be reported, not dropped: a bundle that
/// silently loses an input produces a file with the wrong contents.
async test "check: malformed bundle inputs are reported, not dropped" {
  let root = "_build/bundle-shape"
  @tests.reset_dir(root)
  @tests.within(30, async fn() { @lib.ensure_dir("\{root}/static") })
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Shape\nsrcDir: content\nlayout: base\nbundles:\n  - output: app.css\n    files: [a.css, 3]\n  - output: other.css\n    files: a.css\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><body>{{ body }}</body></html>",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  @tests.write_file("\{root}/static/a.css", "a { x: y; }\n")
  let report = @tests.within(90, async fn() {
    @lib.check_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(report.is_ok(), content="false")
  let mut messages = ""
  for issue in report.issues {
    messages = messages + issue.message + "\n"
  }
  inspect(
    messages.contains(
      "bundle app.css: every `files` entry must be a relative path under static/",
    ),
    content="true",
  )
  inspect(
    messages.contains(
      "bundle other.css: `files` must be a non-empty list of paths under static/",
    ),
    content="true",
  )
}
