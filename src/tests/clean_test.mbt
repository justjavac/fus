// `clean` removes generated files, never sources. These tests pin both halves:
// a normal clean keeps content, and a `dest` that resolves to the site root is
// refused instead of deleting everything.

///|
async test "clean: removes the output and cache, keeps the sources" {
  let root = "_build/clean-normal"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Clean\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.within(90, async fn() {
    @lib.build_site(@lib.make_options(root, None, None, false, false, true))
  })
  |> ignore
  inspect(@fs.exists("\{root}/_site/index.html"), content="true")
  let ok = @tests.within(90, async fn() {
    @lib.clean_site(
      @lib.make_options(root, None, None, false, false, true),
      @lib.CleanScope::OutputAndCache,
    )
  })
  inspect(ok, content="true")
  inspect(@fs.exists("\{root}/_site"), content="false")
  inspect(@fs.exists("\{root}/content/index.md"), content="true")
}

///|
async test "clean: refuses a dest that resolves to the site root" {
  let root = "_build/clean-root"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Clean\nsrcDir: content\ndest: .\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  let ok = @tests.within(90, async fn() {
    @lib.clean_site(
      @lib.make_options(root, None, None, false, false, true),
      @lib.CleanScope::OutputAndCache,
    )
  })
  inspect(ok, content="false")
  // Nothing may be deleted, including the config the guard had to read.
  inspect(@fs.exists("\{root}/content/index.md"), content="true")
  inspect(@fs.exists("\{root}/fus.config.yaml"), content="true")
}

///|
async test "clean: --dest . is refused too" {
  let root = "_build/clean-dest-flag"
  @tests.reset_dir(root)
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  let ok = @tests.within(90, async fn() {
    @lib.clean_site(
      @lib.make_options(root, None, Some("."), false, false, true),
      @lib.CleanScope::OutputOnly,
    )
  })
  inspect(ok, content="false")
  inspect(@fs.exists("\{root}/content/index.md"), content="true")
}

///|
async test "clean: refuses a dest that points at the content source" {
  let root = "_build/clean-content"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Clean\nsrcDir: content\ndest: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  let ok = @tests.within(90, async fn() {
    @lib.clean_site(
      @lib.make_options(root, None, None, false, false, true),
      @lib.CleanScope::OutputAndCache,
    )
  })
  inspect(ok, content="false")
  inspect(@fs.exists("\{root}/content/index.md"), content="true")
  inspect(@fs.exists("\{root}/fus.config.yaml"), content="true")
}

///|
async test "clean: refuses a dest that covers a layout directory" {
  let root = "_build/clean-layouts"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Clean\nsrcDir: content\nlayouts: _layouts\ndest: _layouts\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.write_file("\{root}/_layouts/base.jinja", "keep me\n")
  let ok = @tests.within(90, async fn() {
    @lib.clean_site(
      @lib.make_options(root, None, None, false, false, true),
      @lib.CleanScope::OutputOnly,
    )
  })
  inspect(ok, content="false")
  inspect(@fs.exists("\{root}/_layouts/base.jinja"), content="true")
}

///|
async test "clean: refuses a configuration it cannot parse" {
  let root = "_build/clean-bad-config"
  @tests.reset_dir(root)
  @tests.write_file("\{root}/fus.config.yaml", "site: [\n  title: bad\n")
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.ensure_dir("\{root}/_site")
  @tests.write_file("\{root}/_site/index.html", "keep me")
  let ok = @tests.within(90, async fn() {
    @lib.clean_site(
      @lib.make_options(root, None, None, false, false, true),
      @lib.CleanScope::OutputAndCache,
    )
  })
  inspect(ok, content="false")
  // Falling back to defaults would delete an output the config never named.
  inspect(@fs.exists("\{root}/_site/index.html"), content="true")
}
