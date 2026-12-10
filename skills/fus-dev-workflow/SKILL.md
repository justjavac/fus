---
name: fus-dev-workflow
description: Contribute to the Fus static site generator source code. Use when implementing a feature or fix in a Fus checkout, deciding which package owns a change, running the contributor verification loop, or preparing a commit. Also use for "开发 Fus", "改 Fus 源码" and "contribution workflow". Not for building a site with Fus; that is the user manual in docs/SKILL.md.
license: MIT
metadata:
  author: justjavac
  version: "1.0.0"
---

# Fus contributor workflow

This skill is for changing **Fus itself**, from a checkout of
`github.com/justjavac/fus`. If the user only wants to build or configure a
site, follow the user manual (`docs/SKILL.md` in the repository) instead.

## Invariants — do not break these

1. **Native only.** `src` and `src/serve` declare `supported_targets = "native"`.
   There is no wasm backend and no `cmd/` tree; `serve` needs native HTTP and
   filesystem APIs.
2. **One executable, many libraries.** The module root `src` holds `main` and
   nothing else. `src/cli` owns the command table, `src/serve` owns the server.
   Every other package is a library with one job.
3. **`@api.*` is the public API.** `src/api/api.mbt` re-exports subpackages with
   `pub using`; embedders import `justjavac/fus/api` only. A subpackage never
   imports the facade.

## Change loop

1. **Classify the change**: CLI, config key, theme, page discovery, cache,
   generator, Markdown, engine, check, server, or docs. Use
   [references/change-map.md](references/change-map.md) to pick the owning
   file(s) before editing.
2. **Check the direction of dependencies.** A new helper belongs on the lower
   side of the graph in [references/change-map.md](references/change-map.md).
   Never create an import cycle to reach it — move the helper down.
3. **Implement in one concern per file.** Split by responsibility, not by type.
   `src/build/site.mbt` was already split for growing too large; keep it that
   way.
4. **Add the matching test and docs in the same change**: regression test for
   every bug fix, doc example or black-box test for every new public API. A
   config key or generator also needs the user-facing config tables and the
   per-package README when the surface changes.
5. **Verify with the commands below.** Do not report done on a partial run.

## Commands (from the module root)

| Task | Command |
| --- | --- |
| Type-check + regenerate `.mbti` | `moon check --target native --deny-warn` |
| Tests | `moon test --target native` |
| Format / verify | `moon fmt` / `moon fmt --check` |
| Release binary | `moon build --target native --release` → `_build/native/release/build/fus.exe` |
| Run a CLI command from source | `moon run src -- check --root examples/sample` |
| Packaging sanity | `moon package --list` |
| Stage timings | `FUS_DEBUG=1 moon run src -- build --root examples/sample` |

`parse_command` takes `argv` with the program name at index 0. Tests and
embedders pass `["fus", "check"]`, not `["check"]`. `init` and `new` are
aliases; `run` and `serve` share one pipeline.

`dispatch` returns `Outcome { Done; Fail; Serve(String, BuildOptions, Int32) }`.
`main` turns that into an exit code or a server. Adding a command must not
touch `src/main.mbt`.

## Definition of done

1. `moon check --target native --deny-warn` — 0 errors, 0 warnings.
2. `moon test --target native` — all tests pass.
3. `moon fmt --check` — clean.
4. `moon run src -- check --root examples/sample` — 0 errors.
5. `moon run src -- build --root examples/sample` — builds; a second unchanged
   build reports `0 writes, N cached`.
6. Docs updated, relative links (including anchors) valid, and the
   `pkg.generated.mbti` diff reviewed as the public-API signal. Never hand-edit
   a generated `.mbti`.
7. `README.md`, `README.mbt.md`, `docs/i18n/README.*.md` and `docs/references/`
   still describe reality.

CI runs more than the seven steps above. Before handoff, reproduce the parts
your change can affect using [references/verify.md](references/verify.md).

## Conventions that are easy to break

- Separate top-level items with `///|`. Public API gets a `///` doc comment
  saying what it does and returns; internal helpers get at most two `//` lines.
- Prefer returning data over printing. Only `src/main.mbt` reaches stdout,
  through `cli`.
- Declare `raise` and let errors propagate, or handle them where the
  user-facing decision is made. No `try!` in library code.
- Context values are `Json`, built with `jobj` / `jarr` / `jstr`. `@core.set`
  returns a **copy**; use it when merging into a context so that
  `ctx.site = ctx` cannot create a cycle. Direct `map.set` does not copy.
- `moon fmt` is package-scoped, and `moon fmt --check` fails on cosmetic issues
  such as a blank line between a leading comment and `///|`.

Language-level traps already hit here: `String::replace` changes only the
first match (use `replace_all`); a `Json` map returned by `get` is live, so
inserting a tree into itself needs `@core.set` copies; `@env.now()` and
`@async.with_timeout` are milliseconds, while `within` is seconds. The
`fus-debug` skill's `references/pitfalls.md` has the full list if installed.
