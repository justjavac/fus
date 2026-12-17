// The agent-facing surface of the CLI.
//
// These commands share the library pipeline with the human-facing ones: they
// never start a server and they write only their own snapshot file. The rules
// here are deliberately small enough that an agent can read the JSON without a
// schema: one object per command, one reason string per skipped page.

///|
/// Print one compact JSON object on stdout.
pub fn emit_json(value : Json) -> Unit {
  println(value.stringify())
}

///|
/// The common error shape for every JSON command.
pub fn error_json(command : StringView, message : StringView) -> Json {
  @core.jobj([
    ("command", @core.jstr(command)),
    ("ok", @core.jbool(false)),
    ("error", @core.jstr(message)),
  ])
}

///|
/// The managed block written by `fus init` and refreshed by `fus agent-init`.
///
/// The markers are the contract: text outside them is the user's, and text
/// inside them belongs to Fus. Agents find one predictable place to look.
pub fn agents_block() -> String {
  let text =
    #|<!-- BEGIN FUS AGENTS: managed by fus agent-init. Do not edit inside this block. -->
    #|
    #|## Fus and AI agents
    #|
    #|- Verify with the CLI, never with a running server:
    #|  - `fus check --root . --json` — machine-readable findings; exit 1 on errors
    #|  - `fus build --root . --json` — page/asset counts, writes and cached files
    #|  - `fus pages --root . --json` — every source file, its URL and skip reason
    #|  - `fus pages --root . --explain path.md --json` — why one path was skipped
    #|- Compare output before and after a change with `fus snapshot --root . base.json`
    #|  and `fus diff --root . base.json` (exit 1 when anything differs).
    #|- Do not start `fus serve` or `fus run` just to inspect a build.
    #|- Never hand-edit `_site/`, `.fus-cache/` or generated files. Edit sources under
    #|  `content/`, `_layouts/`, `_includes/`, `_data/`, `static/` and `fus.config.yaml`.
    #|- User skill: `npx skills add justjavac/fus --skill fus` (optional).
    #|<!-- END FUS AGENTS -->
  text
}

// Text between an opening marker and the next closing quote, or `""`.

///|
fn quoted_after(text : StringView, marker : String) -> String {
  match @core.find_from(text, marker, 0) {
    None => ""
    Some(at) => {
      let start = at + marker.length()
      match @core.find_from(text, "\"", start) {
        None => ""
        Some(end) => @core.slice(text, start, end)
      }
    }
  }
}

// Text between two literal markers, or `""` when either is missing.

///|
fn between(text : StringView, open : String, close : String) -> String {
  match @core.find_from(text, open, 0) {
    None => ""
    Some(at) => {
      let start = at + open.length()
      match @core.find_from(text, close, start) {
        None => ""
        Some(end) => @core.slice(text, start, end)
      }
    }
  }
}

///|
/// Insert or refresh the managed agent block in a site's AGENTS.md.
///
/// Returns false without writing when a BEGIN marker has no matching END: a
/// half-edited block is a sign to stop, not an invitation to duplicate it.
pub async fn agent_init_command(
  options : @build.BuildOptions,
  json : Bool,
) -> Bool {
  let path = @core.join_path(options.root, "AGENTS.md")
  let old = @core.read_text_or(path, "")
  let begin = "<!-- BEGIN FUS AGENTS"
  let end = "<!-- END FUS AGENTS -->"
  let block = agents_block()
  let existing = match @core.find_from(old, begin, 0) {
    Some(start) =>
      match @core.find_from(old, end, start) {
        Some(at) =>
          Some(
            @core.slice(old, 0, start) +
            block +
            @core.slice(old, at + end.length(), old.length()),
          )
        None => {
          let message = "\{path} has a BEGIN marker but no END marker"
          if json {
            emit_json(error_json("agent-init", message))
          } else {
            println("error: \{message}")
          }
          return false
        }
      }
    None => None
  }
  let updated = match existing {
    Some(text) => text
    None =>
      if old == "" {
        block
      } else if old.has_suffix("\n\n") {
        old + block
      } else if old.has_suffix("\n") {
        old + "\n" + block
      } else {
        old + "\n\n" + block
      }
  }
  let changed = @core.write_if_changed(path, updated)
  if json {
    emit_json(
      @core.jobj([
        ("command", @core.jstr("agent-init")),
        ("ok", @core.jbool(true)),
        ("root", @core.jstr(options.root)),
        ("path", @core.jstr(path)),
        ("changed", @core.jbool(changed)),
      ]),
    )
  } else {
    println(
      if changed {
        "Updated the managed Fus block in \{path}"
      } else {
        "The managed Fus block in \{path} is already current"
      },
    )
  }
  true
}

