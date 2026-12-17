// The command table: parsing, help text, and the dispatch that maps one command
// to an outcome. `src/main.mbt` is only the entrypoint that calls `dispatch`.

///|
/// What `clean` should delete.
///
/// `OutputAndCache` is the default; the narrower scopes exist for CI jobs that
/// want to keep the incremental cache between builds.
#derive(Eq)
pub(all) enum CleanScope {
  OutputOnly
  CacheOnly
  OutputAndCache
}

///|
/// A parsed top-level CLI command.
///
/// `dispatch` turns one of these into an `Outcome`, which is all `main` needs.
pub enum Command {
  Help(String?)
  /// Whether to emit a JSON object instead of the version line.
  Version(Bool)
  /// Directory, whether an existing site may be replaced, and JSON output.
  Init(String, Bool, Bool)
  /// Insert or refresh the managed agent block in a site's AGENTS.md.
  AgentInit(@build.BuildOptions, Bool)
  ThemeEject(@build.BuildOptions, String, Bool)
  Clean(@build.BuildOptions, CleanScope, Bool)
  Serve(@build.BuildOptions, Int32)
  Run(@build.BuildOptions, Int32)
  /// Options, JSON output and whether the in-memory render runs.
  Check(@build.BuildOptions, Bool, Bool)
  Build(@build.BuildOptions, Bool)
  /// Optional `--explain` source path, and JSON output.
  Pages(@build.BuildOptions, String?, Bool)
  /// Optional snapshot file, and JSON output.
  Snapshot(@build.BuildOptions, String?, Bool)
  /// Optional baseline snapshot file, and JSON output.
  Diff(@build.BuildOptions, String?, Bool)
  Unknown(String)
  /// A command whose options were invalid; `dispatch` prints the reason.
  Invalid(String)
}

///|
/// Whether the command reported a failure.
///
/// `main` matches every case because `Serve` needs the HTTP server; an embedder
/// that only wants an exit status asks this instead.
pub fn Outcome::failed(self : Outcome) -> Bool {
  match self {
    Fail => true
    _ => false
  }
}

///|
/// What the executable should do after the shared dispatch has run.
///
/// `serve` and `run` need the HTTP server, which lives in its own package, so
/// `dispatch` hands them back to the caller instead of running them.
pub(all) enum Outcome {
  /// The command finished successfully; exit with status 0.
  Done
  /// The command reported an error; exit with status 1.
  Fail
  /// The command needs the dev server: command name, options and port.
  Serve(String, @build.BuildOptions, Int32)
}

///|
/// Print the command list, or the usage of one command when `topic` is set.
///
/// An unknown topic prints a hint and nothing else; `dispatch` turns that into
/// exit code 1, so a typo in a script is not reported as success.
pub fn help(topic~ : String? = None) -> Unit {
  match topic {
    Some(name) =>
      match command_help(name) {
        Some(text) => println(text)
        None =>
          println(
            "Unknown command: \{name}\n\nRun `fus help` for the command list.",
          )
      }
    None =>
      println(
        "fus - a fast static site generator for MoonBit\n\nUsage:\n  fus <command> [options]\n\nFor agents (no server needed):\n  fus check --root . --json       machine-readable findings; exit 1 on errors\n  fus build --root . --json       build stats; a second run reports cached pages\n  fus pages --root . --json       scanned pages, URLs and skip reasons\n  fus snapshot --root . base.json && fus diff --root . base.json\n  fus agent-init --root .         add/refresh the managed AGENTS.md block\nDo not start serve/run to inspect a build. Never edit _site/ or .fus-cache/.\n\nCommands:\n  build            Build the site into the output directory (default)\n  run              Build, then serve and watch the site\n  serve            Serve the site, rebuilding on change\n  check            Validate config, layouts, includes and permalinks\n  pages            List scanned pages, their URLs and why a page is skipped\n  snapshot         Hash the generated files for later comparison\n  diff             Compare the current output against a saved snapshot\n  init [DIR]       Create a new site skeleton\n  agent-init       Insert or refresh the managed agent block in AGENTS.md\n  theme eject      Write the built-in theme as editable files\n  clean            Remove the output and cache directories\n  help [COMMAND]   Show this help, or the usage of one command\n  version          Print the version\n\nOptions:\n  --root DIR       Site root (default: current directory)\n  --dest DIR       Output directory override\n  --config FILE    Configuration file override\n  --port N         HTTP port for run/serve (default: 8000)\n  --explain PATH   Explain why one source path was included or skipped (pages)\n  --no-render      Skip the in-memory render pass (check)\n  --json           Structured, single-line JSON output on stdout\n  --force          Ignore the incremental cache\n  --drafts         Include pages marked as drafts\n  -q, --quiet      Suppress the build summary\n  -v, --version    Print version\n  -h, --help       Show this help\n\nFormats:\n  config           fus.config.yaml | .yml | .json | .toml | .ini\n  pages            .md .markdown .html .htm .jinja .j2 .liquid\n  templates        .jinja / .j2 use Jinja, .liquid uses Liquid\n  data             _data/*.yaml .yml .json .toml .ini .csv .tsv .md\n\nRun `fus help <command>` for the options of one command.\n",
      )
  }
}

