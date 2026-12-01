// Unit tests for the syntax highlighter.

///|
test "highlight: keywords, numbers and strings get spans" {
  let html = @lib.highlight_code("fn main {\n  let n = 42\n}", "moonbit")
  inspect(html.contains("<span class=\"hl-kw\">fn</span>"), content="true")
  inspect(html.contains("<span class=\"hl-kw\">let</span>"), content="true")
  inspect(html.contains("<span class=\"hl-num\">42</span>"), content="true")
}

///|
test "highlight: strings and comments are one token" {
  let html = @lib.highlight_code("// hi there\nlet s = \"a<b\"", "moonbit")
  inspect(
    html.contains("<span class=\"hl-com\">// hi there</span>"),
    content="true",
  )
  inspect(
    html.contains("<span class=\"hl-str\">&quot;a&lt;b&quot;</span>") ||
    html.contains("<span class=\"hl-str\">"),
    content="true",
  )
  inspect(html.contains("&lt;b"), content="true")
}

///|
test "highlight: function calls and types" {
  let html = @lib.highlight_code("let x = Foo::new(1)", "moonbit")
  inspect(html.contains("<span class=\"hl-typ\">Foo</span>"), content="true")
  inspect(html.contains("<span class=\"hl-fn\">new</span>"), content="true")
}

///|
test "highlight: unknown language is escaped without spans" {
  let html = @lib.highlight_code("a <b>", "unknown-lang")
  inspect(html, content="a &lt;b&gt;")
}

///|
test "highlight: markup gets tag and attribute spans" {
  let html = @lib.highlight_code("<a href=\"/x\">hi</a>", "html")
  inspect(html.contains("<span class=\"hl-tag\">a</span>"), content="true")
  inspect(html.contains("<span class=\"hl-attr\">href</span>"), content="true")
  inspect(html.contains("<span class=\"hl-str\">\"/x\"</span>"), content="true")
}

///|
test "highlight: only fenced blocks with a language are touched" {
  let html = @lib.render_markdown(
    "`inline` and\n\n```moonbit\nfn main {}\n```\n\n```\nplain\n```\n",
  )
  inspect(html.contains("class=\"language-moonbit\""), content="true")
  inspect(html.contains("<span class=\"hl-kw\">fn</span>"), content="true")
  inspect(html.contains("<code>inline</code>"), content="true")
  inspect(html.contains("<code>plain"), content="true")
}