// Snapshot paths are ordinary CLI paths: relative means relative to the
// current directory, so an agent can pass a temp path without it being
// rewritten under the site root.

///|
fn resolve_file(file : String) -> String {
  @core.normalize_slashes(file)
}

// Why one scanned file is left out of the build, in the order the reasons
// apply. Both `skip` and the reported reason come from this list, so the flag
// cannot disagree with the explanation beside it.

///|
fn page_reasons(
  rel : String,
  is_page : Bool,
  url : String,
  draft : Bool,
  ignore_pattern : (StringView) -> String?,
  prefixes : Array[String],
  drafts : Bool,
) -> Array[String] {
  let reasons : Array[String] = []
  if !is_page {
    reasons.push("not a configured page extension")
  }
  match ignore_pattern(rel) {
    Some(pattern) => reasons.push("matches ignore pattern \"\{pattern}\"")
    None => ()
  }
  for prefix in prefixes {
    if rel == prefix || rel.has_prefix("\{prefix}/") {
      reasons.push("inside excluded directory \{prefix}")
    }
  }
  if is_page {
    if url == "" {
      reasons.push("permalink produced an empty URL")
    }
    if draft && !drafts {
      reasons.push("draft excluded without --drafts")
    }
  }
  reasons
}

///|
/// Every file under `srcDir` as Fus classifies it. `--explain` narrows the
/// result to one source path and adds the configuration that led to the
/// decision.
pub async fn pages_command(
  options : @build.BuildOptions,
  explain : String?,
  json : Bool,
) -> Bool {
  match config_error(options) {
    Some(message) => {
      if json {
        emit_json(error_json("pages", message))
      } else {
        println("error: \{message}")
      }
      return false
    }
    None => ()
  }
  let cfg = @config.load_config(
    options.root,
    options.config,
    options.dest,
    options.force,
  )
  let source = cfg.source_path()
  let prefixes = @build.content_prefixes(cfg)
  let formats = @formats.FormatRegistry::builtin()
  let entries : Array[Json] = []
  let wanted = match explain {
    Some(path) => @core.normalize_slashes(path)
    None => ""
  }
  let found = Ref(false)
  for rel in @core.collect_files(source, fn(_) { false }) {
    if wanted != "" && @core.normalize_slashes(rel) != wanted {
      continue
    }
    found.val = true
    let text = @core.read_text_or(@core.join_path(source, rel), "")
    let (front, _) = @formats.split_front_matter_with(text, formats)
    let is_page = @build.is_page_file(rel, cfg)
    let url = @build.page_url(cfg, front, rel)
    let draft = @build.bool_field(front, "draft")
    let (lang, _) = @build.split_language(rel, cfg)
    let reasons = page_reasons(
      rel,
      is_page,
      url,
      draft,
      fn(rel) { cfg.ignore_pattern(rel) },
      prefixes,
      options.drafts,
    )
    let skipped = !reasons.is_empty()
    let reason = if reasons.is_empty() { "included" } else { reasons[0] }
    let no_ext = @core.strip_ext(rel)
    entries.push(
      @core.jobj([
        ("src", @core.jstr(rel)),
        ("path", @core.jstr(@core.join_path(source, rel))),
        (
          "dest",
          @core.jstr(if url == "" { "" } else { @build.url_to_dest(url) }),
        ),
        ("url", @core.jstr(url)),
        ("lang", @core.jstr(lang)),
        (
          "collection",
          @core.jstr(
            @build.str_field(front, "collection", @core.dirname(no_ext)),
          ),
        ),
        ("page", @core.jbool(is_page)),
        ("skip", @core.jbool(skipped)),
        ("reason", @core.jstr(reason)),
        ("reasons", @core.jarr(reasons.map(fn(item) { @core.jstr(item) }))),
      ]),
    )
  }
  let config = @core.jobj([
    ("root", @core.jstr(cfg.root)),
    ("srcDir", @core.jstr(cfg.source)),
    ("sourcePath", @core.jstr(source)),
    (
      "pageExtensions",
      @core.jarr(cfg.page_exts.map(fn(item) { @core.jstr(item) })),
    ),
    ("ignore", @core.jarr(cfg.ignore.map(fn(item) { @core.jstr(item) }))),
    (
      "excludedPrefixes",
      @core.jarr(prefixes.map(fn(item) { @core.jstr(item) })),
    ),
    ("drafts", @core.jbool(options.drafts)),
  ])
  // A path the scanner never sees is a dead end for an agent: saying "scanned 0
  // files" and exiting 0 looks like a clean answer. Report it as an error, and
  // name the two mistakes that cause it — a path outside srcDir, or one written
  // absolute when the command expects it relative.
  if wanted != "" && !found.val {
    let message = "no file under \{source} matches \"\{wanted}\"; --explain takes a path relative to srcDir"
    if json {
      emit_json(error_json("pages", message))
    } else {
      println("error: \{message}")
    }
    return false
  }
  let result = @core.jobj([
    ("command", @core.jstr("pages")),
    ("ok", @core.jbool(true)),
    ("root", @core.jstr(options.root)),
    ("count", @core.jnum(entries.length().to_double())),
    ("pages", @core.jarr(entries)),
    ("explain", @core.jstr(wanted)),
    ("found", @core.jbool(found.val)),
    ("config", config),
  ])
  if json {
    emit_json(result)
  } else if wanted != "" {
    // One explained path: print the fields an agent would read from the JSON,
    // with every reason instead of the single `reason` the list mode shows.
    let entry = entries[0]
    println(
      "\{@core.as_str(@core.get(entry, "src"))} -> \{@core.as_str(@core.get(entry, "url"))}",
    )
    println("  dest: \{@core.as_str(@core.get(entry, "dest"))}")
    println("  collection: \{@core.as_str(@core.get(entry, "collection"))}")
    let lang = @core.as_str(@core.get(entry, "lang"))
    if lang != "" {
      println("  lang: \{lang}")
    }
    let reasons = @core.as_array(@core.get(entry, "reasons"))
    if reasons.is_empty() {
      println("  reason: included")
    } else {
      for item in reasons {
        println("  reason: \{@core.as_str(item)}")
      }
    }
  } else {
    for entry in entries {
      let src = @core.as_str(@core.get(entry, "src"))
      let url = @core.as_str(@core.get(entry, "url"))
      let reason = @core.as_str(@core.get(entry, "reason"))
      println("\{src} -> \{url} [\{reason}]")
    }
    println("Scanned \{entries.length()} file(s) under \{source}")
  }
  true
}

