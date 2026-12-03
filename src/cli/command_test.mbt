// CLI parsing. Only the pure `parse_command` / `parse_options` functions are
// exercised here: nothing starts a server, writes a file or calls `exit`.

///|
fn command_name(command : @cli.Command) -> String {
  match command {
    @cli.Help(_) => "help"
    @cli.Version => "version"
    @cli.Init(_) => "init"
    @cli.Clean(_, _) => "clean"
    @cli.Serve(_, _) => "serve"
    @cli.Run(_, _) => "run"
    @cli.Check(_) => "check"
    @cli.Build(_) => "build"
    @cli.Unknown(_) => "unknown"
  }
}

///|
test "cli: no arguments builds the current directory" {
  let command = @cli.parse_command(["fus"])
  inspect(command_name(command), content="build")
  match command {
    @cli.Build(opts) => {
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
    @cli.Init(root) => inspect(root, content=".")
    _ => ()
  }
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
      @cli.Clean(_, scope) => scope_name(scope)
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
