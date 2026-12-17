# core

Value, text, path and filesystem helpers shared by every other package. Nothing
here knows about sites, templates or Markdown.

Import as `justjavac/fus/core`.

## What it provides

- **JSON values** — `jstr`, `jbool`, `jnum`, `jobj`, `jarr` build values;
  `get`, `get_path`, `set`, `merge` walk them; `as_str`, `as_int`, `as_bool`,
  `as_array`, `keys` read them without matching on the type.
- **Text** — `trim`, `slice`, `find_from`, `starts_at`, `rfind`, `has_prefix`,
  `has_suffix`, `html_escape`, `attr_escape`, `escape_script_json`, `slugify`,
  `hash`, `hash_bytes`, `format_date`, `lines`.
- **Paths** — `join_path`, `dirname`, `basename`, `extname`, `strip_ext`,
  `to_url`, `normalize_slashes`.
- **Files** — `ensure_dir`, `read_text_or`, `write_if_changed`, `collect_files`
  (async, native).
- **Version** — `version` is the single string the CLI prints and tests compare
  against `moon.mod`.

## Example

```mbt nocheck
///|
let front = jobj([("title", jstr("Hello"))])

///|
let title = as_str(get(front, "title"))
```

`write_if_changed` returns whether the bytes differed, which is what the build
counts as a write: identical output is never touched on disk.
