// Helpers shared by the integration tests. Kept out of `*_test.mbt` so the
// package has a library target that uses its imports.

///|
/// Remove a scratch directory when it exists, then recreate its skeleton.
pub async fn reset_dir(root : String) -> Unit {
  @fs.remove(root, recursive=true, allow_missing=true) |> ignore
  @lib.ensure_dir(root) |> ignore
  @lib.ensure_dir("\{root}/content") |> ignore
  @lib.ensure_dir("\{root}/_layouts") |> ignore
  @lib.ensure_dir("\{root}/_includes") |> ignore
}

///|
/// Write one scratch file, creating nothing but the file itself.
pub async fn write_file(path : String, text : String) -> Unit {
  @fs.write_text(path, text)
}

///|
/// Run a test body with a deadline so a stalled filesystem call fails the test
/// instead of blocking the suite.
///
/// `@async.with_timeout` counts in milliseconds; this helper takes seconds so
/// a whole site build is never cut off by a deadline meant for a signal call.
pub async fn[T] within(seconds : Int32, body : async () -> T) -> T {
  @async.with_timeout(seconds * 1000, body)
}

///|
/// Create one directory and its parents.
pub async fn ensure_dir(path : String) -> Unit {
  @lib.ensure_dir(path) |> ignore
}
