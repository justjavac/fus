// CLI parsing. Only the pure `parse_command` / `parse_options` functions are
// exercised here: nothing starts a server, writes a file or calls `exit`.

///|
fn command_name(command : @cli.Command) -> String {
  match command {
    @cli.Help(_) => "help"
    @cli.Version(_) => "version"
    @cli.Init(_, _, _) => "init"
    @cli.AgentInit(_, _) => "agent-init"
    @cli.ThemeEject(_, _, _) => "theme eject"
    @cli.Clean(_, _, _) => "clean"
    @cli.Serve(_, _) => "serve"
    @cli.Run(_, _) => "run"
    @cli.Check(_, _, _) => "check"
    @cli.Build(_, _) => "build"
    @cli.Pages(_, _, _) => "pages"
    @cli.Snapshot(_, _, _) => "snapshot"
    @cli.Diff(_, _, _) => "diff"
    @cli.Unknown(_) => "unknown"
    @cli.Invalid(_) => "invalid"
  }
}

///|
test "cli: no arguments builds the current directory" {
  let command = @cli.parse_command(["fus"])
  inspect(command_name(command), content="build")
  match command {
    @cli.Build(opts, _) => {
      inspect(opts.root, content=".")
      inspect(opts.drafts, content="false")
      inspect(opts.force, content="false")
    }
    _ => ()
  }
}

///|
test "cli: init and new are the same command with a default directory" {
  inspect(
    command_name(@cli.parse_command(["fus", "init", "my-site"])),
    content="init",
  )
  inspect(
    command_name(@cli.parse_command(["fus", "new", "my-site"])),
    content="init",
  )
  match @cli.parse_command(["fus", "init"]) {
    @cli.Init(root, force, _) => {
      inspect(root, content=".")
      inspect(force, content="false")
    }
    _ => ()
  }
}

///|
test "cli: theme eject takes an optional directory" {
  inspect(
    command_name(@cli.parse_command(["fus", "theme", "eject"])),
    content="theme eject",
  )
  match @cli.parse_command(["fus", "theme", "eject"]) {
    @cli.ThemeEject(_, dir, _) => inspect(dir, content="themes/fus")
    _ => ()
  }
  match @cli.parse_command(["fus", "theme", "eject", "out"]) {
    @cli.ThemeEject(_, dir, _) => inspect(dir, content="out")
    _ => ()
  }
  inspect(command_name(@cli.parse_command(["fus", "theme"])), content="unknown")
  inspect(
    command_name(@cli.parse_command(["fus", "theme", "other"])),
    content="unknown",
  )
}

///|
test "cli: version and help need no subcommand parser" {
  inspect(
    command_name(@cli.parse_command(["fus", "version"])),
    content="version",
  )
  inspect(command_name(@cli.parse_command(["fus", "-v"])), content="version")
  inspect(
    command_name(@cli.parse_command(["fus", "--version"])),
    content="version",
  )
  inspect(command_name(@cli.parse_command(["fus", "--help"])), content="help")
  match @cli.parse_command(["fus", "help", "check"]) {
    @cli.Help(topic) =>
      match topic {
        Some(name) => inspect(name, content="check")
        None => inspect("missing topic", content="check")
      }
    _ => ()
  }
}

///|
test "cli: an unknown command is reported, not executed" {
  let command = @cli.parse_command(["fus", "serve-all"])
  inspect(command_name(command), content="unknown")
  match command {
    @cli.Unknown(name) => inspect(name, content="serve-all")
    _ => ()
  }
}

///|
test "cli: flags reach the build options and the port" {
  let args = [
    "fus", "build", "--root", "my-site", "--dest", "dist", "--config", "custom.toml",
    "--port", "3000", "--force", "--drafts", "-q",
  ]
  let (opts, port) = @cli.parse_options(args, @build.default_options())
  inspect(opts.root, content="my-site")
  inspect(opts.force, content="true")
  inspect(opts.drafts, content="true")
  inspect(opts.quiet, content="true")
  inspect(port, content="3000")
  match opts.dest {
    Some(dest) => inspect(dest, content="dist")
    None => inspect("missing dest", content="dist")
  }
  match opts.config {
    Some(config) => inspect(config, content="custom.toml")
    None => inspect("missing config", content="custom.toml")
  }
}