// Metadata worth comparing when a page changes: a title edit and a broken
// canonical are both visible even when the rendered body is byte-identical.

///|
fn page_meta(text : StringView) -> Json {
  let hrefs : Array[Json] = []
  let marker = "hreflang=\""
  let mut cursor = 0
  while true {
    match @core.find_from(text, marker, cursor) {
      None => break
      Some(at) => {
        let start = at + marker.length()
        match @core.find_from(text, "\"", start) {
          None => break
          Some(end) => {
            hrefs.push(@core.jstr(@core.slice(text, start, end)))
            cursor = end + 1
          }
        }
      }
    }
  }
  let json_ld = @core.find_from(text, "application/ld+json", 0) != None
  let template_error = text.contains("<!-- template error") ||
    text.contains("<!-- liquid error")
  @core.jobj([
    ("title", @core.jstr(between(text, "<title>", "</title>"))),
    ("canonical", @core.jstr(quoted_after(text, "rel=\"canonical\" href=\""))),
    ("hreflang", @core.jarr(hrefs)),
    ("json_ld", @core.jbool(json_ld)),
    ("template_error", @core.jbool(template_error)),
  ])
}

///|
/// Build a snapshot object from the current generated files. Never writes.
async fn snapshot_of(options : @build.BuildOptions) -> Json? {
  match config_error(options) {
    Some(_) => return None
    None => ()
  }
  let cfg = @config.load_config(
    options.root,
    options.config,
    options.dest,
    options.force,
  )
  let output = cfg.output_path()
  if !@fs.exists(output) {
    return None
  }
  let files : Array[Json] = []
  for rel in @core.collect_files(output, fn(_) { false }) {
    let full = @core.join_path(output, rel)
    // Hash the bytes, not a decoded string: images and fonts are not UTF-8,
    // and decoding them lossily made every binary asset hash as empty.
    let hash = @core.hash_bytes(@fs.read_binary(full) catch { _ => b"" })
    let meta = if rel.has_suffix(".html") || rel.has_suffix(".htm") {
      page_meta(@core.read_text_or(full, ""))
    } else {
      @core.jobj([])
    }
    files.push(
      @core.jobj([
        ("path", @core.jstr(rel)),
        ("hash", @core.jstr(hash)),
        ("meta", meta),
      ]),
    )
  }
  Some(
    @core.jobj([
      ("command", @core.jstr("snapshot")),
      ("ok", @core.jbool(true)),
      ("root", @core.jstr(options.root)),
      ("dest", @core.jstr(cfg.dest)),
      ("count", @core.jnum(files.length().to_double())),
      ("files", @core.jarr(files)),
    ]),
  )
}

