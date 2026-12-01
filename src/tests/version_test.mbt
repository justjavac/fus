// The version number lives in `moon.mod` (for the registry) and in
// `src/core/version.mbt` (what the CLI prints and embedders read). A release
// has to bump both, so guard the pair with a test instead of a checklist.

///|
fn manifest_version(text : String) -> String {
  let mut found = ""
  for line in @lib.lines(text) {
    let trimmed = @lib.trim(line)
    if @lib.has_prefix(trimmed, "version") {
      let parts = trimmed.split("\"").collect()
      if parts.length() >= 3 {
        found = parts[1].to_owned()
      }
    }
  }
  found
}

///|
async test "version: moon.mod and the library agree" {
  let text = @fs.read_text("moon.mod")
  let manifest = manifest_version(text)
  assert_true(manifest != "")
  assert_eq(manifest, @lib.version)
}
