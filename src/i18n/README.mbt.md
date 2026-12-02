# i18n

Translation catalogues for multi-language sites. The data comes from
`_data/i18n/<lang>.yaml`; this package picks the right table and merges it.

Import as `justjavac/fus/i18n`.

- `catalog(data, lang, default_lang)` merges `i18n.<default>` with `i18n.<lang>`
  (the current language wins) and returns the tree templates read as `strings.*`.
- `prefix_for(lang, default_lang)` returns `/zh` for a translation and an empty
  string for the default language, so URL builders need no special case.
- `display_name(lang)` returns the language's name in its own words, for
  language switchers.

## Example

```mbt nocheck
///|
let strings = catalog(data, page_lang, "en")

///|
let label = @core.as_str(@core.get(strings, "nav.home"))
```

Missing keys fall back to the default language, then to an empty string; a site
can ship a partial translation without breaking a build.
