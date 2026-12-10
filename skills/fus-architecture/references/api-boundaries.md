# Executable, facade, and libraries

## The executable is the module root

`src/main.mbt` only calls `cli::dispatch` and turns its `Outcome` into an exit
code or a server. `dispatch` returns:

```text
Outcome { Done; Fail; Serve(String, BuildOptions, Int32) }
```

`serve` and `run` need the HTTP server in `src/serve`, so dispatch hands them
back instead of running them. `parse_command` takes `argv` **with the program
name at index 0** (`["fus", "check"]`). Keep argument parsing tests in
`src/cli/command_test.mbt`: a test package importing the root executable is
deprecated, and `moon check` reports that import as unused.

## The facade is `justjavac/fus/api`

Embedders write:

```text
// moon.pkg
import {
  "justjavac/fus/api",
}
```

and call `@api.build_site(opts)` / `@api.check_site(...)`. The facade contains
only `pub using` re-exports; all logic stays in subpackages. Rules:

- A new public symbol must be re-exported in `src/api/api.mbt` with a `///` doc
  comment, plus a doc example or a black-box test in `src/api/site_test.mbt`.
- No subpackage imports `@api`. If two libraries need a helper, put the helper
  in the lower-level package.
- Internal helpers get at most two `//` lines; public functions say what they
  do and what they return.
- Review `pkg.generated.mbti` diffs after `moon check`. It is generated — never
  edit it.

## Data context rules

Context values are `Json`. Build them with `jobj` / `jarr` / `jstr`.
`@core.set` returns a **copy**, which is how `ctx.site = ctx` is made safe.
Direct `map.set` mutates in place and can create a cycle when the tree is
inserted into itself; `stringify` then recurses until the process dies. Mutating
a freshly built tree in place is fine and is what `build_collections` does.

`get_path` splits on `.`; `set_path` splits on `/` (file-style, used for `_data`
keys). Mixing them writes a flat key nobody reads. For incremental tree
building, use the in-place `put_field` helper in `src/build/collections.mbt`.
