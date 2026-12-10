# Local verification and CI parity

Run every command from the module root. The first block is the contributor
definition of done; the rest reproduces the gates in `.github/workflows/ci.yml`
that CI runs beyond it. Run the extra gates that your change can affect.

## Fast loop

```bash
moon fmt --check
moon check --target native --deny-warn
moon test --target native
moon build --target native --release
moon run src -- check --root examples/sample
moon run src -- build --root examples/sample
moon run src -- build --root examples/sample   # 0 writes, N cached
```

`moon fmt` writes files; CI runs `moon fmt` followed by `git diff --exit-code`.
Run `moon fmt` first when you expect it to change files, then use `--check`.

## Release-binary smoke tests

Use the release binary, not `moon run`, for these. Scratch-only checks use a
temporary directory; the committed examples are built in place because CI
does the same.

```bash
BIN=_build/native/release/build/fus.exe
"$BIN" --version
```

### Every example site

```bash
for root in site examples/sample examples/fresh; do
  "$BIN" check --root "$root"
  "$BIN" build --root "$root"
done
```

Verify at least `site/_site/index.html`,
`site/_site/zh/index.html`, `site/_site/sitemap.xml`, `site/_site/llms.txt`
and `examples/fresh/_site/index.html`.

### Scaffold stays in sync

CI rebuilds the scaffold and compares it with the committed copy before
anything writes into that copy:

```bash
tmp="$(mktemp -d)"
"$BIN" new "$tmp/fresh"
diff -r -x _site -x .fus-cache "$tmp/fresh" examples/fresh
```

A change to the init template must land in `examples/fresh/` in the same
commit.

### Ejected theme parity

Eject into a scratch copy, never into `examples/sample/themes/`:

```bash
tmp="$(mktemp -d)"
cp -r examples/fresh "$tmp/site"
rm -rf "$tmp/site/_site" "$tmp/site/.fus-cache"
"$BIN" theme eject --root "$tmp/site"
"$BIN" build --root "$tmp/site"
grep -q 'application/ld+json' "$tmp/site/_site/index.html"
grep -q 'rel="canonical"' "$tmp/site/_site/index.html"
grep -q 'class="pagination"' "$tmp/site/_site/blog/index.html"
```

### Config format matrix and paths

CI builds a minimal site with `fus.config.yaml`, `.yml`, `.json`, `.toml` and
`.ini`, checking `fus.config.<ext>` discovery with `fus check` and `fus build`
for each. It also builds a site under a path containing spaces and non-ASCII
characters. If the change touches config discovery or path handling, reproduce
both: a format that only parses in a unit test still breaks real sites when
discovery or `--config` resolution misses it.

### Incremental cache at scale

CI creates 400 Markdown pages, builds twice, and asserts the second summary
contains `0 writes` and `cached`, with at least 400 output files. If the change
touches `src/build/site*.mbt` or `src/build/cache.mbt`, reproduce it; a cached
build that writes is a regression.

## Rules for scratch work

- Build fixtures under `mktemp -d` or `_build/`, never inside `examples/`
  source trees.
- `clean` resolves `dest` from config, so use it rather than deleting `_site`
  by hand.
- Do not use `--force` as a substitute for fixing a cache bug; force writes a
  manifest an ordinary build cannot reuse.