// Usage text for one command, used by `help <command>`. `None` means the topic
// is not a command, which is a failure rather than an empty page.

///|
fn command_help(name : String) -> String? {
  let text = match name {
    "build" =>
      "fus build [--root DIR] [--dest DIR] [--config FILE] [--force] [--drafts] [-q] [--json]\n\nScans content, renders pages, copies assets and writes only changed files.\nWith --json, prints one object with pages, generated, assets, writes, cached,\nelapsed_ms, warnings and template_errors; warnings keep their place in the\narray. The exit status stays 0 even when warnings were found. This is the\ndefault command."
    "run" =>
      "fus run [--root DIR] [--port N] [--force] [--drafts] [-q]\n\nBuilds once, then serves the output and rebuilds whenever a file under the\nsite root changes."
    "serve" =>
      "fus serve [--root DIR] [--port N] [--force] [--drafts]\n\nSame pipeline as `run`; kept for scripts that name the server explicitly."
    "check" =>
      "fus check [--root DIR] [--config FILE] [--drafts] [--no-render] [--json]\n\nValidates the site without writing output: configuration syntax, missing\ncontent/layout directories, unclosed front matter, missing layouts, layout\ncycles, missing includes, duplicate permalinks, unknown generators, drafts, and\ntemplate errors. The last one needs the render pass, which runs the build\npipeline in memory and writes nothing; --no-render skips it for a faster\nstructural check. With --json, prints { ok, errors, warnings, pages, assets,\nissues } with one { level, message } object per finding. Exits 1 when errors\nwere found."
    "pages" =>
      "fus pages [--root DIR] [--config FILE] [--drafts] [--json] [--explain PATH]\n\nLists every file under srcDir as Fus sees it: source path, output path, URL,\nlanguage, collection, skip flag and the first reason a page was skipped. With\n--explain PATH, returns only that path with every matching reason plus the\nconfigured srcDir, page extensions and ignore prefixes."
    "snapshot" =>
      "fus snapshot [--root DIR] [--config FILE] [FILE] [--json]\n\nHashes every generated file and records title, canonical, hreflang, JSON-LD\npresence and template errors for HTML pages. With FILE (relative to the current\ndirectory), writes a snapshot; otherwise prints it. Exit 0 means it worked."
    "diff" =>
      "fus diff [--root DIR] [--config FILE] [BASELINE] [--json]\n\nCompares the current output with a snapshot file in the current directory\n(default .fus-snapshot.json) and reports added, removed and changed paths with\ntheir hashes. Exits 1 when anything differs, 0 when output is identical."
    "agent-init" =>
      "fus agent-init [--root DIR] [--json]\n\nInserts a managed Fus block into a site's AGENTS.md, or refreshes it in place.\nUser-written text outside the BEGIN/END markers is never changed."
    "init" =>
      "fus init [DIR] [--force] [--json]\n\nCreates a complete example site at DIR (default `.'): configuration, one layout\nslot that adds to the built-in theme, an include, a data file, AGENTS.md and\nMarkdown pages with pagination. An existing site is kept unless --force is\npassed; with --force, files are only rewritten when their content differs."
    "clean" =>
      "fus clean [--root DIR] [--dest DIR] [--config FILE] [--cache] [--output] [--json]\n\nRemoves the generated output and the incremental cache. `--output` keeps the\ncache, `--cache` keeps the output. Content sources are never touched; a dest\nthat resolves to the site root or a source directory is refused."
    "theme" =>
      "fus theme eject [DIR] [--root DIR] [--force] [--json]\n\nWrites the built-in theme as files under DIR (default `themes/fus`): the shell,\nthe article layout, the head slot, the header/menu/footer/pagination includes\nand the stylesheet. This is a copy, not a link: Fus keeps improving the compiled\ntheme, and the ejected files do not change with it. After an upgrade, eject into\nan empty directory and diff. An existing non-empty DIR is kept unless --force."
    "help" =>
      "fus help [COMMAND]\n\nWithout an argument, prints the command list."
    "version" =>
      "fus version [--json]\n\nPrints the version line. `-v` and `--version` do the same.\nWith --json, prints { command, ok, version } instead."
    _ => return None
  }
  Some(text)
}

