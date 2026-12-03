# Troubleshooting

Start with `check`; it names most problems directly:

```bash
fus check --root my-site
```

Then read the build summary and the items below in order.

## The output directory is empty

- Did `build` run with the intended `--root`? Without it, the root is `.`.
- Did `--dest` point somewhere else? Check `dest` in `fus.config.yaml`.
- Did a previous `clean` remove the output? Run `build` again.

## A page is missing

- Is the file under `srcDir` (default `.`)?
- Does its extension appear in `pageExtensions`?
- Is its path covered by an `ignore` prefix?
- Is it marked `draft: true`? Add `--drafts` to include it.
- Does it have `skipCollection: true`? It is still emitted, but not collected.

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

Warnings (missing titles, drafts, unknown plugins) do not fail the command.

## Checking the toolchain

```bash
moon check --target native
moon test  --target native
```

`FUS_DEBUG=1` prints each build stage, which helps locate the step that fails.

## Still unexplained

Read [overview.md](overview.md) for the pipeline, then inspect the package that
owns the stage: `src/formats` for parsing, `src/engine` for templates,
`src/content` for the body pipeline, `src/build` for scanning, collections and
writing. Public APIs carry detailed `///` documentation and can be browsed with
`moon doc --serve`.
