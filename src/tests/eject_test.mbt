// `fus theme eject` writes a copy of the built-in theme. The copy has to render
// what the compiled theme renders: same shell, same metadata, same article
// markup — otherwise ejecting would silently degrade a site.

///|
async test "theme eject: the copy builds a page with the theme's shell" {
  let root = "_build/eject-site"
  @fs.remove(root, recursive=true, allow_missing=true) |> ignore
  @lib.init_site(root)
  let opts = @lib.make_options(root, None, None, true, false, true)
  inspect(@lib.eject_theme(opts, "themes/fus"), content="true")
  inspect(@fs.exists("\{root}/themes/fus/_layouts/base.jinja"), content="true")
  inspect(@fs.exists("\{root}/themes/fus/static/style.css"), content="true")
  let result = @tests.within(90, async fn() { @lib.build_site(opts) })
  inspect(result.pages, content="5")
  let home = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  // The ejected shell reads `page.seo`, so the tags survive the copy.
  inspect(
    home.contains("<link rel=\"canonical\" href=\"http://localhost:8000/\">"),
    content="true",
  )
  inspect(home.contains("application/ld+json"), content="true")
  inspect(home.contains("class=\"site-header\""), content="true")
  inspect(home.contains("class=\"site-footer\""), content="true")
  let archive = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/blog/index.html")
  })
  inspect(archive.contains("class=\"pagination\""), content="true")
  let post = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/blog/hello-fus/index.html")
  })
  // `post.jinja` declares `layout: base`, so an article still gets the shell.
  inspect(post.contains("<article class=\"post\">"), content="true")
  inspect(
    post.contains("<time datetime=\"2026-12-01\">Dec 1, 2026</time>"),
    content="true",
  )
  inspect(post.contains("class=\"site-header\""), content="true")
  // A second eject must not overwrite a copy the site may have edited.
  let strict = @lib.make_options(root, None, None, false, false, true)
  inspect(@lib.eject_theme(strict, "themes/fus"), content="false")
  inspect(@lib.eject_theme(opts, "themes/fresh-copy"), content="true")
}