///|
/// Print the tool version line.
pub fn print_version() -> Unit {
  println("fus \{@core.version}")
}

// An option that consumed the next token without a value is an error: silently
// treating `--force` as a directory (or dropping a misspelled flag) made builds
// succeed with settings nobody asked for. `parse_options_result` is the single
// place that decides which tokens are options.

///|
/// Result of parsing global options, with every problem found instead of a
/// best-effort guess. `positionals` holds tokens that are neither an option
/// nor an option value, so subcommands can take them in any order.
pub struct OptionsResult {
  options : @build.BuildOptions
  port : Int32
  positionals : Array[String]
  errors : Array[String]
  json : Bool
  explain : String?
  no_render : Bool
  clean_scope : CleanScope
}

///|
/// Whether a token is one of the global options that takes a value.
fn takes_value(arg : StringView) -> Bool {
  arg == "--root" ||
  arg == "--dest" ||
  arg == "--config" ||
  arg == "--port" ||
  arg == "--explain"
}

///|
/// Whether a token is a recognised flag (value or boolean). `clean` scope
/// flags are accepted everywhere so one option table covers every command.
fn is_option(arg : StringView) -> Bool {
  takes_value(arg) ||
  arg == "--force" ||
  arg == "--drafts" ||
  arg == "--json" ||
  arg == "-q" ||
  arg == "--quiet" ||
  arg == "--output" ||
  arg == "--cache" ||
  arg == "--all" ||
  arg == "--no-render"
}

///|
/// Parse global options after the command name, collecting errors instead of
/// ignoring unknown tokens. Values may appear as `--root X` or `--root=X`.
pub fn parse_options_result(
  args : Array[String],
  options : @build.BuildOptions,
) -> OptionsResult {
  let mut root = options.root
  let mut config = options.config
  let mut dest = options.dest
  let mut force = options.force
  let mut drafts = options.drafts
  let mut quiet = options.quiet
  let mut port = 8000
  let positionals : Array[String] = []
  let errors : Array[String] = []
  let mut json = false
  let mut explain : String? = None
  let mut no_render = false
  let mut output = false
  let mut cache = false
  let mut i = 0
  while i < args.length() {
    let arg = args[i]
    // `--root=X` is equivalent to `--root X`; splitting here keeps the value
    // scan simple and means a missing value is always a real error.
    let mut name : String = arg
    let mut inline : String? = None
    if arg.has_prefix("--") {
      match arg.find("=") {
        Some(at) => {
          name = @core.slice(arg, 0, at)
          inline = Some(@core.slice(arg, at + 1, arg.length()))
        }
        None => ()
      }
    }
    if takes_value(name) {
      let mut raw : String? = inline
      if raw == None && i + 1 < args.length() && !is_option(args[i + 1]) {
        i += 1
        raw = Some(args[i])
      }
      match raw {
        None => errors.push("option \{name} requires a value")
        Some(value) =>
          if value == "" {
            errors.push("option \{name} requires a value")
          } else {
            match name {
              "--root" => root = value
              "--dest" => dest = Some(value)
              "--config" => config = Some(value)
              "--port" =>
                match @core.parse_int(value) {
                  Some(n) if n > 0 && n < 65536 => port = n
                  _ =>
                    errors.push(
                      "invalid --port value \{value}; expected 1-65535",
                    )
                }
              "--explain" => explain = Some(value)
              _ => ()
            }
          }
      }
    } else {
      match name {
        "--force" => force = true
        "--drafts" => drafts = true
        "--json" => json = true
        "-q" | "--quiet" => quiet = true
        "--output" => output = true
        "--cache" => cache = true
        "--all" => {
          output = true
          cache = true
        }
        "--no-render" => no_render = true
        _ =>
          if name.has_prefix("-") {
            errors.push("unknown option \{name}")
          } else {
            positionals.push(arg)
          }
      }
    }
    i += 1
  }
  let clean_scope = if output && !cache {
    OutputOnly
  } else if cache && !output {
    CacheOnly
  } else {
    OutputAndCache
  }
  OptionsResult::{
    options: @build.make_options(root, config, dest, force, drafts, quiet),
    port,
    positionals,
    errors,
    json,
    explain,
    no_render,
    clean_scope,
  }
}

///|
/// Parse global options, returning the effective options and port. Kept as a
/// convenience wrapper for embedders that do not need the strict diagnostics.
pub fn parse_options(
  args : Array[String],
  options : @build.BuildOptions,
) -> (@build.BuildOptions, Int32) {
  let result = parse_options_result(args, options)
  (result.options, result.port)
}

