# fus

The command-line entry point: a thin wrapper over `justjavac/fus/build` and
`justjavac/fus/check`.

Import as `justjavac/fus/fus` only if you are reimplementing the CLI; otherwise
use the `fus` binary.

- `parse_command(args)` returns a `Command`: `Help`, `Version`, `Init`, `Clean`,
  `Serve`, `Run`, `Check`, `Build`, or `Unknown`.
- `parse_options(args, base)` applies `--root`, `--config`, `--dest`, `--force`,
  `--drafts`, `--quiet` and `--port`, and returns the exit code for bad input.
- `help(topic?)` prints the command list or one command's usage;
  `print_version()` prints `fus <version>` from `@core.version`.
- Exit codes: `0` on success, `1` on errors, including a failed `check` and an
  unknown command.

`init` writes the sample site documented in the manual: config, layout, include,
data file, Markdown pages and a stylesheet.
