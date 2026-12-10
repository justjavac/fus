---
name: fus-testing
description: Add, run, or repair tests in the Fus static site generator. Use when choosing a test layer, running one test or package, updating snapshots, writing a regression test for a bug fix, checking test isolation, or reproducing a CI-only failure. Also use for "Fus 测试", "snapshot 更新", "regression test".
license: MIT
metadata:
  author: justjavac
  version: "1.0.0"
---

# Testing Fus

## Choose the right layer

| Layer | Location | Use for |
| --- | --- | --- |
| Black-box facade | `src/api/site_test.mbt` | Public API as an embedder sees it; every new public API needs a doc example or a test here |
| Integration | `src/tests/*_test.mbt` | End-to-end builds, CLI commands, cache, theme eject, generators, server behavior |
| CLI parsing | `src/cli/command_test.mbt` | Argument parsing and help text; keep it in `src/cli` because a test package importing the root executable is deprecated |
| Package unit | `src/<pkg>/*_test.mbt` | Pure functions and package-local behavior |
| Doc examples | `src/*/README.mbt.md`, marked `mbt nocheck` | Human-facing examples only — see the warning below |

Integration fixtures are built under `_build/`; tests must never touch the
repository tree. `src/tests/support.mbt` provides `reset_dir`, `write_file`,
`ensure_dir` and `within(seconds, body)`.

## Run tests

```bash
moon test --target native                                      # whole module
moon test --target native -p justjavac/fus/tests               # one package
moon test --target native src/tests/cache_test.mbt             # one file
moon test --target native -f '*permalink*'                     # name glob
moon test --target native --no-parallelize                     # serial, for isolation bugs
moon test --target native --trace src/tests/<file>_test.mbt    # trace one failing test
```

`moon test --target native -i N <file>` runs one test index and implies
`--include-skipped`; useful when a single integration test hangs. Use
`moon test --outline` to list tests without running them.

Always pair a test run with `moon check --target native --deny-warn` and
`moon fmt --check`; a snapshot can be correct while the module no longer
type-checks.

## Snapshots

Snapshot assertions use `inspect(value, content="...")`, `debug_inspect` and
`json_inspect`. Regenerate with:

```bash
moon test --target native -u <the-file-you-intended-to-change>_test.mbt
git diff -- <the-file-you-intended-to-change>_test.mbt
```

Read the diff. Never update the whole suite just to make a failure disappear,
and never edit a generated `.mbti` to match code.

## Rules

1. Every bug fix needs a regression test that fails before the fix.
2. Every new public API needs a docstring example or a black-box facade test.
3. Isolate paths, ports and environment variables: async tests run in parallel.
   `within` takes **seconds**; `@async.with_timeout` takes milliseconds.
4. Use scratch directories under `_build/`, never `examples/` or the source
   tree. `reset_dir` creates `content`, `_layouts` and `_includes` for you.
5. A `.mbt.md` fence is **not type-checked** by this toolchain. Keep examples as
   `mbt nocheck`; a `.mbt.md` in the main package triggers a warning, which is
   why the root executable uses plain `README.md`.
6. An ejected theme must be tested against the compiled theme
   (`src/tests/eject_test.mbt`), including shell metadata and pagination. Do
   not assert only that files exist.

## CI failures that do not appear locally

CI runs extra smoke jobs beyond `moon test`: scaffold sync, config-format
matrix, Unicode/space paths, ejected-theme rendering and a 400-page
incremental-cache check. Reproduce the relevant one with
[references/ci-parity.md](references/ci-parity.md) before claiming a fix.
