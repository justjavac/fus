# justjavac/fus

The executable, and the module root. `main` calls `@cli.dispatch(@env.args())`
and either exits or hands a `Serve` outcome to `@serve.serve_site`; everything
else lives in a library package.

Being the root package is what makes `moon install justjavac/fus` work: the
installed binary takes the module name. The command table is
`justjavac/fus/cli`, and the facade an embedder imports is
`justjavac/fus/api` (`@api`).

- `main` is the whole file: no parsing, no output, no policy.
- Exit codes: `0` when `dispatch` returns `Done`, `1` on `Fail` (a failed
  `check` or an unknown command).
- `run` and `serve` return `Outcome::Serve(_, options, port)`, which is why
  `main` owns the server call instead of the command table.
