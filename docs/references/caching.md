# Caching and clean

Fus keeps an incremental cache so repeated builds do little work.

## Where the cache lives

```text
my-site/
├── .fus-cache/
│   └── manifest.json
└── _site/
```

The manifest records two input signatures and hashes of generated outputs. It
is written by `build_site` after every build:

- `global` covers inputs every page reads: configuration, layouts, includes,
  `_data` and the theme.
- `aggregate` covers the summaries pages render from each other — titles,
  dates, URLs and tags — but **not** page bodies.

## What is reused

- A page whose own body and data did not change is rendered from cache. Editing
  prose re-renders only that page; editing a title also refreshes the listing
  pages that show it.
- A file whose generated content equals the existing file is not written.
- Static assets are hashed from their bytes, so `touch` or a fresh checkout
  does not invalidate them — only a real content change does.

Anything the manifest lists but the current build did not regenerate is removed:
a deleted page, a renamed permalink, a removed asset, or the output of a
generator that is no longer enabled. Otherwise those files would stay reachable.

The build summary reports both effects:

```text
Built 5 pages, 1 paginated, 1 assets in 26 ms (7 writes, 0 cached)
Built 5 pages, 1 paginated, 1 assets in 9 ms (0 writes, 6 cached)
```

`0 writes, 6 cached` means all pages came from cache and no output file needed
updating. It is the expected result of building twice without edits. `assets`
counts the files the site is supposed to have, not the ones copied this run, so
it does not drop on the second build — `writes` is the per-run number.

## Forcing a rebuild

```bash
fus build --root my-site --force
```

`--force` ignores the cached render results. Output files whose bytes are
unchanged are still not rewritten, because the write check is independent of
the render cache.

## Starting over

```bash
fus clean --root my-site
fus build --root my-site
```

`clean` resolves both paths from the configuration, so a custom `dest` is
removed instead of `_site`. It never deletes `content`,
`_layouts`, `_includes`, `_data` or `static`.

## When to clear manually

| Symptom | Action |
| --- | --- |
| Output looks stale after editing a layout | Rebuild; if still stale, `clean` then build |
| A generator output was removed by hand | Rebuild, or `clean` then build |
| A file was renamed outside the CLI | `clean` then build to drop old outputs |

Do not edit `manifest.json` directly. See [troubleshooting.md](troubleshooting.md)
if a build keeps producing unexpected output.
