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
  let home = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(home.contains("Welcome to Fus"), content="true")
  // The scaffold ships a stylesheet and a data file; a site that never links
  // the first or reads the second looks broken to anyone who just ran `init`.
  inspect(
    home.contains("<link rel=\"stylesheet\" href=\"/style.css\">"),
    content="true",
  )
  inspect(home.contains("Powered by Fus · Fus User"), content="true")
  let post = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/blog/hello-fus/index.html")
  })
  inspect(post.contains("<time>Dec 1, 2026</time>"), content="true")
  inspect(@fs.exists("\{root}/_site/blog/page/2/index.html"), content="true")
}
