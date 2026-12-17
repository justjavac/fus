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
async test "pages: classifies scaffold files and rejects a missing path" {
  let root = "_build/agent-pages"
  @tests.reset_dir(root)
  @lib.init_site(root)
  let opts = @lib.make_options(root, None, None, false, false, true)
  let ok = @tests.within(60, async fn() {
    @lib.pages_command(opts, None, false)
  })
  inspect(ok, content="true")
  // The scaffold has five Markdown pages; AGENTS.md sits outside `content/`, so
  // a path relative to srcDir finds a page.
  let explained = @tests.within(60, async fn() {
    @lib.pages_command(opts, Some("index.md"), false)
  })
  inspect(explained, content="true")
  // A path that is not scanned is an error, not an empty success: an agent that
  // mistypes a path must not read "Scanned 0 file(s)" as a clean answer.
  let missing = @tests.within(60, async fn() {
    @lib.pages_command(opts, Some("content/nope.md"), false)
  })
  inspect(missing, content="false")
}

///|
/// `pages` reports the `ignore` entry that matched, not just "the ignore list":
/// an agent has to know which line of the config to change.
async test "pages: the reason names the ignore rule that matched" {
  let root = "_build/agent-pages-ignore"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Ignore\nsrcDir: content\nignore: [skip]\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhome\n")
  @tests.ensure_dir("\{root}/content/skip")
  @tests.write_file("\{root}/content/skip/a.md", "---\ntitle: A\n---\na\n")
  let cfg = @tests.within(30, async fn() {
    @lib.load_config(root, None, None, false)
  })
  assert_eq(cfg.ignore_pattern("skip/a.md"), Some("skip"))
  assert_eq(cfg.ignore_pattern("index.md"), None)
  // A trailing slash names the same directory.
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Ignore\nsrcDir: content\nignore: [skip/]\n",
  )
  let slashed = @tests.within(30, async fn() {
    @lib.load_config(root, None, None, false)
  })
  assert_eq(slashed.ignore_pattern("skip/a.md"), Some("skip/"))
  // The list mode uses the same lookup, so the two cannot disagree.
  assert_eq(cfg.is_ignored("skip/a.md"), true)
}

///|
/// `fus help <topic>` is a question, and a topic that is not a command has no
/// answer. Exit code 1 keeps a typo from looking like success in a script.
async test "help: an unknown topic exits 1, a known one exits 0" {
  let missing = @tests.within(30, async fn() {
    @lib.dispatch(["fus", "help", "nope"])
  })
  inspect(missing.failed(), content="true")
  let known = @tests.within(30, async fn() {
    @lib.dispatch(["fus", "help", "check"])
  })
  inspect(known.failed(), content="false")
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
  // Every JSON command carries the common `{ command, ok, ... }` shape.
  let saved = @tests.within(30, async fn() { @fs.read_text(baseline) })
  inspect(saved.contains("\"ok\""), content="true")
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

///|
/// Binary assets are not UTF-8. Hashing them through a lossy text decode gave
/// every image the empty-string hash, so a changed logo compared equal.
async test "snapshot: binary assets hash their bytes" {
  let root = "_build/agent-snapshot-binary"
  @tests.reset_dir(root)
  @tests.write_file(
    "\{root}/fus.config.yaml",
    "site:\n  title: Binary\nsrcDir: content\n",
  )
  @tests.write_file("\{root}/content/index.md", "---\ntitle: Home\n---\nhi\n")
  @tests.within(30, async fn() { @lib.ensure_dir("\{root}/static") })
  let logo = "\{root}/static/logo.png"
  @tests.within(30, async fn() {
    @fs.write_binary(logo, b"\x89PNG\r\n\x1a\n\xff\xfe\x00")
  })
  let opts = @lib.make_options(root, None, None, false, false, true)
  @tests.within(60, async fn() { @lib.build_command(opts, json=true) })
  let baseline = "_build/agent-snapshot-binary.json"
  @tests.within(60, async fn() {
    @lib.snapshot_command(opts, Some(baseline), false)
  })
  |> ignore
  @tests.within(30, async fn() {
    @fs.write_binary(logo, b"\x89PNG\r\n\x1a\n\xff\xff\x00")
  })
  @tests.within(60, async fn() { @lib.build_command(opts, json=true) })
  let changed = @tests.within(60, async fn() {
    @lib.diff_command(opts, Some(baseline), false)
  })
  inspect(changed, content="false")
}