// Pull the tokens after `argv[1]` (or after `argv[2]` for `theme eject`) into
// an array. The parser only sees a command's own arguments, so a positional
// directory can appear before or after a flag without being mistaken for one.

///|
fn tail_args(args : Array[String], from : Int32) -> Array[String] {
  let out : Array[String] = []
  for i = from; i < args.length(); i = i + 1 {
    out.push(args[i])
  }
  out
}

///|
/// Parse the arguments that follow a command into shared options.
fn parse_tail(args : Array[String], from : Int32) -> OptionsResult {
  parse_options_result(tail_args(args, from), @build.default_options())
}

///|
/// Whether a command asked for machine-readable output. `--json` is accepted
/// by every build-like command so an agent never has to parse prose.
fn json_output(args : Array[String]) -> Bool {
  for arg in args {
    if arg == "--json" {
      return true
    }
  }
  false
}

///|
/// Turn a nonempty list of parse errors into the single line `dispatch` prints.
fn invalid(errors : Array[String]) -> Command {
  Invalid(errors.join("; "))
}

///|
/// Print one configuration or command failure in the shape the caller asked
/// for. Human output keeps the existing `error: ` prefix.
fn fail_with(command : StringView, message : StringView, json : Bool) -> Unit {
  if json {
    emit_json(error_json(command, message))
  } else {
    println("error: \{message}")
  }
}

///|
/// Parse `argv` into a command for the caller to execute.
///
/// `argv[0]` is the program name, as in `@env.args()`; the subcommand is
/// `argv[1]`. An argv with no subcommand builds the current directory, so
/// `parse_command(["fus"])` is the same as `parse_command(["fus", "build"])`.
/// Passing subcommand arguments without the program name (`["check"]`) builds
/// instead, because `check` lands in the program-name slot.
///
/// Unknown options and missing values are reported as `Invalid`, never
/// silently ignored. Positional arguments are collected by `parse_options_result`
/// so `fus theme eject --root site my-theme` writes `site/my-theme` rather than
/// swallowing `--root` as the destination.
pub fn parse_command(args : Array[String]) -> Command {
  let command = if args.length() > 1 { args[1] } else { "build" }
  match command {
    "-h" | "--help" | "help" =>
      Help(if args.length() > 2 { Some(args[2]) } else { None })
    "-v" | "--version" | "version" => Version(json_output(args))
    "init" | "new" => {
      let parsed = parse_tail(args, 2)
      if !parsed.errors.is_empty() {
        invalid(parsed.errors)
      } else {
        let dir = if parsed.positionals.length() > 0 {
          parsed.positionals[0]
        } else {
          parsed.options.root
        }
        Init(dir, parsed.options.force, parsed.json)
      }
    }
    "agent-init" => {
      let parsed = parse_tail(args, 2)
      if !parsed.errors.is_empty() {
        invalid(parsed.errors)
      } else {
        AgentInit(parsed.options, parsed.json)
      }
    }
    "pages" | "snapshot" | "diff" => {
      let parsed = parse_tail(args, 2)
      if !parsed.errors.is_empty() {
        invalid(parsed.errors)
      } else {
        let file = if parsed.positionals.length() > 0 {
          Some(parsed.positionals[0])
        } else {
          None
        }
        match command {
          "pages" => Pages(parsed.options, parsed.explain, parsed.json)
          "snapshot" => Snapshot(parsed.options, file, parsed.json)
          _ => Diff(parsed.options, file, parsed.json)
        }
      }
    }
    "clean" => {
      let parsed = parse_tail(args, 2)
      if !parsed.errors.is_empty() {
        invalid(parsed.errors)
      } else {
        Clean(parsed.options, parsed.clean_scope, parsed.json)
      }
    }
    "theme" =>
      if args.length() < 3 {
        Unknown("theme")
      } else if args[2] == "eject" {
        let parsed = parse_tail(args, 3)
        if !parsed.errors.is_empty() {
          invalid(parsed.errors)
        } else {
          let dir = if parsed.positionals.length() > 0 {
            parsed.positionals[0]
          } else {
            "themes/fus"
          }
          ThemeEject(parsed.options, dir, parsed.json)
        }
      } else {
        Unknown("theme \{args[2]}")
      }
    "serve" | "run" | "check" | "build" => {
      let parsed = parse_tail(args, 2)
      if !parsed.errors.is_empty() {
        invalid(parsed.errors)
      } else {
        match command {
          "serve" => Serve(parsed.options, parsed.port)
          "run" => Run(parsed.options, parsed.port)
          "check" => Check(parsed.options, parsed.json, !parsed.no_render)
          _ => Build(parsed.options, parsed.json)
        }
      }
    }
    other => Unknown(other)
  }
}

