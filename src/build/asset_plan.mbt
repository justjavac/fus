// Asset fingerprinting. Only CSS and JavaScript are renamed: those are the
// files a page references directly, so rewriting the rendered HTML is enough.
// Images and fonts keep their names because CSS `url(...)` references are not
// rewritten here.

///|
priv struct AssetPlan {
  targets : Map[String, String]
  images : Map[String, ImageSize]
}

///|
fn fingerprint_ext(rel : StringView) -> Bool {
  let ext = @core.extname(rel).to_lower()
  ext == ".css" || ext == ".js"
}

///|
fn fingerprinted_name(rel : String, digest : String) -> String {
  if !fingerprint_ext(rel) {
    return rel
  }
  let ext = @core.extname(rel)
  "\{@core.strip_ext(rel)}.\{digest}\{ext}"
}

///|
/// Build the original -> output asset map before pages render, so HTML can be
/// rewritten without a second pass over the output directory.
async fn plan_assets(
  files : Array[(String, String)],
  embedded : Array[(String, String)],
  bundles : Array[BundleOutput],
  cfg : @config.Config,
) -> AssetPlan {
  let selected : Map[String, String] = Map([])
  for (root, rel) in files {
    // A site asset replaces a same-named theme asset; the later entry wins.
    selected.set(rel, root)
  }
  let embedded_only : Map[String, String] = Map([])
  for (rel, text) in embedded {
    if !selected.contains(rel) {
      embedded_only.set(rel, text)
    }
  }
  let targets : Map[String, String] = Map([])
  let images : Map[String, ImageSize] = Map([])
  // The digest names the file, so it has to describe the bytes that will be
  // written. With `minify` on, that is the shrunk text, not the source.
  let shrink = cfg.generate.contains("minify")
  for rel, root in selected {
    let source = @core.join_path(root, rel)
    let needs_bytes = cfg.asset_hash ||
      (cfg.image_dimensions && is_image_name(rel)) ||
      (shrink && minify_kind(rel) != 0)
    let read = if needs_bytes {
      @fs.read_binary(source) catch {
        _ => b""
      }
    } else {
      b""
    }
    let bytes = if shrink && minify_kind(rel) != 0 {
      minify_asset_bytes(rel, read)
    } else {
      read
    }
    let digest = if cfg.asset_hash { bytes_hash(bytes) } else { "" }
    targets.set(
      rel,
      if digest == "" {
        rel
      } else {
        fingerprinted_name(rel, digest)
      },
    )
    if cfg.image_dimensions && is_image_name(rel) {
      match image_size(bytes) {
        Some((width, height)) => images.set(rel, ImageSize::{ width, height, })
        None => ()
      }
    }
  }
  for rel, text in embedded_only {
    let digest = if cfg.asset_hash {
      @core.hash(if shrink { minify_asset_text(rel, text) } else { text })
    } else {
      ""
    }
    targets.set(
      rel,
      if digest == "" {
        rel
      } else {
        fingerprinted_name(rel, digest)
      },
    )
  }
  // A bundle is planned like an asset: its output name is what the HTML has to
  // reference before the page renders, so a fingerprinted bundle is renamed
  // here and rewritten into pages by `rewrite_asset_urls`.
  for bundle in bundles {
    targets.set(
      bundle.output,
      bundle_target(cfg, bundle.output, bundle.content),
    )
  }
  AssetPlan::{ targets, images, }
}

///|
/// How many assets the build plans to have in the output. Site files, theme
/// files and the built-in stylesheet are already resolved into one target per
/// path, so an override counts once — the same number `check` reports.
fn AssetPlan::count(self : AssetPlan) -> Int32 {
  let mut total = 0
  for _rel, _target in self.targets {
    total = total + 1
  }
  total
}

///|
fn AssetPlan::image_entries(self : AssetPlan) -> Array[(String, ImageSize)] {
  let result : Array[(String, ImageSize)] = []
  for rel, size in self.images {
    result.push((rel, size))
  }
  result.sort_by(fn(a, b) {
    let (left, _) = a
    let (right, _) = b
    @core.compare_lex(left, right)
  })
  result
}

///|
/// Rewrite root-relative CSS/JS links in a rendered page. `assetBase` prefixes
/// (`/sub/style.css`) still contain `/style.css`, so one replacement covers both
/// absolute and base-prefixed URLs.
fn AssetPlan::entries(self : AssetPlan) -> Array[(String, String)] {
  let result : Array[(String, String)] = []
  for rel, target in self.targets {
    result.push((rel, target))
  }
  result.sort_by(fn(a, b) {
    let (left, _) = a
    let (right, _) = b
    let by_len = right.length() - left.length()
    if by_len != 0 {
      by_len
    } else {
      @core.compare_lex(left, right)
    }
  })
  result
}

///|
fn rewrite_asset_urls(text : String, plan : AssetPlan) -> String {
  let mut result = text
  for (rel, target) in plan.entries() {
    if rel == target {
      continue
    }
    result = result.replace_all(old="/\{rel}", new="/\{target}")
  }
  result
}
