// The `llms` generator publishes a plain-text index and the raw page bodies.

///|
async test "llms: the generator writes an index and a full-text companion" {
  let root = "_build/llms-generator"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Example\n  description: A small site\n  url: https://example.com\nsrcDir: content\ngenerate:\n  llms: true\n",
  )
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\ndescription: The landing page\n---\nHello LLM.\n",
  )
  @tests.ensure_dir("\{root}/content/docs")
  @tests.write_file(
    "\{root}/content/docs/start.md",
    "---\ntitle: Start\ndoc: start\ndescription: Install and build\n---\nRun `fus build`.\n",
  )
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let index = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/llms.txt")
  })
  inspect(index.contains("# Example"), content="true")
  inspect(index.contains("> A small site"), content="true")
  inspect(
    index.contains(
      "- [Start](https://example.com/docs/start/): Install and build",
    ),
    content="true",
  )
  inspect(
    index.contains("- [Home](https://example.com/): The landing page"),
    content="true",
  )
  let full = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/llms-full.txt")
  })
  inspect(full.contains("Run `fus build`."), content="true")
  inspect(full.contains("Hello LLM."), content="true")
}

///|
async test "llms: an override of one file leaves the other intact" {
  // Both outputs used to share one context that held a full-text copy of
  // every page. Overriding just the index should not require building that
  // copy, but the default full text must still come out unchanged.
  let root = "_build/llms-override-index"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/_includes")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Example\n  url: https://example.com\nsrcDir: content\ngenerate:\n  llms: true\n",
  )
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\n---\nHello LLM.\n",
  )
  @tests.write_file(
    "\{root}/_includes/llms.jinja",
    "CUSTOM INDEX: {{ site.title }}\n",
  )
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
    |> ignore
  })
  let index = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/llms.txt")
  })
  inspect(index, content="CUSTOM INDEX: Example")
  let full = @tests.within(60, async fn() {
    @fs.read_text("\{root}/_site/llms-full.txt")
  })
  inspect(full.contains("Hello LLM."), content="true")

  // The mirror case: the index is generated, the full text is overridden.
  let root2 = "_build/llms-override-full"
  @tests.reset_dir(root2)
  @tests.ensure_dir("\{root2}/_includes")
  @tests.write_file(
    "\{root2}/fus.config.yaml",
    "site:\n  title: Example\n  url: https://example.com\nsrcDir: content\ngenerate:\n  llms: true\n",
  )
  @tests.write_file(
    "\{root2}/content/index.md",
    "---\ntitle: Home\n---\nHello LLM.\n",
  )
  @tests.write_file(
    "\{root2}/_includes/llms-full.jinja",
    "{% for entry in entries %}BODY: {{ entry.body | safe }}\n{% endfor %}",
  )
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root2, None, None, false, false, true))
    |> ignore
  })
  let index2 = @tests.within(60, async fn() {
    @fs.read_text("\{root2}/_site/llms.txt")
  })
  inspect(index2.contains("# Example"), content="true")
  let full2 = @tests.within(60, async fn() {
    @fs.read_text("\{root2}/_site/llms-full.txt")
  })
  inspect(full2, content="BODY: Hello LLM.\n")
}
