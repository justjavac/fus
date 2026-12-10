// Agent-facing commands use the same site as the build pipeline. These tests
// check the parts that are easy to get wrong: idempotent AGENTS.md updates,
// source classification and snapshot comparison.

///|
async test "agent-init: refreshes only the managed block" {
  let root = "_build/agent-init"
  @tests.reset_dir(root)
  let path = "\{root}/AGENTS.md"
  @tests.write_file(path, "Hand written notes.\n\n")
  let ok = @tests.within(30, async fn() {
    @lib.agent_init_command(
      @lib.make_options(root, None, None, false, false, true),
      false,
    )
  })
  inspect(ok, content="true")
  let first = @tests.within(30, async fn() { @fs.read_text(path) })
  inspect(first.contains("Hand written notes."), content="true")
  inspect(first.contains("<!-- BEGIN FUS AGENTS"), content="true")
  inspect(first.contains("fus pages --root . --json"), content="true")
  // A second run is a no-op: no duplicate markers, no lost user text.
  @tests.within(30, async fn() {
    @lib.agent_init_command(
      @lib.make_options(root, None, None, false, false, true),
      false,
    )
  })
  |> ignore
  let second = @tests.within(30, async fn() { @fs.read_text(path) })
  inspect(second == first, content="true")
  let marker = "<!-- BEGIN FUS AGENTS"
  let begin_count = (
      second.length() - second.replace_all(old=marker, new="").length()
    ) /
    marker.length()
  inspect(begin_count, content="1")
}

///|
async test "pages: classifies scaffold files and explains a missing path" {
  let root = "_build/agent-pages"
  @tests.reset_dir(root)
  @lib.init_site(root)
  let opts = @lib.make_options(root, None, None, false, false, true)
  let ok = @tests.within(60, async fn() {
    @lib.pages_command(opts, None, false)
  })
  inspect(ok, content="true")
  // The scaffold has five Markdown pages; AGENTS.md is not a page.
  let explained = @tests.within(60, async fn() {
    @lib.pages_command(opts, Some("AGENTS.md"), false)
  })
  inspect(explained, content="true")
}

///|
async test "snapshot and diff detect a one-file change" {
  let root = "_build/agent-snapshot"
  @tests.reset_dir(root)
  @lib.init_site(root)
  let opts = @lib.make_options(root, None, None, false, false, true)
  @tests.within(90, async fn() { @lib.build_command(opts, json=true) })
  let baseline = "_build/agent-snapshot-base.json"
  @tests.within(60, async fn() {
    @lib.snapshot_command(opts, Some(baseline), false)
  })
  |> ignore
  let same = @tests.within(60, async fn() {
    @lib.diff_command(opts, Some(baseline), false)
  })
  inspect(same, content="true")
  @tests.write_file(
    "\{root}/content/index.md",
    "---\ntitle: Home\nlayout: base\n---\n# Changed\n",
  )
  @tests.within(90, async fn() { @lib.build_command(opts, json=true) })
  let changed = @tests.within(60, async fn() {
    @lib.diff_command(opts, Some(baseline), false)
  })
  inspect(changed, content="false")
}
