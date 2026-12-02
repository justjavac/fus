# config

Site configuration: defaults, theme merge, and the derived paths every other
package asks for.

Import as `justjavac/fus/config`.

- `resolve_config_path(root, override?)` finds `fus.config.{yaml,yml,toml,json,ini}`
  in the root unless `--config` names one.
- `load_config(root, config?, dest?, drafts)` parses it, applies theme defaults
  from `themes/<theme>/theme.yaml`, deep-merges the site's `_data`, and returns a
  `Config`. `load_config_with` accepts custom format and content registries.
- `Config` carries the resolved `source`, `dest`, `output_dir`, `layouts_dir`,
  `includes_dir`, `data_dir`, `static_dir`, `theme`, `languages`, `plugins`,
  `permalink` and `paginate_size`, plus `site_data` (the `site:` block),
  `globals` and the raw merged tree.
- Helpers: `source_path`, `output_path`, `cache_path`, `theme_path`,
  `is_multilingual`, `has_lang`, `lang_prefix`, `lang_name`, `is_ignored`.

Missing keys fall back to defaults; a file that fails to parse prints a warning
instead of aborting, so `check` can report the real problem.