///|
/// Run one command from the process arguments.
///
/// This is the single place that knows how a command maps to an action, so the
/// `main` only has to start the server when this returns `Serve`.
pub async fn dispatch(args : Array[String]) -> Outcome {
  match parse_command(args) {
    Help(topic) =>
      match topic {
        None => {
          help()
          Done
        }
        Some(name) =>
          match command_help(name) {
            Some(text) => {
              println(text)
              Done
            }
            None => {
              // A typo asked for help that does not exist; scripts check this.
              help(topic~)
              Fail
            }
          }
      }
    Version(json) => {
      if json {
        emit_json(
          @core.jobj([
            ("command", @core.jstr("version")),
            ("ok", @core.jbool(true)),
            ("version", @core.jstr(@core.version)),
          ]),
        )
      } else {
        print_version()
      }
      Done
    }
    Init(root, force, json) =>
      if init_site_with_force(root, force, json~) {
        Done
      } else {
        Fail
      }
    AgentInit(opts, json) =>
      if agent_init_command(opts, json) {
        Done
      } else {
        Fail
      }
    ThemeEject(opts, dir, json) =>
      if eject_theme(opts, dir, json~) {
        Done
      } else {
        Fail
      }
    Clean(opts, scope, json) =>
      if clean_site(opts, scope, json~) {
        Done
      } else {
        Fail
      }
    Build(opts, json) =>
      match config_error(opts) {
        Some(message) => {
          fail_with("build", message, json)
          Fail
        }
        None => {
          build_command(opts, json~)
          Done
        }
      }
    Check(opts, json, render) =>
      match config_error(opts) {
        Some(message) => {
          fail_with("check", message, json)
          Fail
        }
        None => if check_command(opts, json~, render~) { Done } else { Fail }
      }
    Pages(opts, explain, json) =>
      if pages_command(opts, explain, json) {
        Done
      } else {
        Fail
      }
    Snapshot(opts, file, json) =>
      if snapshot_command(opts, file, json) {
        Done
      } else {
        Fail
      }
    Diff(opts, baseline, json) =>
      if diff_command(opts, baseline, json) {
        Done
      } else {
        Fail
      }
    Serve(opts, port) =>
      if require_config(opts) {
        Serve("serve", opts, port)
      } else {
        Fail
      }
    Run(opts, port) =>
      if require_config(opts) {
        Serve("run", opts, port)
      } else {
        Fail
      }
    Unknown(other) => {
      println("Unknown command: \{other}")
      help()
      Fail
    }
    Invalid(reason) => {
      println("error: \{reason}")
      println("Run `fus help` for the command list.")
      Fail
    }
  }
}

///|
/// Scaffold a complete example site at `root`, unless it already looks like a
/// site and the caller did not pass `--force`.
///
/// Returns false without writing anything when the guard fires. Embedders that
/// own their own target directory can call `init_site` directly.
pub async fn init_site_with_force(
  root : String,
  force : Bool,
  json~ : Bool = false,
) -> Bool {
  let (ok, message, written) = init_scaffold(root, force)
  if json {
    if ok {
      emit_json(
        @core.jobj([
          ("command", @core.jstr("init")),
          ("ok", @core.jbool(true)),
          ("root", @core.jstr(root)),
          ("written", @core.jnum(written.to_double())),
        ]),
      )
    } else {
      emit_json(error_json("init", message))
    }
  } else {
    println(message)
  }
  ok
}

///|
/// The shared implementation behind `init` and `init_site`: guard, write, and
/// report the number of files whose content actually changed.
async fn init_scaffold(root : String, force : Bool) -> (Bool, String, Int32) {
  if !force && existing_site(root) {
    return (
      false,
      "Refusing to replace \{root}: it already looks like a Fus site. Pass --force to overwrite, or choose an empty directory.",
      0,
    )
  }
  let written = write_scaffold(root)
  let message = if written == 0 {
    "The site at \{root} is already up to date"
  } else {
    "Created a sample site at \{root}"
  }
  (true, message, written)
}

// Whether `root` already holds a config or a file the scaffold writes. A bare
// README or an unrelated file is not a site, so creating there still works.

///|
async fn existing_site(root : String) -> Bool {
  let configs = [
    "fus.config.yaml", "fus.config.yml", "fus.config.json", "fus.config.toml", "fus.config.ini",
  ]
  for name in configs {
    if @fs.exists(@core.join_path(root, name)) {
      return true
    }
  }
  for (path, _) in scaffold_files() {
    if @fs.exists(@core.join_path(root, path)) {
      return true
    }
  }
  false
}