///|
/// Save or print a snapshot of the generated site.
pub async fn snapshot_command(
  options : @build.BuildOptions,
  file : String?,
  json : Bool,
) -> Bool {
  match snapshot_of(options) {
    None => {
      let message = match config_error(options) {
        Some(problem) => problem
        None => "cannot snapshot the generated output: run `fus build` first"
      }
      if json {
        emit_json(error_json("snapshot", message))
      } else {
        println("error: \{message}")
      }
      return false
    }
    Some(snapshot) => {
      match file {
        Some(name) => {
          let path = resolve_file(name)
          @core.write_if_changed(path, snapshot.stringify(indent=2)) |> ignore
          if json {
            emit_json(
              @core.jobj([
                ("command", @core.jstr("snapshot")),
                ("ok", @core.jbool(true)),
                ("path", @core.jstr(path)),
                ("count", @core.get(snapshot, "count")),
              ]),
            )
          } else {
            println(
              "Wrote snapshot of \{@core.as_str(@core.get(snapshot, "count"))} file(s) to \{path}",
            )
          }
        }
        None =>
          // A snapshot without a file is still JSON: it is the only lossless
          // representation of the hashes and metadata it carries.
          emit_json(snapshot)
      }
      true
    }
  }
}

// Collect `path -> hash` from a snapshot object.

///|
fn file_hashes(snapshot : Json) -> Map[String, String] {
  let result : Map[String, String] = Map([])
  for entry in @core.as_array(@core.get(snapshot, "files")) {
    let path = @core.as_str(@core.get(entry, "path"))
    if path != "" {
      result.set(path, @core.as_str(@core.get(entry, "hash")))
    }
  }
  result
}

///|
/// Compare the generated site with a saved snapshot. Exits 1 when anything
/// changed, so the command is usable as a CI gate as well as a review aid.
pub async fn diff_command(
  options : @build.BuildOptions,
  baseline : String?,
  json : Bool,
) -> Bool {
  let name = match baseline {
    Some(path) => path
    None => ".fus-snapshot.json"
  }
  let path = resolve_file(name)
  let text = @core.trim(@core.read_text_or(path, ""))
  if text == "" {
    let message = "no baseline snapshot at \{path}; run `fus snapshot --root \{options.root} \{name}` first"
    if json {
      emit_json(error_json("diff", message))
    } else {
      println("error: \{message}")
    }
    return false
  }
  let current = match snapshot_of(options) {
    Some(value) => value
    None => {
      let message = match config_error(options) {
        Some(problem) => problem
        None =>
          "cannot read the generated output; run `fus build --root \{options.root}` first"
      }
      if json {
        emit_json(error_json("diff", message))
      } else {
        println("error: \{message}")
      }
      return false
    }
  }
  let before = file_hashes(@formats.parse_json(text))
  let after = file_hashes(current)
  let added : Array[Json] = []
  let removed : Array[Json] = []
  let changed : Array[Json] = []
  for path, hash in after {
    match before.get(path) {
      None =>
        added.push(
          @core.jobj([("path", @core.jstr(path)), ("hash", @core.jstr(hash))]),
        )
      Some(old) =>
        if old != hash {
          changed.push(
            @core.jobj([
              ("path", @core.jstr(path)),
              ("before", @core.jstr(old)),
              ("after", @core.jstr(hash)),
            ]),
          )
        }
    }
  }
  for path, hash in before {
    if after.get(path) == None {
      removed.push(
        @core.jobj([("path", @core.jstr(path)), ("hash", @core.jstr(hash))]),
      )
    }
  }
  let same = added.is_empty() && removed.is_empty() && changed.is_empty()
  let result = @core.jobj([
    ("command", @core.jstr("diff")),
    ("ok", @core.jbool(same)),
    ("baseline", @core.jstr(path)),
    ("added", @core.jarr(added)),
    ("removed", @core.jarr(removed)),
    ("changed", @core.jarr(changed)),
  ])
  if json {
    emit_json(result)
  } else if same {
    println("Output matches \{path} (\{after.length()} file(s))")
  } else {
    // A person reading the terminal gets one line per file. The JSON above keeps
    // the hashes; here the path is the actionable part.
    let total = added.length() + removed.length() + changed.length()
    println("\{total} file(s) differ from \{path}")
    for entry in removed {
      println("  removed  \{@core.as_str(@core.get(entry, "path"))}")
    }
    for entry in added {
      println("  added    \{@core.as_str(@core.get(entry, "path"))}")
    }
    for entry in changed {
      println("  changed  \{@core.as_str(@core.get(entry, "path"))}")
    }
    println(
      "Run `fus snapshot --root \{options.root} \{name}` to accept this as the new baseline.",
    )
  }
  same
}
