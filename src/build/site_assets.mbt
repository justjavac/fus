// Static asset copying and content hashing.

// Copy static assets, returning `(copied, skipped, written)`.

///|
async fn copy_assets(
  assets : Array[(String, String)],
  output_root : String,
  cached_files : Json,
  new_files : Map[String, Json],
  cache_valid : Bool,
  targets : Map[String, String],
  shrink : Bool,
) -> (Int32, Int32, Int32) {
  // A site asset replaces a same-named theme asset. Resolve that before
  // checking the cache; otherwise the theme copy can be written first and the
  // site copy skipped as "cached", leaving the theme version in the output.
  let selected : Map[String, String] = Map([])
  for (asset_root, rel) in assets {
    selected.set(rel, asset_root)
  }
  let mut count = 0
  let mut skipped = 0
  let mut writes = 0
  for rel, asset_root in selected {
    let source = @core.join_path(asset_root, rel)
    // A fingerprinted asset is written under its hashed name, so stale-output
    // cleanup removes the previous hash after a change.
    let target_rel = match targets.get(rel) {
      Some(mapped) => mapped
      None => rel
    }
    let target = @core.join_path(output_root, target_rel)
    // Hash the file's bytes, not its mtime. `touch` changes mtime without
    // changing content, which used to invalidate the asset and force a re-read
    // on every watcher event. A content hash is stable across checkouts and
    // editor save patterns, so only a real change costs work.
    let read = @fs.read_binary(source) catch { _ => continue }
    // Minify before hashing: both the manifest key and the fingerprinted name
    // describe the bytes that land on disk, not the bytes read from `static/`.
    let content = if shrink {
      minify_asset_bytes(target_rel, read)
    } else {
      read
    }
    let asset_hash = "asset:\{target_rel}:\{bytes_hash(content)}"
    new_files.set(target_rel, @core.jstr(asset_hash))
    let cached = match @core.get(cached_files, target_rel) {
      Json::String(s) => s
      _ => ""
    }
    if cache_valid && cached == asset_hash && @fs.exists(target) {
      skipped += 1
      continue
    }
    let old = if @fs.exists(target) {
      @fs.read_binary(target) catch {
        _ => b""
      }
    } else {
      b""
    }
    if old != content {
      @core.ensure_dir(@core.dirname(target)) |> ignore
      @fs.write_binary(target, content)
      writes += 1
    }
    count += 1
  }
  (count, skipped, writes)
}

// Write assets that live in the binary rather than on disk. The manifest key is
// derived from the contents, so editing the built-in stylesheet invalidates it.

///|
async fn write_embedded_assets(
  files : Array[(String, String)],
  output_root : String,
  cached_files : Json,
  new_files : Map[String, Json],
  cache_valid : Bool,
  targets : Map[String, String],
  shrink : Bool,
) -> (Int32, Int32, Int32) {
  let mut count = 0
  let mut skipped = 0
  let mut writes = 0
  for (rel, source_text) in files {
    let target_rel = match targets.get(rel) {
      Some(mapped) => mapped
      None => rel
    }
    // A site file of the same name was copied already and owns the manifest
    // entry; writing the built-in copy would overwrite it.
    let claimed = match new_files.get(target_rel) {
      Some(_) => true
      None => false
    }
    if claimed {
      continue
    }
    // The built-in theme ships one stylesheet; with `minify` on it is written
    // shrunk, so the digest has to describe the shrunk text too.
    let text = if shrink {
      minify_asset_text(target_rel, source_text)
    } else {
      source_text
    }
    let digest = @core.hash("builtin:\{target_rel}:\{text}")
    new_files.set(target_rel, @core.jstr(digest))
    let cached = match @core.get(cached_files, target_rel) {
      Json::String(s) => s
      _ => ""
    }
    let target = @core.join_path(output_root, target_rel)
    if cache_valid && cached == digest && @fs.exists(target) {
      skipped += 1
      continue
    }
    if @core.write_if_changed(target, text) {
      writes += 1
    }
    count += 1
  }
  (count, skipped, writes)
}

// Write one planned bundle, returning `(written, skipped, actual writes)`.
//
// The manifest key covers the bundle's bytes: editing any input changes the
// key and rewrites the file, and removing a bundle from the configuration drops
// its key so the stale-output pass deletes the old file.

///|
async fn write_bundles(
  bundles : Array[BundleOutput],
  output_root : String,
  cached_files : Json,
  new_files : Map[String, Json],
  cache_valid : Bool,
  targets : Map[String, String],
) -> (Int32, Int32, Int32) {
  let mut count = 0
  let mut skipped = 0
  let mut writes = 0
  for bundle in bundles {
    let target_rel = match targets.get(bundle.output) {
      Some(mapped) => mapped
      None => bundle.output
    }
    let digest = @core.hash("bundle:\{target_rel}:\{bundle.content}")
    new_files.set(target_rel, @core.jstr(digest))
    let cached = match @core.get(cached_files, target_rel) {
      Json::String(s) => s
      _ => ""
    }
    let target = @core.join_path(output_root, target_rel)
    if cache_valid && cached == digest && @fs.exists(target) {
      skipped += 1
      continue
    }
    if @core.write_if_changed(target, bundle.content) {
      writes += 1
    }
    count += 1
  }
  (count, skipped, writes)
}

// FNV-1a over the raw bytes. Unlike mtime this is stable across touch, editor
// save patterns and fresh checkouts; an asset is only invalidated when its
// content actually changes. 32 bits is ample for a cache key, and `write_if_changed`
// still compares full bytes before writing.
//

///|
/// A short content hash of binary data, used as a cache key for assets.
///
/// The dev server uses it too: a copied asset changes the reload version only
/// when its bytes differ.
pub fn bytes_hash(bytes : Bytes) -> String {
  // 31-bit seed/multiplier keep every intermediate inside Int's signed range.
  let mut hash = 216613626
  for byte in bytes {
    hash = ((hash ^ byte.to_int()) * 16777619) & 0x7FFFFFFF
  }
  "\{hash}"
}