///|
fn scope_name(scope : @cli.CleanScope) -> String {
  match scope {
    @cli.OutputOnly => "output"
    @cli.CacheOnly => "cache"
    @cli.OutputAndCache => "all"
  }
}

///|
test "cli: clean reads its scope from --output and --cache" {
  let scope_of = fn(args : Array[String]) -> String {
    match @cli.parse_command(args) {
      @cli.Clean(_, scope, _) => scope_name(scope)
      _ => "not clean"
    }
  }
  inspect(scope_of(["fus", "clean"]), content="all")
  inspect(scope_of(["fus", "clean", "--all"]), content="all")
  inspect(scope_of(["fus", "clean", "--output"]), content="output")
  inspect(scope_of(["fus", "clean", "--cache"]), content="cache")
  inspect(scope_of(["fus", "clean", "--output", "--cache"]), content="all")
}

///|
test "cli: run and serve keep the root and the port for the dev server" {
  let run = @cli.parse_command([
    "fus", "run", "--root", "my-site", "--port", "4000",
  ])
  let serve = @cli.parse_command(["fus", "serve", "--port", "4000"])
  inspect(command_name(run), content="run")
  inspect(command_name(serve), content="serve")
  match run {
    @cli.Run(opts, port) => {
      inspect(opts.root, content="my-site")
      inspect(port, content="4000")
    }
    _ => ()
  }
  match serve {
    @cli.Serve(_, port) => inspect(port, content="4000")
    _ => ()
  }
}

///|
test "cli: an invalid port falls back to the default instead of binding 0" {
  let (_, bad) = @cli.parse_options(
    ["fus", "run", "--port", "abc"],
    @build.default_options(),
  )
  inspect(bad, content="8000")
  let (_, high) = @cli.parse_options(
    ["fus", "run", "--port", "70000"],
    @build.default_options(),
  )
  inspect(high, content="8000")
  let (_, missing) = @cli.parse_options(
    ["fus", "run", "--port"],
    @build.default_options(),
  )
  inspect(missing, content="8000")
  let (_, ok) = @cli.parse_options(
    ["fus", "run", "--port", "65535"],
    @build.default_options(),
  )
  inspect(ok, content="65535")
}

///|
test "cli: unknown options and missing values are errors, not ignored" {
  match @cli.parse_command(["fus", "build", "--forcee"]) {
    @cli.Invalid(reason) => {
      inspect(reason.contains("unknown option"), content="true")
      inspect(reason.contains("--forcee"), content="true")
    }
    other => inspect(command_name(other), content="invalid")
  }
  match @cli.parse_command(["fus", "build", "--root", "--force"]) {
    @cli.Invalid(reason) =>
      inspect(reason.contains("requires a value"), content="true")
    other => inspect(command_name(other), content="invalid")
  }
  match @cli.parse_command(["fus", "run", "--port", "abc"]) {
    @cli.Invalid(reason) =>
      inspect(reason.contains("invalid --port value"), content="true")
    other => inspect(command_name(other), content="invalid")
  }
  // An option with `=` is accepted as a value, and a bare trailing flag is a
  // missing value instead of being swallowed as the directory.
  match @cli.parse_command(["fus", "build", "--root=my-site"]) {
    @cli.Build(opts, _) => inspect(opts.root, content="my-site")
    other => inspect(command_name(other), content="build")
  }
  match @cli.parse_command(["fus", "build", "--config"]) {
    @cli.Invalid(reason) =>
      inspect(reason.contains("requires a value"), content="true")
    other => inspect(command_name(other), content="invalid")
  }
}

