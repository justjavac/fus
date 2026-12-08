# Troubleshooting

Start with `check`; it names most problems directly:

```bash
fus check --root my-site
```

Then read the build summary and the items below in order.

## Build stops with `no configuration`

- Every site needs a configuration file at its root: `fus.config.yaml`, or
  `.yml`, `.json`, `.toml`, `.ini`. A missing or empty file is an error, not a
  silent fallback to defaults, so `build`, `check`, `serve` and `run` exit `1`.
- A file that exists but does not parse fails the same way, with
  `cannot parse ...; check indentation and quoting`. This used to be a warning
  while the build quietly used the defaults, so a typo looked like a no-op.
- `fus init .` writes one. If it lives elsewhere, pass `--config path/to/file`.

## The output directory is empty

- Did `build` run with the intended `--root`? Without it, the root is `.`.
- Did `--dest` point somewhere else? Check `dest` in `fus.config.yaml`.
- Did a previous `clean` remove the output? Run `build` again.
- Is there a `content/` directory? `srcDir` defaults to `content`, and with no
  such directory there are no pages. `build` still exits `0` there; `check`
  reports it as an error.

## A page is missing

- Is the file under `srcDir` (default `content`)?
- A site that keeps Markdown next to `fus.config.yaml` needs `srcDir: .`. Without
  it those files are outside the scan root and quietly ignored.
- Does its extension appear in `pageExtensions`?
- Is its path covered by an `ignore` prefix?
- Is it marked `draft: true`? Add `--drafts` to include it.
- Does it have `skipCollection: true`? It is still emitted, but not collected.

## The theme is not what I expect

- A directory beats a built-in theme of the same name. A leftover `themes/fus/`
  — perhaps from an earlier `theme eject` — means the compiled theme is never
  used, and a fix to it changes nothing.
- A site `_layouts/base.jinja` replaces the whole shell, including canonical,
  Open Graph and JSON-LD. Delete it to get the built-in `<head>` back, or keep
  only `_layouts/head.jinja` to add tags to it.
- `theme: none` renders bodies with no shell; `check` warns about pages that
  look unintentionally bare.
- Canonical URLs, `hreflang` and JSON-LD come from `page.seo`, which is empty
  without `site.url`. Set the real origin in the config, not `localhost`.
- To see what the compiled theme actually writes, eject into a scratch
  directory and read the files ([commands.md](commands.md#theme-eject)).

## The output looks stale

- Rebuild once; the second build should report cached pages, not stale ones.
- If a layout changed, check that the layout file is under `layouts` and that
  its name matches `layout:` in front matter.
- If a file was renamed manually, run `clean` then `build` to remove the old
  output path.
- Use `--force` to bypass cached renders; use `clean` to also drop the manifest.

## Template values are empty

- Front matter is merged into `page.*`; site metadata is under `site.*`.
- Full configuration is under `config.*`; data files are under `data.*`
  ([configuration.md](configuration.md)).
- `get_path` returns null for any missing segment, so a single wrong key shows
  up as an empty value rather than an error.
- Use `{{ page | json }}` to inspect the values available on a page.

## A build warns about template errors

`build` reports `template errors in N page(s)` when a template failed to
compile or render. Those pages are still written, but they carry a visible
`<!-- template error: … -->` or `<!-- liquid error: … -->` comment where the
template should have rendered — check the named files before publishing.

A common cause is a documentation page that shows template syntax inside
inline code, such as `` `{% include "menu.jinja" %}` ``. Fus expands templates
**before** converting Markdown, so the example is executed as a real include.
Wrap such examples in `{% raw %} … {% endraw %}` or a fenced code block.
`fus check` intentionally ignores examples inside code spans, so it can report
no issues while the build still detects the real render failure.

## Escaped HTML appears in the output

Template output is escaped by default. To emit trusted markup use
`{{ value | safe }}`; the `markdown` filter also marks its own output as
trusted. Only do this for content you control.

Markdown itself is not escaped: raw HTML in a page is copied to the output, so
do not publish Markdown you have not read ([formats.md](formats.md)).

## Pagination is not generated

- The archive page needs `paginate: N` with `N > 0`.
- It reads from `collectionSrc`, which defaults to `all`.
- Pages to paginate must not themselves have `paginate` or `skipCollection`.
- Generated pages are written to `<archive url>/page/2/`, etc.

See [collections.md](collections.md).

## `check` reports errors

| Message | Fix |
| --- | --- |
| `cannot parse fus.config.yaml` | Fix YAML indentation (or TOML/INI syntax); the format follows the extension |
| `front matter opens but never closes` | Add the closing `---` line |
| `layout "x" not found` | Create the layout under `layouts`, or fix the `layout:` value |
| `output ... collides with ...` | Give one page a different `permalink` or `slug` |
| `layout "a" is in a cycle through "b"` | Remove one `layout:` parent |
| `includes missing "x"` | Create `_includes/x.jinja`, or fix the include name |

Warnings (missing titles, drafts, unknown generators, the deprecated
`plugins` key) do not fail the command.

## A generated file is missing

| Message | Fix |
| --- | --- |
| `generator output skipped: the site already writes robots.txt` | The site publishes that path itself, from `static/` or a non-page file under `srcDir`, and the site's copy wins. Rename the site file, or turn that generator off under `generate` |
| `sitemap.xml, feed.xml not written: they need site.url` | Set `site.url`; the sitemap and both feeds are built from absolute links |
| `template "sitemap" has no effect: turn "sitemap" on under `generate`` | `generate` turns off the generator that would use this override; switch it on, or delete the template |
| no message, but no `feed.xml` | Every page is an `index` file, so the feed has no articles; `minify` is opt-in and writes nothing new |

`fus check` reports the first three before anything is written, so a site can
catch them in CI. The default set does not warn about a missing `site.url`: a
site with no public URL is not broken.

## Checking the toolchain

```bash
moon check --target native
moon test  --target native
```

`FUS_DEBUG=1` prints each build stage with its duration, which helps locate the step that fails or slows the build.

## Still unexplained

Read [overview.md](overview.md) for the pipeline, then inspect the package that
owns the stage: `src/formats` for parsing, `src/engine` for templates,
`src/content` for the body pipeline, `src/build` for scanning, collections and
writing. Public APIs carry detailed `///` documentation and can be browsed with
`moon doc --serve`.
