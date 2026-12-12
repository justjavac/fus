// Concurrent page writes.
//
// Rendering is CPU-bound and the async runtime is single-threaded and
// cooperative, so rendering pages in parallel tasks would buy nothing. Writing
// is different: a cold build spends most of its wall time waiting for `write`
// calls, and the runtime already runs blocking filesystem work on its IO worker
// pool. Issuing a batch through `@async.all` lets those writes overlap instead
// of paying one round-trip per page.

///|
/// How many files are written at once before waiting for the batch.
///
/// Bounded so a site with thousands of pages does not hold every rendered
/// document in memory at the same time.
let write_batch_size : Int32 = 64

///|
/// Write one batch concurrently and return how many files changed.
async fn write_batch(files : ArrayView[(String, String)]) -> Int32 {
  let jobs : Array[async () -> Bool] = []
  for entry in files {
    let (path, text) = entry
    jobs.push(async fn() { @core.write_if_changed(path, text) })
  }
  let results = @async.all(jobs)
  let mut changed = 0
  for hit in results {
    if hit {
      changed += 1
    }
  }
  changed
}
