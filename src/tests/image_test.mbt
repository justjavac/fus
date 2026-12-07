// Local images get intrinsic dimensions from their header, without decoding
// pixels or adding an image codec dependency.

///|
async test "images: local image headers add width and height" {
  let root = "_build/image-dimensions"
  @tests.reset_dir(root)
  @tests.ensure_dir("\{root}/static/images")
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Images\nsrcDir: content\nimageDimensions: true\n",
  )
  // A minimal GIF89a header: 2 pixels wide, 3 pixels high.
  @fs.write_binary("\{root}/static/images/icon.gif", b"GIF89a\x02\x00\x03\x00")
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\n---\n![icon](/images/icon.gif)\n![remote](https://example.com/x.png)\n",
  )
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, true, false, true))
    |> ignore
  })
  let html = @tests.within(90, async fn() {
    @fs.read_text("\{root}/_site/index.html")
  })
  inspect(html.contains("width=\"2\" height=\"3\""), content="true")
  inspect(html.contains("https://example.com/x.png"), content="true")
}