///|
/// Write the scaffold files into `root`, replacing only files whose content
/// differs. This is idempotent and does not guard an existing site; the CLI
/// calls `init_site_with_force` for that.
pub async fn init_site(root : String) -> Unit {
  write_scaffold(root) |> ignore
  println("Created a sample site at \{root}")
}

///|
/// Every file the scaffold owns, with its contents.
///
/// One table drives both the scaffold writer and the existing-site guard, so a
/// file added here is checked and written together.
fn scaffold_files() -> Array[(String, String)] {
  [
    (
      "fus.config.yaml", "# Every key here is documented at https://fus.justjavac.com/docs/configuration/\nsite:\n  title: My Fus Site\n  description: Built with MoonBit\n  url: http://localhost:8000\n\n# Convention over configuration: pages in content/, layouts in _layouts/,\n# includes in _includes/, data in _data/, assets in static/, and the built-in\n# `fus` theme. Add a key only to point somewhere else.\n#\n# The built-in generators — sitemap, rss, jsonfeed, robots, llms — run by\n# default. `search` and `minify` are off; switch any of them in `generate`:\n#\n# generate:\n#   search: true\n",
    ),
    ("AGENTS.md", agents_block()),
    (
      "_layouts/head.jinja", "{# Extra <head> tags. The built-in theme already wrote canonical, Open Graph,\n   Twitter and JSON-LD; this slot comes after them. #}\n{% if data.site.author %}<meta name=\"author\" content=\"{{ data.site.author }}\">\n{% endif %}\n",
    ),
    (
      "_includes/hello.jinja", "<span>Hello from an include: {{ site.title }}</span>\n",
    ),
    ("_data/site.yaml", "author: Fus User\n"),
    (
      "content/index.md", "---\ntitle: Home\nlayout: base\n---\n# Welcome to Fus\n\nThis page was generated by **Fus**, the MoonBit static site generator.\n\n{% include \"hello\" %}\n\n- Fast native builds\n- Incremental caching\n- Markdown, Jinja templates, data and generators\n",
    ),
    (
      "content/blog/hello-fus.md", "---\ntitle: Hello Fus\nlayout: post\ndate: 2026-12-01\ntags: [moonbit, static-site]\ndescription: A first post built with Fus.\n---\nFus renders Markdown into HTML and applies your layouts automatically.\n\n```moonbit\nfn main {\n  println(\"hello\")\n}\n```\n",
    ),
    (
      "content/blog/second-post.md", "---\ntitle: Second Post\nlayout: post\ndate: 2026-11-20\ntags: [moonbit]\ndescription: Another post.\n---\nCollections, tags and pagination are derived from front matter.\n",
    ),
    (
      "content/blog/third-post.md", "---\ntitle: Third Post\nlayout: post\ndate: 2026-11-10\ntags: [static-site]\n---\nCollections and pagination are derived from front matter.\n",
    ),
    (
      "content/blog/index.md", "---\ntitle: Archive\nlayout: base\npaginate: 2\ncollectionSrc: blog\n---\n# Archive\n\n{% for post in pagination.pages %}\n- [{{ post.title }}]({{ page.root }}{{ post.url }}) — {{ post.date }}\n{% endfor %}\n\nThe theme draws the prev/next links for a paginated page.\n",
    ),
  ]
}

///|
/// Write the scaffold files, replacing only files whose content differs.
async fn write_scaffold(root : String) -> Int32 {
  @core.ensure_dir(root) |> ignore
  let files = scaffold_files()
  let mut written = 0
  for (path, content) in files {
    if @core.write_if_changed(@core.join_path(root, path), content) {
      written += 1
    }
  }
  written
}

///|
/// Write the built-in theme as files under `dir`.
///
/// The copy is never merged into an existing one: a site may have edited these
/// files, and silently replacing them would lose that work. `--force` is for a
/// directory the caller is happy to recreate.
pub async fn eject_theme(
  opts : @build.BuildOptions,
  dir : String,
  json~ : Bool = false,
) -> Bool {
  let target = if @core.is_absolute(dir) {
    @core.normalize_slashes(dir)
  } else {
    @core.join_path(opts.root, dir)
  }
  let files = @theme.ejected()
  let existing = @core.collect_files(target, fn(_) { false })
  if !existing.is_empty() && !opts.force {
    let message = "Refusing to replace \{dir}: it already has \{existing.length()} file(s). Pass --force to overwrite, or eject into an empty directory."
    if json {
      emit_json(error_json("theme eject", message))
    } else {
      println(message)
    }
    return false
  }
  let mut written = 0
  for (path, contents) in files {
    let full = @core.join_path(target, path)
    @core.ensure_dir(@core.dirname(full)) |> ignore
    if @core.write_if_changed(full, contents) {
      written += 1
    }
  }
  if json {
    emit_json(
      @core.jobj([
        ("command", @core.jstr("theme eject")),
        ("ok", @core.jbool(true)),
        ("target", @core.jstr(target)),
        ("files", @core.jnum(files.length().to_double())),
        ("written", @core.jnum(written.to_double())),
      ]),
    )
  } else {
    println("Ejected \{files.length()} files to \{dir} (\{written} written)")
  }
  true
}

