// Regression tests for `_data` nesting and generated URLs.

///|
async test "data: nested data files land at their full path" {
  let root = "_build/build-nested-data"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Data\nsrcDir: content\n",
  )
  @tests.ensure_dir("\{root}/_data/nav")
  @tests.write_file("\{root}/_data/nav/links.yaml", "home: Home\nblog: Blog\n")
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\n---\n[{{ data.nav.links.home }}] [{{ data.nav.links.blog }}]\n",
  )
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  inspect(result.pages, content="1")
  let html = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("[Home] [Blog]"), content="true")
}

///|
/// A CSV data file is a table: `_data/people.csv` arrives as `data.people`, an
/// array of objects keyed by the header row. TSV works the same way.
async test "data: a CSV file becomes an array of records" {
  let root = "_build/build-csv-data"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Table\nsrcDir: content\n",
  )
  @tests.ensure_dir("\{root}/_data")
  @tests.write_file(
    "\{root}/_data/people.csv",
    "name,role,note\nAda,engineer,\"likes, commas\"\nBob,writer,plain\n",
  )
  @tests.write_file("\{root}/_data/tabs.tsv", "name\tcount\nAda\t3\n")
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\n---\n{% for p in data.people %}[{{ p.name }}:{{ p.role }}:{{ p.note }}]{% endfor %} {[{{ data.tabs[0].count }}]}\n",
  )
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
    |> ignore
  })
  let html = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("[Ada:engineer:likes, commas]"), content="true")
  inspect(html.contains("[Bob:writer:plain]"), content="true")
  inspect(html.contains("[3]"), content="true")
}

///|
async test "build: the root page URL has a single slash" {
  let root = "_build/build-root-url"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Root\n  url: https://example.com\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  let sitemap = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/sitemap.xml")
  })
  inspect(sitemap.contains("<loc>https://example.com/</loc>"), content="true")
}
