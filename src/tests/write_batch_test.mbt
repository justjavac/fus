// Page writes are batched and issued concurrently: the async runtime is
// single-threaded for MoonBit code, but blocking filesystem work runs on its IO
// worker pool, which is where a cold build spends its time.

///|
/// A build that crosses the batch boundary still writes every page, once, and
/// reports the same count a sequential write would.
async test "build: batched writes cover every page across the batch boundary" {
  let root = "_build/write-batch"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Batch\nsrcDir: content\n",
  )
  @tests.write_file(
    "\{root}/_layouts/base.jinja",
    "<html><body>{{ body }}</body></html>",
  )
  // 70 pages: bigger than one batch, so at least two flushes happen.
  let pages : Array[String] = []
  for i = 0; i < 70; i = i + 1 {
    pages.push(i.to_string())
    @tests.write_file(
      "\{root}/content/p\{i}.md",
      "---\ntitle: Page \{i}\nlayout: base\n---\npage \{i}\n",
    )
  }
  let result = @tests.within(120, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.writes, content="70")
  inspect(result.pages, content="70")
  for name in pages {
    let path = "\{root}/_site/p\{name}/index.html"
    let exists = @tests.within(30, async fn() { @fs.exists(path) })
    if !exists {
      inspect(path, content="written")
    }
  }
  // The output is a real page, not an empty file left by a cancelled write.
  let html = @tests.within(30, async fn() {
    @fs.read_text("\{root}/_site/p69/index.html")
  })
  inspect(html.contains("page 69"), content="true")
}
