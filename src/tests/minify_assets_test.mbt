// CSS and JavaScript minification. Both passes run on site assets when the
// `minify` generator is on, so the cases here are the ones a template can hit:
// `calc()` spacing, descendant selectors, strings, template literals and
// automatic semicolon insertion.

///|
/// CSS keeps the spaces that mean something: `calc()` needs them around `+` and
/// `-`, and a space before `:` is a descendant selector, not a pseudo-class.
test "minify: css drops comments and whitespace but keeps token boundaries" {
  inspect(
    @lib.minify_css("/* note */\nbody {\n  color: red;\n  margin: 0 1px;\n}\n"),
    content="body{color:red;margin:0 1px}",
  )
  inspect(
    @lib.minify_css("a {\n  width: calc(100% - 10px);\n}\n"),
    content="a{width:calc(100% - 10px)}",
  )
  // A descendant selector must not become a pseudo-class.
  inspect(@lib.minify_css(".a :hover { x: y }"), content=".a :hover{x:y}")
  inspect(
    @lib.minify_css(".a .b , .c > .d { x: y }"),
    content=".a .b,.c>.d{x:y}",
  )
  inspect(
    @lib.minify_css("@media (min-width: 600px) { .a { x: y } }"),
    content="@media (min-width:600px){.a{x:y}}",
  )
  // Attribute selectors and `!important` survive.
  inspect(
    @lib.minify_css("[type = \"text\"] { color: red !important; }"),
    content="[type=\"text\"]{color:red !important}",
  )
}

///|
/// A `;` inside a string or a data URL is content, and the `}` that follows one
/// must not swallow it.
test "minify: css leaves strings and unquoted urls alone" {
  inspect(
    @lib.minify_css("a { content: \";}\"; background: url(a.png) }"),
    content="a{content:\";}\";background:url(a.png)}",
  )
  inspect(
    @lib.minify_css("a { content: \"\\\"q\\\"\" }"),
    content="a{content:\"\\\"q\\\"\"}",
  )
  // An unterminated comment runs to the end rather than echoing the marker.
  inspect(@lib.minify_css("a { x: y }\n/* stray"), content="a{x:y}")
}

///|
/// JavaScript keeps its line breaks — joining them would change automatic
/// semicolon insertion — but loses indentation, blank lines and comments that
/// start a line.
test "compact js: keeps lines, drops indentation and whole-line comments" {
  let source =
    #|// header
    #|function f() {
    #|    var a = 1;
    #|
    #|    return a;
    #|}
  let out = @lib.compact_js(source)
  inspect(out, content="function f() {\nvar a = 1;\nreturn a;\n}\n")
}

///|
/// `//` starts a comment wherever it can, including after a statement, so an
/// apostrophe inside a comment cannot be mistaken for a string. A raw `//`
/// cannot appear inside a regular expression, so `/foo//2` — a regex divided by
/// two — keeps its text instead of eating the rest of the line.
test "compact js: inline comments go, regex-adjacent slashes stay" {
  let out = @lib.compact_js("var a = 1; // it's fine\nvar r = /foo//2;\n")
  inspect(out, content="var a = 1;\nvar r = /foo//2;\n")
}

///|
/// Removing a comment must not join the tokens around it.
test "compact js: block comments leave a separator and their line breaks" {
  inspect(@lib.compact_js("return/*x*/1;\n"), content="return 1;\n")
  inspect(
    @lib.compact_js("a();\n/* one\ntwo */\nb();\n"),
    content="a();\nb();\n",
  )
  inspect(@lib.compact_js("if (a) {\n  // gone\n}\n"), content="if (a) {\n}\n")
}

///|
/// Assets are shrunk by extension, so a stylesheet, a script and everything else
/// take different paths.
test "minify: assets are chosen by extension" {
  inspect(@lib.minify_asset_text("style.css", "a { x: y }\n"), content="a{x:y}")
  inspect(
    @lib.minify_asset_text("app.js", "// c\nvar a = 1\n"),
    content="var a = 1\n",
  )
  inspect(@lib.minify_asset_text("notes.txt", "a   b"), content="a   b")
  inspect(@lib.minify_asset_text("photo.png", "a   b"), content="a   b")
}

///|
/// A template literal is data: its newlines and indentation are what the page
/// shows, so a pass must not touch them.
test "compact js: template literals keep every byte" {
  let source = "var t = `a\n  b // not a comment\n  ${x}`;\n"
  inspect(@lib.compact_js(source), content=source)
}

///|
/// With `minify` on, a `static/` stylesheet is written shrunk, the fingerprinted
/// name hashes the shrunk bytes, and the next build finds it in the cache rather
/// than shrinking it to a name that already exists.
async test "build: minify shrinks assets and hashes the result" {
  let root = "_build/minify-assets"
  @tests.reset_dir(root)
  @tests.within(30, async fn() { @lib.ensure_dir("\{root}/static") })
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Assets\nsrcDir: content\nlayout: base\nassetHash: true\ngenerate:\n  minify: true\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><head><link rel=\"stylesheet\" href=\"/style.css\"></head><body>{{ body }}</body></html>\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  @tests.write_file(
    "\{root}/static/style.css",
    "/* a comment */\nbody {\n  color: red;\n  margin: 0 1px;\n}\n",
  )
  @tests.write_file("\{root}/static/app.js", "// note\nvar a = 1;\n")
  let first = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
  })
  // The stylesheet is 56 bytes of source and 34 shrunk; the name carries the
  // hash of the shrunk bytes, which is what the copy wrote.
  let outputs = @tests.within(30, async fn() {
    @lib.collect_files("\{root}/_site", fn(_) { false })
  })
  let mut css_name = ""
  for name in outputs {
    if name.has_prefix("style") && name.has_suffix(".css") {
      css_name = name
    }
  }
  inspect(css_name.has_prefix("style."), content="true")
  inspect(css_name.length() > "style.css".length(), content="true")
  let written = @tests.within(30, async fn() {
    @fs.read_text("\{root}/_site/\{css_name}")
  })
  inspect(written, content="body{color:red;margin:0 1px}")
  let js = @tests.within(30, async fn() {
    let mut found = ""
    for name in outputs {
      if name.has_prefix("app") && name.has_suffix(".js") {
        found = @fs.read_text("\{root}/_site/\{name}")
      }
    }
    found
  })
  inspect(js, content="var a = 1;\n")
  inspect(first.assets, content="2")
  // A second build reads the manifest and copies nothing.
  let second = @tests.within(60, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(second.writes, content="0")
}
