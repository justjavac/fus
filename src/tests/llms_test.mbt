// The `llms` plugin publishes a plain-text index and the raw page bodies.

///|
async test "llms: plugin writes an index and a full-text companion" {
  let root = "_build/llms-plugin"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Example\n  description: A small site\n  url: https://example.com\nsrcDir: content\nplugins: [llms]\n",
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