///|
test "cli: positional arguments work in any order relative to flags" {
  match
    @cli.parse_command([
      "fus", "theme", "eject", "--root", "site", "my-theme", "--force",
    ]) {
    @cli.ThemeEject(opts, dir, _) => {
      inspect(dir, content="my-theme")
      inspect(opts.root, content="site")
      inspect(opts.force, content="true")
    }
    other => inspect(command_name(other), content="theme eject")
  }
  match @cli.parse_command(["fus", "init", "--root", "my-site"]) {
    @cli.Init(dir, force, _) => {
      inspect(dir, content="my-site")
      inspect(force, content="false")
    }
    other => inspect(command_name(other), content="init")
  }
  match @cli.parse_command(["fus", "init", "--force", "site-a"]) {
    @cli.Init(dir, force, _) => {
      inspect(dir, content="site-a")
      inspect(force, content="true")
    }
    other => inspect(command_name(other), content="init")
  }
}

///|
test "cli: init takes its directory from --root as well as a positional" {
  match @cli.parse_command(["fus", "init", "--root", "my-site"]) {
    @cli.Init(dir, _, _) => inspect(dir, content="my-site")
    _ => inspect("not init", content="my-site")
  }
  // A positional directory still wins, and no argument means the current one.
  match @cli.parse_command(["fus", "init", "site-a", "--root", "site-b"]) {
    @cli.Init(dir, _, _) => inspect(dir, content="site-a")
    _ => inspect("not init", content="site-a")
  }
  match @cli.parse_command(["fus", "init", "--force"]) {
    @cli.Init(dir, force, _) => {
      inspect(dir, content=".")
      inspect(force, content="true")
    }
    _ => inspect("not init", content=".")
  }
}

///|
test "cli: --json is accepted by every command that reports a result" {
  let names = [
    command_name(@cli.parse_command(["fus", "version", "--json"])),
    command_name(@cli.parse_command(["fus", "check", "--json"])),
    command_name(@cli.parse_command(["fus", "build", "--json"])),
    command_name(@cli.parse_command(["fus", "clean", "--json"])),
    command_name(@cli.parse_command(["fus", "init", "site", "--json"])),
    command_name(@cli.parse_command(["fus", "agent-init", "--json"])),
    command_name(@cli.parse_command(["fus", "pages", "--json"])),
    command_name(@cli.parse_command(["fus", "snapshot", "--json"])),
    command_name(@cli.parse_command(["fus", "diff", "--json"])),
    command_name(@cli.parse_command(["fus", "theme", "eject", "--json"])),
  ]
  inspect(
    names.join(", "),
    content="version, check, build, clean, init, agent-init, pages, snapshot, diff, theme eject",
  )
  match @cli.parse_command(["fus", "check", "--json"]) {
    @cli.Check(_, json, _) => inspect(json, content="true")
    _ => inspect("not check", content="true")
  }
  match @cli.parse_command(["fus", "check"]) {
    @cli.Check(_, json, _) => inspect(json, content="false")
    _ => inspect("not check", content="false")
  }
}

///|
test "cli: pages --explain and snapshot/diff take one path" {
  match
    @cli.parse_command(["fus", "pages", "--explain", "content/a.md", "--json"]) {
    @cli.Pages(_, explain, json) => {
      match explain {
        Some(path) => inspect(path, content="content/a.md")
        None => inspect("missing explain", content="content/a.md")
      }
      inspect(json, content="true")
    }
    other => inspect(command_name(other), content="pages")
  }
  match @cli.parse_command(["fus", "pages", "--explain=content/a.md"]) {
    @cli.Pages(_, explain, _) =>
      match explain {
        Some(path) => inspect(path, content="content/a.md")
        None => inspect("missing explain", content="content/a.md")
      }
    other => inspect(command_name(other), content="pages")
  }
  match @cli.parse_command(["fus", "snapshot", "base.json"]) {
    @cli.Snapshot(_, file, _) =>
      match file {
        Some(path) => inspect(path, content="base.json")
        None => inspect("missing file", content="base.json")
      }
    other => inspect(command_name(other), content="snapshot")
  }
  match @cli.parse_command(["fus", "diff", "--root", "site", "base.json"]) {
    @cli.Diff(opts, file, _) => {
      inspect(opts.root, content="site")
      match file {
        Some(path) => inspect(path, content="base.json")
        None => inspect("missing file", content="base.json")
      }
    }
    other => inspect(command_name(other), content="diff")
  }
}

///|
