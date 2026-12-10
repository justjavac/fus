---
name: fus-upgrade
description: Upgrade Fus toolchain dependencies, bump and cut a Fus release, or migrate a site after a Fus upgrade. Use for MoonBit/dependency upgrades in a Fus checkout, version bumps in moon.mod and src/core/version.mbt, release tags and CI gates, upgrading an installed fus binary, and refreshing an ejected theme. Also use for "Fus 升级", "版本发布", "依赖更新", "theme eject after upgrade".
license: MIT
metadata:
  author: justjavac
  version: "1.0.0"
---

# Upgrading Fus

Ask which of three tracks applies; they are often confused.

1. **Upgrade the checkout's toolchain or Mooncakes dependencies.**
2. **Cut a Fus version bump / release.**
3. **Upgrade a site or embedder that consumes a newer Fus.**

## Track 1 — toolchain and dependencies

```bash
moon version --all
moon update                       # sync the registry index
moon install                      # fetch versions declared in moon.mod
moon check --target native --deny-warn
moon test --target native
moon build --target native --release
```

- Versions live in `moon.mod`; `.mooncakes/`, `.moon-lock` and `moon.lock` are
  ignored local state. Do not commit or hand-edit them as part of an upgrade.
- `moon update` runs in CI on every push. A dependency upgrade that only
  type-checks locally with a stale cache is not verified.
- Keep `preferred_target = "native"` and the `supported_targets = "native"`
  declarations in `src` and `src/serve`. There is no wasm backend and no
  `cmd/` tree.
- Review `pkg.generated.mbti` diffs after `moon check`; a changed public type
  is an API change, not just a dependency refresh.
- If a dependency changes rendering (Markdown, Jinja, Liquid, YAML, TOML),
  review snapshot diffs with `moon test --target native -u` on the affected
  file only, then run `check` + `build` on `site`, `examples/sample` and
  `examples/fresh`. The `fus-dev-workflow` skill has the full CI matrix if it
  is installed.

For exact flags, use `moon --help` / `moon publish --help` rather than memory:
toolchain commands change faster than this skill.

## Track 2 — cut a release

The repository has no generated changelog file. A release commit historically
bumps the version in **nine places** and is tagged `vX.Y.Z`. See
[references/version-bump.md](references/version-bump.md) for the checklist.

```bash
# after editing the version files
git grep -n '<old-version>'        # review every remaining occurrence
moon check --target native --deny-warn
moon test --target native
moon fmt --check
moon build --target native --release
```

Do **not** global-replace the old version: `0.2.0` is also the Liquid dependency
version and appears in unrelated source comments. Then confirm CI's scaffold
and site smoke jobs, commit, and tag `vX.Y.Z` only after CI is green. The CI
workflow uploads the native binary; `.github/workflows/deploy.yml` builds and
deploys the documentation site from `main`.

## Track 3 — upgrade a consumer site or embedder

```bash
moon install justjavac/fus       # new published binary
fus version                      # confirm the version actually in use
fus check --root <site>
fus build --root <site>
```

- **Ejected theme:** a `themes/fus/` directory overrides the compiled theme
  and does not improve with Fus. Eject the new theme into an **empty scratch
  directory** and diff it against the site's copy; bring over only the changes
  you want. `theme eject` is a copy, not a link.
- **API embedder:** import `justjavac/fus/api` only, refresh dependencies with
  `moon update`, and compare against the installed facade's generated
  interface. Do not import a subpackage to reach a helper.
- **Config:** `plugins` is deprecated; generators are toggled under
  `generate`. `fus check` reports the deprecation and unknown generators.
- **Cache:** a new binary changes the compiled theme signature, so pages should
  re-render once. If output still looks stale, use `--force`, then
  `clean` + `build`; never hand-edit `.fus-cache/manifest.json`.
- After upgrading, run the full build twice and confirm the second is
  `0 writes, N cached`.

## Rule for every track

Upgrade is not done when the version string changes. It is done when the
module type-checks with zero warnings, all tests pass, examples build, docs
match reality, and the consumer path (CLI, facade or ejected theme) has been
checked against the new version.
