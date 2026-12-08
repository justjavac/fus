// Regression tests for the HTML minifier and the heading-anchor pass. Both walk
// UTF-16 text, so they cover CJK and emoji as well as ASCII.

///|
test "minify: text collapses, pre and script keep their bytes" {
  let html =
    #|<!doctype html>
    #|<html>
    #|  <head>
    #|    <script>
    #|      var a = 1
    #|      var b = a < 2
    #|    </script>
    #|  </head>
    #|  <body>
    #|    <pre>
    #|  keep   this
    #|</pre>
    #|    <p>Hello</p>
    #|    <p>中文 🚀 text</p>
    #|  </body>
    #|</html>
  let out = @lib.minify_html(html)
  // Newlines between tags are flattened; the indentation stays as spaces.
  inspect(out.contains("</p>\n"), content="false")
  inspect(out.contains("<p>Hello</p>"), content="true")
  inspect(out.contains("<p>中文 🚀 text</p>"), content="true")
  // `script` keeps newlines: joining two statements with a space breaks ASI.
  inspect(out.contains("var a = 1\n      var b = a < 2"), content="true")
  // `pre` keeps its layout.
  inspect(out.contains("<pre>\n  keep   this\n</pre>"), content="true")
  // Exactly one trailing newline, no leading blank line.
  inspect(out.has_prefix("<!doctype html>"), content="true")
  inspect(out.has_suffix("</html>\n"), content="true")
}

///|
test "minify: unclosed raw block degrades to flattened text" {
  let out = @lib.minify_html("<style>\nbody { color: red }\n")
  inspect(out.contains("<style> body { color: red }"), content="true")
}

///|
test "minify: an emoji survives a pass unchanged" {
  let out = @lib.minify_html("<p>🚀</p>\n")
  inspect(out, content="<p>🚀</p>\n")
}

///|
test "markdown: headings get ids, including CJK, and repeats are numbered" {
  let html = @lib.render_markdown(
    "# Hello\n\n## 中文 标题\n\n## Hello\n\n### a 🚀 b\n",
  )
  inspect(html.contains("<h1 id=\"hello\">"), content="true")
  inspect(html.contains("<h2 id=\"中文-标题\">"), content="true")
  inspect(html.contains("<h2 id=\"hello-2\">"), content="true")
  inspect(html.contains("<h3 id=\"a-🚀-b\">"), content="true")
}

///|
test "markdown: text that merely looks like a heading is left alone" {
  let html = @lib.render_markdown("a <h1 b\n\n`<h2>`\n")
  inspect(html.contains("a &lt;h1 b"), content="true")
}

///|
test "char_at: indexes are UTF-16 code units and match slicing" {
  let s = "中a🚀b"
  assert_eq(s.length(), 5)
  assert_eq(@lib.char_at(s, 0), '中')
  assert_eq(@lib.char_at(s, 1), 'a')
  assert_eq(@lib.char_at(s, 2), '🚀')
  assert_eq(@lib.slice(s, 2, 4), "🚀")
  assert_eq(@lib.char_at(s, 4), 'b')
  // The second half of the pair is not a character; it must not panic.
  assert_eq(@lib.char_at(s, 3), '\u{FFFD}')
}

///|
/// The minify generator used to run as a second pass that re-read and rewrote
/// every page, so a build reported twice as many writes as files. It now
/// minifies before the write, which also keeps the count equal to pages + assets.
async test "build: minify writes each page once" {
  let root = "_build/minify-once"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Minify\nsrcDir: content\nlayout: base\ngenerate:\n  minify: true\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html>\n  <body>\n    {{ body }}\n  </body>\n</html>\n",
  )
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\n---\nhello\n",
  )
  @tests.write_file(
    "\{root}/content/other.md",
    "---\ntitle: Other\n---\nworld\n",
  )
  let result = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.pages, content="2")
  inspect(result.writes, content="2")
  let html = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("<p>hello</p>"), content="true")
  inspect(html.contains("\n    "), content="false")
}
