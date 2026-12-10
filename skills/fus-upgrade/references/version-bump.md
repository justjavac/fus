# Version bump checklist

The 0.2.0 release commit touched these files. Use it as the shape of a bump,
then confirm against the current tree with `git grep -n '<old-version>'`.

## Required files

| File | What changes |
| --- | --- |
| `moon.mod` | `version = "X.Y.Z"` for the registry |
| `src/core/version.mbt` | `pub let version : String = "X.Y.Z"` used by the CLI, docs and embedders |
| `docs/references/commands.md` | the printed `fus X.Y.Z` line |
| `docs/references/extending.md` | the example that embeds a version string |
| `docs/references/roadmap.md` | `Recently done (X.Y.Z)` instead of `unreleased` |
| `site/content/en/about.md` | the English version paragraph |
| `site/content/ja/about.md` | Japanese paragraph |
| `site/content/zh-Hant/about.md` | Traditional Chinese paragraph |
| `site/content/zh/about.md` | Simplified Chinese paragraph |

If a more recent release changed which files carry the version, follow the
latest release commit instead of this table:

```bash
git log --oneline --grep='release' -5
git show --stat <release-commit>
```

## What not to replace

`git grep` will also match things that are **not** the Fus version:

- dependency pins in `moon.mod` (for example `moonbit-community/liquid@0.2.0`);
- comments such as "Liquid 0.2.0 has no custom-filter hook" in
  `src/engine/engine.mbt`, `src/engine/liquid_filters.mbt`,
  `src/tests/engine_test.mbt` and `src/engine/README.mbt.md`.

Edit the nine files above explicitly. Do not run a repository-wide find and
replace.

## Tag and verify

```bash
moon check --target native --deny-warn
moon test --target native
moon fmt --check
moon build --target native --release
git grep -n 'X.Y.Z'                 # new value appears in every required file
git grep -n '<old-version>'         # review remaining hits; only unrelated ones
```

Commit as `chore: release X.Y.Z`, then tag `vX.Y.Z` after CI passes. The CI
workflow runs the scaffold diff, all three site smoke builds, theme ejection,
config-format matrix and the 400-page cache check; the deploy workflow rebuilds
the documentation site on `main`.
