// Markdown writing extensions: footnotes, tables of contents and shortcodes.

///|
test "markdown: footnotes are numbered and collected at the end" {
  let html = @lib.render_markdown(
    "A claim[^one] and another[^two].\n\n[^one]: The first note.\n[^two]: The second note, with **markup**.\n",
  )
  inspect(html.contains("class=\"footnote-ref\""), content="true")
  inspect(html.contains("id=\"fnref-one\""), content="true")
  inspect(html.contains("href=\"#fn-one\">1</a>"), content="true")
  inspect(html.contains("href=\"#fn-two\">2</a>"), content="true")
  inspect(html.contains("<section class=\"footnotes\""), content="true")
  inspect(html.contains("<strong>markup</strong>"), content="true")
  inspect(html.contains("[^one]: The first note."), content="false")
}

///|
test "markdown: a repeated footnote reuses its number" {
  let html = @lib.render_markdown(
    "First[^a], again[^a], then[^b].\n\n[^a]: A.\n[^b]: B.\n",
  )
  inspect(html.contains("href=\"#fn-a\">1</a>"), content="true")
  inspect(
    html.contains("class=\"footnote-ref\" id=\"fnref-a\""),
    content="true",
  )
  inspect(
    html.contains("class=\"footnote-ref\" id=\"fnref-b\""),
    content="true",
  )
  inspect(html.contains("<li id=\"fn-a\">"), content="true")
  inspect(html.contains("<li id=\"fn-b\">"), content="true")
}

///|
test "markdown: footnotes in code samples stay as text" {
  let html = @lib.render_markdown(
    "```md\n[^fake]: not a note\n```\n\nInline `[^also]: no`.\n",
  )
  inspect(html.contains("class=\"footnotes\""), content="false")
  inspect(html.contains("[^fake]: not a note"), content="true")
}

///|
test "markdown: toc holds headings up to the requested level" {
  let result = @lib.render_markdown_with(
    "## Alpha\n\n### Beta\n\n## Gamma\n",
    @lib.ShortcodeRegistry::builtin(),
    2,
  )
  inspect(result.toc.length().to_string(), content="3")
  inspect(result.html.contains("<nav class=\"fus-toc\""), content="false")
  let toc = @lib.render_toc(result.toc, 2)
  inspect(toc.contains("href=\"#alpha\">Alpha</a>"), content="true")
  inspect(toc.contains("href=\"#gamma\">Gamma</a>"), content="true")
  inspect(toc.contains("Beta"), content="false")
  inspect(result.html.contains("<h2 id=\"alpha\">"), content="true")
}

///|
test "markdown: a toc shortcode uses the real heading ids" {
  let html = @lib.render_markdown("{{< toc >}}\n\n## Hello World\n")
  inspect(html.contains("<nav class=\"fus-toc\""), content="true")
  inspect(
    html.contains("href=\"#hello-world\">Hello World</a>"),
    content="true",
  )
  inspect(html.contains("<!--fus-toc-->"), content="false")
}

///|
test "markdown: shortcodes accept attributes and markdown bodies" {
  let html = @lib.render_markdown(
    "{{< note >}}\n**Careful** now.\n{{< /note >}}\n\n{{< figure src=\"logo.png\" alt=\"A & B\" caption=\"Caption\" >}}\n",
  )
  inspect(html.contains("<aside class=\"admonition note\">"), content="true")
  inspect(html.contains("<strong>Careful</strong>"), content="true")
  inspect(html.contains("alt=\"A &amp; B\""), content="true")
  inspect(html.contains("<figcaption>"), content="true")
  inspect(html.contains("{{<"), content="false")
}

///|
test "markdown: shortcodes in code and raw blocks are not expanded" {
  let html = @lib.render_markdown(
    "```text\n{{< toc >}}\n```\n\n`{{< note >}}`\n\n{% raw %}\n{{< toc >}}\n{% endraw %}\n",
  )
  inspect(html.contains("<nav class=\"fus-toc\""), content="false")
  inspect(html.contains("<aside"), content="false")
  inspect(html.contains("{{&lt; toc &gt;}}"), content="true")
}

///|
test "markdown: a custom shortcode can be registered" {
  let registry = @lib.ShortcodeRegistry::builtin()
  registry.register("shout", fn(_attrs, _body) { "<b>HELLO</b>" })
  let result = @lib.render_markdown_with("{{< shout >}}", registry, 6)
  inspect(result.html.contains("<b>HELLO</b>"), content="true")
  let plain = @lib.render_markdown_with(
    "{{< shout >}}",
    @lib.ShortcodeRegistry::builtin(),
    6,
  )
  inspect(plain.html.contains("shout"), content="true")
}

///|
async test "build: shortcodes and footnotes survive the page pipeline" {
  let root = "_build/build-markdown-ext"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Extensions\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\n---\n{{< toc >}}\n\n## Section\n\nA note[^one].\n\n[^one]: The note.\n",
  )
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.pages, content="1")
  let html = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("<nav class=\"fus-toc\""), content="true")
  inspect(html.contains("<section class=\"footnotes\""), content="true")
}

///|
test "markdown: duplicate headings are de-duplicated in the toc" {
  let result = @lib.render_markdown_with(
    "## Intro\n\n## Intro\n",
    @lib.ShortcodeRegistry::builtin(),
    6,
  )
  inspect(result.toc[0].id, content="intro")
  inspect(result.toc[1].id, content="intro-2")
  let toc = @lib.render_toc(result.toc, 6)
  inspect(toc.contains("href=\"#intro-2\""), content="true")
}
