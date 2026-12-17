# formats

Parsers and front matter. Everything becomes `Json`, so the rest of the pipeline
never sees YAML, TOML, INI, CSV or TSV syntax.

Import as `justjavac/fus/formats`.

## What it provides

- `parse_yaml`, `parse_json`, `parse_toml`, `parse_ini`, `parse_csv` and
  `parse_tsv` return `Json`; malformed input yields an empty value instead of
  raising, so a bad file never aborts a build on its own.
- `parse_format(text, ext)` dispatches by extension, and `parse_ok(text, ext)`
  answers whether the text parses at all.
- `split_front_matter(text)` returns `(front, body)` for the three delimiters
  (`---` YAML, `;;;` JSON, `+++` TOML); `has_unclosed_front_matter` lets `check`
  report the common mistake.
- `FormatRegistry` adds formats without touching the build: `register`,
  `register_alias`, `set_fallback`, `supports`, `extensions`, `parse`.
  `FormatRegistry::builtin()` covers YAML, JSON, TOML, INI, CSV and TSV.

## Example

```mbt nocheck
let (front, body) = split_front_matter(source)
let title = @core.as_str(@core.get(front, "title"))
```

Front matter is parsed before templating, so a template can read every field of
the page it renders.
