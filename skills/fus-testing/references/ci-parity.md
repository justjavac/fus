# Reproducing CI checks locally

`.github/workflows/ci.yml` runs on Linux, macOS and Windows. The Linux job has
the widest matrix. Run these in a bash shell from the module root with a
release binary; they use temporary directories so the checkout stays clean.

```bash
moon fmt && git diff --exit-code
moon check --target native --deny-warn
moon test --target native
moon build --target native --release
BIN=_build/native/release/build/fus.exe
```

## Scaffold stays in sync

```bash
tmp="$(mktemp -d)"
"$BIN" new "$tmp/fresh"
diff -r -x _site -x .fus-cache "$tmp/fresh" examples/fresh
```

A change to `init_site` must land in `examples/fresh/` in the same commit.

## Site smoke test

```bash
for root in site examples/sample examples/fresh; do
  "$BIN" check --root "$root"
  "$BIN" build --root "$root"
done
test -f site/_site/index.html
test -f site/_site/zh/index.html
test -f site/_site/sitemap.xml
test -f site/_site/llms.txt
```

## Ejected theme parity

```bash
tmp="$(mktemp -d)"
cp -r examples/fresh "$tmp/site"
rm -rf "$tmp/site/_site" "$tmp/site/.fus-cache"
"$BIN" theme eject --root "$tmp/site"
"$BIN" build --root "$tmp/site"
grep -q 'application/ld+json' "$tmp/site/_site/index.html"
grep -q 'rel="canonical"' "$tmp/site/_site/index.html"
grep -q 'class="site-header"' "$tmp/site/_site/blog/hello-fus/index.html"
grep -q '<time datetime="2026-12-01">' "$tmp/site/_site/blog/hello-fus/index.html"
grep -q 'class="pagination"' "$tmp/site/_site/blog/index.html"
```

Never eject into `examples/sample/themes/` or `examples/fresh/themes/`: that
changes what the committed example site builds.

## Config-format matrix

```bash
tmp="$(mktemp -d)"
for ext in yaml yml json toml ini; do
  site="$tmp/site-$ext"
  mkdir -p "$site/content"
  printf '%s\n' '---' 'title: Home' '---' 'home' > "$site/content/index.md"
  case "$ext" in
    yaml|yml) printf 'site:\n  title: Format %s\n' "$ext" > "$site/fus.config.$ext" ;;
    json) printf '{"site":{"title":"Format %s"}}\n' "$ext" > "$site/fus.config.$ext" ;;
    toml) printf '[site]\ntitle = "Format %s"\n' "$ext" > "$site/fus.config.$ext" ;;
    ini) printf '[site]\ntitle=Format %s\n' "$ext" > "$site/fus.config.$ext" ;;
  esac
  "$BIN" check --root "$site"
  "$BIN" build --root "$site" --quiet
  test -f "$site/_site/index.html"
done
```

## Paths with spaces and non-ASCII characters

```bash
tmp="$(mktemp -d)"
site="$tmp/my site 日本語"
mkdir -p "$site/content"
printf '%s\n' '---' 'title: Home' '---' 'home' > "$site/content/index.md"
printf 'site:\n  title: Unicode\n' > "$site/fus.config.yaml"
"$BIN" build --root "$site" --quiet
test -f "$site/_site/index.html"
grep -q 'home' "$site/_site/index.html"
```

## Incremental cache at 400 pages

```bash
tmp="$(mktemp -d)"
site="$tmp/perf"
mkdir -p "$site/content/posts"
printf 'site:\n  title: Perf\n' > "$site/fus.config.yaml"
for i in $(seq 1 400); do
  printf -- '---\ntitle: Post %s\n---\nbody %s\n' "$i" "$i" > "$site/content/posts/post-$i.md"
done
"$BIN" build --root "$site" --quiet
second="$("$BIN" build --root "$site")"
echo "$second" | grep -q '0 writes'
echo "$second" | grep -q 'cached'
test "$(find "$site/_site" -type f | wc -l)" -ge 400
```