///|
/// Remove generated output, the incremental cache, or both.
///
/// Paths come from the loaded configuration, so `--root` alone is enough even
/// when the site writes to a custom `dest`. Content files are never touched.
/// Returns false, without deleting anything, when the output resolves to the
/// site root: `dest: .` or a `..` segment would otherwise erase the sources.
pub async fn clean_site(
  options : @build.BuildOptions,
  scope : CleanScope,
  json~ : Bool = false,
) -> Bool {
  let config_file = @config.resolve_config_path(options.root, options.config)
  // A config file that cannot be parsed would make `load_config` quietly fall
  // back to defaults and clean paths nobody configured. Refuse before touching
  // anything, and do not print a stray warning before the JSON object.
  match config_parse_error(config_file) {
    Some(message) => {
      fail_with("clean", message, json)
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
  let output = cfg.output_path()
  let cache = cfg.cache_path()
  if unsafe_output(cfg, config_file, output) {
    let message = "Refusing to clean \{output}: it resolves to the site root or a source directory. Fix `dest` first."
    if json {
      emit_json(error_json("clean", message))
    } else {
      println(message)
    }
    return false
  }
  let removed : Array[String] = []
  if scope != CacheOnly && @fs.exists(output) {
    @fs.remove(output, recursive=true) |> ignore
    removed.push(output)
  }
  if scope != OutputOnly && @fs.exists(cache) {
    @fs.remove(cache, recursive=true) |> ignore
    removed.push(cache)
  }
  if json {
    let scope_name = match scope {
      OutputOnly => "output"
      CacheOnly => "cache"
      OutputAndCache => "all"
    }
    emit_json(
      @core.jobj([
        ("command", @core.jstr("clean")),
        ("ok", @core.jbool(true)),
        ("scope", @core.jstr(scope_name)),
        ("output", @core.jstr(output)),
        ("cache", @core.jstr(cache)),
        ("removed", @core.jarr(removed.map(fn(path) { @core.jstr(path) }))),
      ]),
    )
  } else if removed.length() == 0 {
    println("Nothing to clean")
  } else {
    println("Removed \{removed.join(", ")}")
  }
  true
}

// Whether deleting `output` would take the site root, a source directory or
// the configuration file with it.
//
// `dest: .` resolves to the root, and `dest: content` resolves to the pages
// themselves: both used to be erased by `fus clean`. Any configured input
// directory is protected, whether it is the output itself or its parent.

///|
fn unsafe_output(
  cfg : @config.Config,
  config_file : String,
  output : String,
) -> Bool {
  let out = match canonical_path(output) {
    None => return true
    Some(path) => path
  }
  if out == "" {
    return true
  }
  // `canonical_path(".")` is `""`, the same value as a relative path anchored
  // at the current directory. Treating `""` as "no root" made every `fus clean`
  // run with the default `--root .` refuse its own `_site`.
  let root = match canonical_path(cfg.root) {
    None => return true
    Some(path) => path
  }
  if covers(out, root) {
    return true
  }
  let sources = [
    cfg.source_path(),
    @core.join_path(cfg.root, cfg.layouts_dir),
    @core.join_path(cfg.root, cfg.includes_dir),
    @core.join_path(cfg.root, cfg.data_dir),
    @core.join_path(cfg.root, cfg.static_dir),
    config_file,
  ]
  for path in sources {
    match canonical_path(path) {
      Some(p) if p != "" && covers(out, p) => return true
      _ => ()
    }
  }
  let theme = cfg.theme_path()
  if theme != "" {
    match canonical_path(theme) {
      Some(p) if p != "" && covers(out, p) => return true
      _ => ()
    }
  }
  false
}

// Whether `parent` names `child` or one of its ancestors after
// canonicalisation. Both are relative to the same base, so they compare as
// strings; `""` is the current directory and only covers itself and paths
// beneath it spelled the same way.

///|
fn covers(parent : String, child : String) -> Bool {
  parent == child || child.has_prefix("\{parent}/")
}

// Collapse `.` segments and reject any `..`, or None when the path climbs out.

///|
fn canonical_path(path : String) -> String? {
  let parts : Array[String] = []
  for part in @core.normalize_slashes(path).split("/") {
    if part == "" || part == "." {
      continue
    }
    if part == ".." {
      return None
    }
    parts.push(part.to_owned())
  }
  Some(parts.join("/"))
}

// A configuration file that exists and cannot be parsed, or `None` when the
// file is absent, empty (already reported where that is an error) or valid.

///|
async fn config_parse_error(path : String) -> String? {
  let text = @core.read_text_or(path, "")
  if @core.trim(text) == "" {
    None
  } else if @formats.parse_ok(text, @formats.format_of_path(path)) {
    None
  } else {
    Some("cannot parse \{path}; check indentation and quoting")
  }
}

///|
/// Whether the site has everything a build needs: a parseable config and a
/// content directory.
///
/// Both are hard requirements. A missing config used to fall back to defaults,
/// and a missing `srcDir` still produced a zero-page build that exited `0` —
/// both read as success to CI while writing nothing useful. `check` reports the
/// same conditions through `Config::source_error`.
async fn config_error(options : @build.BuildOptions) -> String? {
  let path = @config.resolve_config_path(options.root, options.config)
  let text = @core.trim(@core.read_text_or(path, ""))
  if text == "" {
    return Some("no configuration at \{path}; run `fus init` to create one")
  }
  // A config that cannot be parsed used to fall back to the defaults, so a typo
  // quietly changed nothing: the build succeeded against settings nobody wrote.
  match config_parse_error(path) {
    Some(message) => return Some(message)
    None => ()
  }
  let cfg = @config.load_config(
    options.root,
    options.config,
    options.dest,
    options.force,
  )
  match cfg.source_error() {
    Some(message) => Some(message)
    None => None
  }
}

///|
/// Print a human-readable configuration error, if any. Shared by the commands
/// that need a usable site before they can run.
async fn require_config(options : @build.BuildOptions) -> Bool {
  match config_error(options) {
    Some(message) => {
      println("error: \{message}")
      false
    }
    None => true
  }
}

///|
/// Build a site and print the summary unless quiet mode is requested.
pub async fn build_command(
  options : @build.BuildOptions,
  json~ : Bool = false,
) -> Unit {
  let result = @build.build_site(options)
  if json {
    emit_json(
      @core.jobj([
        ("command", @core.jstr("build")),
        ("ok", @core.jbool(true)),
        ("pages", @core.jnum(result.pages.to_double())),
        ("generated", @core.jnum(result.generated.to_double())),
        ("assets", @core.jnum(result.assets.to_double())),
        ("writes", @core.jnum(result.writes.to_double())),
        ("cached", @core.jnum(result.skipped.to_double())),
        ("elapsed_ms", @core.jnum(result.elapsed_ms.to_double())),
        (
          "warnings",
          @core.jarr(result.warnings.map(fn(item) { @core.jstr(item) })),
        ),
        (
          "template_errors",
          @core.jarr(result.template_errors.map(fn(item) { @core.jstr(item) })),
        ),
      ]),
    )
  } else {
    if !options.quiet {
      println(
        "Built \{result.pages} pages, \{result.generated} paginated, \{result.assets} assets in \{result.elapsed_ms} ms (\{result.writes} writes, \{result.skipped} cached)",
      )
    }
    for warning in result.warnings {
      println("warning: \{warning}")
    }
  }
}

///|
/// Validate a site and print every finding.
///
/// Returns true when no errors were found. Warnings do not fail the check, so
/// this suits a CI gate while leaving room for non-fatal notes.
pub async fn check_command(
  options : @build.BuildOptions,
  json~ : Bool = false,
  render~ : Bool = true,
) -> Bool {
  let report = @check.check_site(options, render~)
  if json {
    let issues : Array[Json] = []
    for issue in report.issues {
      issues.push(
        @core.jobj([
          ("level", @core.jstr(issue.level_name())),
          ("message", @core.jstr(issue.message)),
        ]),
      )
    }
    emit_json(
      @core.jobj([
        ("command", @core.jstr("check")),
        ("ok", @core.jbool(report.is_ok())),
        ("errors", @core.jnum(report.errors.to_double())),
        ("warnings", @core.jnum(report.warnings.to_double())),
        ("pages", @core.jnum(report.pages.to_double())),
        ("assets", @core.jnum(report.assets.to_double())),
        ("issues", @core.jarr(issues)),
      ]),
    )
  } else {
    for issue in report.issues {
      println("\{issue.level_name()}: \{issue.message}")
    }
    let summary = "Checked \{report.pages} pages, \{report.assets} assets: \{report.errors} errors, \{report.warnings} warnings"
    println(summary)
  }
  report.is_ok()
}
