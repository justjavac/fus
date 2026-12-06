// `ensure_dir` is called from every write path, often from concurrent tasks.
// A check-then-create implementation raced: two tasks both saw a missing
// parent, one mkdir failed, and the build aborted. These tests pin the fix.

///|
async test "ensure_dir: concurrent calls on the same nested tree" {
  let root = "_build/fs-concurrent"
  @fs.remove(root, recursive=true, allow_missing=true) |> ignore
  @async.with_task_group(fn(group) {
    for i = 0; i < 16; i = i + 1 {
      group.spawn_bg(async fn() { @lib.ensure_dir("\{root}/a/b/c/\{i}") })
    }
  })
  for i = 0; i < 16; i = i + 1 {
    inspect(@fs.exists("\{root}/a/b/c/\{i}"), content="true")
  }
}

///|
async test "ensure_dir: an existing file is still an error" {
  let root = "_build/fs-file-conflict"
  @fs.remove(root, recursive=true, allow_missing=true) |> ignore
  @lib.ensure_dir(root)
  @fs.write_text("\{root}/blocker", "not a directory")
  let raised = try {
    @lib.ensure_dir("\{root}/blocker/child")
    false
  } catch {
    _ => true
  }
  inspect(raised, content="true")
}
