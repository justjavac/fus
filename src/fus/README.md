# fus

The executable. `main` calls `@cli.dispatch(@env.args())` and either exits or
hands a `Serve` outcome to `@serve.serve_site`; everything else lives in a
library package.

Import as `justjavac/fus/fus` only if you are reimplementing the CLI; otherwise
use the `fus` binary. The command table itself is `justjavac/fus/cli`, which is
also re-exported through `@fus`.

- `main` is the whole file: no parsing, no output, no policy.
- Exit codes: `0` when `dispatch` returns `Done`, `1` on `Fail` (a failed
  `check` or an unknown command).
- `run` and `serve` return `Outcome::Serve(_, options, port)`, which is why
  `main` owns the server call instead of the command table.
