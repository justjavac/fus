# cli

The command table behind `fus`: argument parsing, help text and `dispatch`.

Import as `justjavac/fus/cli`.

`parse_command(argv)` maps `argv` to a `Command` (`Build`, `Run`, `Serve`,
`Check`, `Init`, `Clean`, `Help`, `Version`, `Pages`, `Snapshot`, `Diff`,
`AgentInit`, `ThemeEject`, `Unknown`); `argv[0]` is the program name, so
`["fus", "check"]` is a check and `["fus"]` builds the current directory.
`parse_options(args, options)` folds `--root`, `--dest`, `--config`, `--port`,
`--force`, `--drafts` and `-q` into `BuildOptions` plus a port; `parse_command`
rejects unknown options instead of ignoring them.

`dispatch(argv)` runs the command and returns an `Outcome`: `Done`, `Fail`, or
`Serve(name, options, port)` for the two commands that need the HTTP server.
Keeping the table in a library rather than in `main` is what lets tests and
embedders drive the CLI without starting a process.

`init_site(root)` writes the sample site idempotently, while
`init_site_with_force(root, force)` adds the CLI's existing-site guard.
`build_command` and `check_command` print the summaries, and
`clean_site(options, scope)` deletes output and/or cache. All of them are
re-exported by `justjavac/fus`.
