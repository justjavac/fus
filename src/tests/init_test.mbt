// `init` writes a complete site. The generated files are the ones the README
// promises, and the site they form has to build without edits.

///|
async test "init: the scaffold is a site that builds" {
  let root = "_build/init-scaffold"
  @fs.remove(root, recursive=true, allow_missing=true) |> ignore
  @lib.init_site(root)
  // Running it twice must not fail or duplicate anything.
  @lib.init_site(root)
  let result = @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  // Five pages (home, three posts, one archive) and one pagination page.
  inspect(result.pages, content="5")
  inspect(result.generated, content="1")
  inspect(result.assets, content="1")
  // The scaffold owns one slot, not the shell: the built-in theme provides the
  // document, the stylesheet and the SEO tags, and `head.jinja` adds to it.
  inspect(@fs.exists("\{root}/_layouts/head.jinja"), content="true")
  inspect(@fs.exists("\{root}/_layouts/base.jinja"), content="false")
  inspect(@fs.exists("\{root}/static/style.css"), content="false")
  let home = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(home.contains("Welcome to Fus"), content="true")
  inspect(
    home.contains("<link rel=\"stylesheet\" href=\"/style.css\">"),
    content="true",
  )
  inspect(home.contains("class=\"site-header\""), content="true")
  inspect(
    home.contains("<link rel=\"canonical\" href=\"http://localhost:8000/\">"),
    content="true",
  )
  inspect(home.contains("application/ld+json"), content="true")
  // The data file reaches the page through the slot the scaffold writes.
  inspect(
    home.contains("<meta name=\"author\" content=\"Fus User\">"),
    content="true",
  )
  let post = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/blog/hello-fus/index.html")
  })
  inspect(
    post.contains("<time datetime=\"2026-12-01\">Dec 1, 2026</time>"),
    content="true",
  )
  inspect(post.contains("\"@type\":\"BlogPosting\""), content="true")
  inspect(@fs.exists("\{root}/_site/blog/page/2/index.html"), content="true")
}
