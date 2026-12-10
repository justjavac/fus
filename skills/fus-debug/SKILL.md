---
name: fus-debug
description: Diagnose failures and wrong behavior in the Fus static site generator or its source code. Use when a Fus build, check, test, template, cache, generator, theme, dev server, or watcher misbehaves, when output is stale or missing, or when MoonBit compiler diagnostics appear in a Fus checkout. Also use for "Fus 调试", "build 失败", "缓存问题", "template error".
license: MIT
metadata:
  author: justjavac
  version: "1.0.0"
---

# Debugging Fus

First capture the exact command, root, exit code and full output. Reproduce
from the module root with `moon run src -- …` (or the release binary); guessing
from a summary loses the diagnostic.

## Triage order

1. **Compile / test lane.** Run `moon check --target native --deny-warn` and
   `moon test --target native`. Fix the narrowest package first:
   `moon test --target native -p justjavac/fus/tests -f '*name*'`. Language-level traps
   are in [references/pitfalls.md](references/pitfalls.md).
2. **Read-only validation.** Run `moon run src -- check --root <site>`. It
   reports config syntax, missing layouts/includes, layout cycles, duplicate
   permalinks, unclosed front matter and unknown generators without writing.
   Errors exit 1; warnings do not. Do not call a build "fixed" until `check`
   is clean.
3. **Stage timing.** For a slow or hanging build, run
   `FUS_DEBUG=1 moon run src -- build --root <site>`. Map the printed label to
   [references/stage-map.md](references/stage-map.md) before opening files.
4. **Isolate the layer.** Use `--force` to bypass cached renders, `clean` to
   drop the manifest, a scratch copy of the site to avoid touching committed
   examples, and a minimal site when the failure depends on content.
5. **Fix at the source, add a regression test**, then verify: `moon fmt --check`,
   `moon check --target native --deny-warn`, `moon test --target native`, and
   `check` + `build` on `examples/sample`. The `fus-dev-workflow` skill holds
   the full checklist if it is installed.

## Symptom → first move

| Symptom | First move | Likely owner |
| --- | --- | --- |
| `cannot parse fus.config.*` | Check extension and syntax; unknown keys are ignored, not reported | `src/formats`, `src/config` |
| `layout "x" not found` / cycle / missing include | `check` names the file; verify site override vs compiled theme | `src/build/theme.mbt`, `src/check` |
| `template errors in N page(s)` or `<!-- template error: … -->` in output | Inspect the named page; templates expand **before** Markdown, so inline examples execute. Use `{% raw %}` or fences | `src/engine`, `src/tests/engine_test.mbt` |
| Output looks stale, or a renamed page leaves an old file | Build twice; then `--force`, then `clean` + build. Never edit `.fus-cache/manifest.json` | `src/build/site*.mbt`, `src/build/cache.mbt` |
| A page is missing | Check `srcDir`, `pageExtensions`, `ignore`, `draft`, `--drafts` | `src/build/scan.mbt` |
| Collections or tag pages are empty | Check `skipCollection`, the collection source, and `_data` key paths (`set_path` uses `/`, `get_path` uses `.`) | `src/build/collections.mbt`, `taxonomy.mbt` |
| Generator output missing / replaced | `check` reports collisions and missing `site.url`; site-written paths win over generators | `src/build/generate.mbt` |
| Theme change has no effect | Look for a leftover `themes/fus/` from `theme eject`; a directory beats the compiled theme. Also check `_layouts/base.jinja`, which replaces the whole shell | `src/build/theme.mbt` |
| Built-in theme changed but cached pages did not | The `.mtpl` was edited without regenerating `tpl.generated.mbt` and bumping `@theme.signature()` | `src/theme`, `src/tests/theme_test.mbt` |
| `serve` does nothing, or rebuilds too often | Inspect `plan_rebuild` classification: scratch files are ignored, static edits may be copied alone, structural edits force a full build; fingerprinted assets and image dimensions force a full rebuild | `src/serve/watch.mbt` |
| Live reload not firing | Check the version endpoint and that the browser is watching the served output | `src/serve/live_reload.mbt` |
| `fus version` disagrees with `moon.mod` | The version lives in both `moon.mod` and `src/core/version.mbt` | `src/core/version.mbt` |

## Useful isolation commands

```bash
moon run src -- check --root <site>
moon run src -- build --root <site> --force
moon run src -- clean --root <site>          # output + cache
moon run src -- clean --root <site> --output # keep cache
moon run src -- clean --root <site> --cache  # keep output
FUS_DEBUG=1 moon run src -- build --root <site>
moon test --target native -f '*the-area*'
moon test --target native --no-parallelize
```

`clean` resolves `dest` from configuration and refuses a destination that is
the site root or a source directory.

## Do not

- Hand-edit `_site/`, `.fus-cache/`, `pkg.generated.mbti` or
  `tpl.generated.mbt`. They are generated.
- Treat a second build with `0 writes, N cached` as a failure: that is the
  expected cached result.
- Guess a flag or config key. `fus help <command>` and the CLI source are
  authoritative; unknown config keys are silently ignored.
- Eject a theme into `examples/sample/themes/` or `examples/fresh/themes/`;
  that changes what those committed sites build. Use a scratch directory.
