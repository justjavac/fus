// Rebuild planning: which watcher events actually need a build.
//
// `fus serve` runs the same cached build as `fus build`, which already
// re-renders only the pages whose inputs changed. What this planning adds is the
// step before it: a burst that cannot reach the output runs nothing at all, and
// a changed static file is copied on its own instead of re-rendering the site.

///|
async fn watch_config(root : String, extra : String) -> @config.Config {
  @fs.remove(root, recursive=true, allow_missing=true) |> ignore
  @fs.mkdir("\{root}/content", recursive=true) |> ignore
  @fs.mkdir("\{root}/static", recursive=true) |> ignore
  @fs.write_text(
    "\{root}/fus.config.yaml",
    "site:\n  title: Watch\nsrcDir: content\n\{extra}",
  )
  @fs.write_text("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  @fs.write_text("\{root}/static/style.css", "body{}\n")
  @config.load_config(root, None, None, true)
}

///|
async test "serve: events that cannot reach the output skip the rebuild" {
  let cfg = watch_config("_build/serve-watch-nothing", "")
  // `git` rewrites its index constantly, and an editor writes a swap file next
  // to the page being edited. Neither is site input.
  let cases : Array[Array[@fs.FsEvent]] = [
    [],
    [@fs.Modify(".git/index")],
    [@fs.Modify("content/.DS_Store")],
    [@fs.Modify("content/index.md.bak")],
    [@fs.Modify("_site/index.html")],
    [@fs.Modify(".fus-cache/manifest.json")],
    [@fs.Modify("node_modules/pkg/index.js")],
  ]
  for events in cases {
    inspect(@serve.plan_rebuild(events, cfg) is Nothing, content="true")
  }
}

///|
async test "serve: a changed static file is copied, not rebuilt" {
  let cfg = watch_config("_build/serve-watch-assets", "")
  let plan = @serve.plan_rebuild([@fs.Modify("static/style.css")], cfg)
  match plan {
    Assets(files) => {
      inspect(files.length(), content="1")
      let (dir, rel) = files[0]
      inspect(dir, content="static")
      inspect(rel, content="style.css")
    }
    _ => fail("expected an asset copy, got a full rebuild")
  }
  // A new file is copied the same way; a removed one is structural, because the
  // output file has to disappear too.
  let created = @serve.plan_rebuild([@fs.Create("static/print.css")], cfg)
  inspect(created is Assets(_), content="true")
  let removed = @serve.plan_rebuild([@fs.Remove("static/print.css")], cfg)
  inspect(removed is Full, content="true")
  // A non-page file under the content root is an asset as well, and lands
  // beside the pages rather than under `content/`.
  let content_asset = @serve.plan_rebuild([@fs.Modify("content/logo.png")], cfg)
  match content_asset {
    Assets(files) => {
      let (dir, rel) = files[0]
      inspect(dir, content="content")
      inspect(rel, content="logo.png")
    }
    _ => fail("expected an asset copy for a content file")
  }
}

///|
async test "serve: pages, templates, data and config ask for a rebuild" {
  let cfg = watch_config("_build/serve-watch-full", "")
  let cases : Array[(String, Array[@fs.FsEvent])] = [
    ("a page edit", [@fs.Modify("content/index.md")]),
    ("a new page", [@fs.Create("content/new.md")]),
    ("a deleted page", [@fs.Remove("content/index.md")]),
    ("a renamed page", [@fs.Rename(old="content/a.md", new="content/b.md")]),
    ("a layout", [@fs.Modify("_layouts/base.jinja")]),
    ("an include", [@fs.Modify("_includes/menu.jinja")]),
    ("a data file", [@fs.Modify("_data/site.yaml")]),
    ("the config", [@fs.Modify("fus.config.yaml")]),
    ("a theme asset", [@fs.Modify("themes/acme/static/style.css")]),
    // One asset and one page in the same burst: the page wins.
    (
      "an asset and a page",
      [@fs.Modify("static/style.css"), @fs.Modify("content/index.md")],
    ),
  ]
  for entry in cases {
    let (name, events) = entry
    let kind = match @serve.plan_rebuild(events, cfg) {
      Nothing => "nothing"
      Assets(_) => "assets"
      Full => "full"
    }
    if kind != "full" {
      fail("\{name} planned \{kind}")
    }
  }
}

///|
async test "serve: hashed or measured assets still need a rebuild" {
  // A fingerprinted name comes from the bytes and every page links it, so the
  // HTML has to be rewritten in the same pass as the copy.
  let hashed = watch_config("_build/serve-watch-hash", "assetHash: true\n")
  inspect(
    @serve.plan_rebuild([@fs.Modify("static/style.css")], hashed) is Full,
    content="true",
  )
  // An image's intrinsic size is rendered as attributes on the page.
  let measured = watch_config(
    "_build/serve-watch-measure", "imageDimensions: true\n",
  )
  inspect(
    @serve.plan_rebuild([@fs.Modify("content/logo.png")], measured) is Full,
    content="true",
  )
  // A stylesheet next to that image is still a plain copy.
  inspect(
    @serve.plan_rebuild([@fs.Modify("static/style.css")], measured) is Assets(_),
    content="true",
  )
}

///|
/// A minified copy or a bundle output is not what a raw file copy would write,
/// so those assets need the build pipeline rather than the copy fast path.
async test "serve: minified and bundled assets need a full rebuild" {
  let minified = watch_config(
    "_build/serve-watch-minify", "generate:\n  minify: true\n",
  )
  inspect(
    @serve.plan_rebuild([@fs.Modify("static/style.css")], minified) is Full,
    content="true",
  )
  // Images and other extensions are copied unchanged by `minify`.
  inspect(
    @serve.plan_rebuild([@fs.Modify("static/logo.png")], minified) is Assets(_),
    content="true",
  )
  let bundled = watch_config(
    "_build/serve-watch-bundle", "bundles:\n  - output: app.css\n    files: [style.css]\n",
  )
  inspect(
    @serve.plan_rebuild([@fs.Modify("static/style.css")], bundled) is Full,
    content="true",
  )
  // An asset no bundle reads is still a plain copy.
  inspect(
    @serve.plan_rebuild([@fs.Modify("static/print.css")], bundled) is Assets(_),
    content="true",
  )
}
