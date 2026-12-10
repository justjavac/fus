# Where to change what in Fus

Read this before editing. The owning file is usually a package, not an
arbitrary file chosen by proximity.

## Dependency direction

Dependencies point one way only:

```text
core
formats   -> core
highlight -> core
i18n      -> core
markdown  -> core, highlight
engine    -> core, formats, markdown
content   -> engine, formats, markdown
config    -> content, core, engine, formats, i18n, theme
theme     -> core, justjavac/template
build     -> config, content, core, engine, formats, i18n, theme
check     -> build, config, content, core, formats, theme
cli       -> build, check, config, core, theme
serve     -> build, config, core
root      -> cli, serve                  the executable
```

A new package goes on the correct side of that arrow, needs `moon.pkg`
entries, and needs a `pub using` line in `src/api/api.mbt` if it is public.
A subpackage must never import the facade.

## Task to file

| Task | Files |
| --- | --- |
| CLI command or flag | `src/cli/command.mbt` (`parse_command`, help text, `dispatch`); `src/main.mbt` only if the return shape changes |
| Config key | `src/config/config.mbt` (parse + default), consumers in `src/build/`, `site/content/en/docs/configuration.md` and `docs/references/configuration.md` |
| Theme resolution | `src/build/theme.mbt` (`resolve_theme`, `page_shell` — shared with `check`), `src/config/config.mbt` (`theme_value`, `theme_directory`), `src/build/site_input.mbt` |
| Built-in theme | `src/theme/templates/*.mtpl`; regenerate `tpl.generated.mbt`, then bump `@theme.signature()` |
| What `theme eject` writes | `src/theme/eject.mbt` — the Jinja copy must render byte-for-byte like the compiled layout; `src/tests/eject_test.mbt` checks both |
| Page discovery, ignore rules, permalinks | `src/build/scan.mbt` |
| Taxonomies | `src/build/taxonomy.mbt` |
| Collections or pagination | `src/build/collections.mbt`, `src/build/site.mbt` (pagination loop) |
| Cache key or manifest | `src/build/cache.mbt`, `src/build/site_cache.mbt` (two signatures), `src/build/site.mbt` (shared/aggregate sources) |
| Write order or build loop | `src/build/site.mbt` |
| Generators | `src/config/config.mbt` (`generator_names`, `generate_value`) + `src/build/generate.mbt`; docs tables and `docs/references/generators.md` |
| Markdown output | `src/markdown/markdown.mbt` |
| Code-block highlighting | `src/highlight/highlight.mbt` |
| Language prefixes, `page.strings`, switchers | `src/build/scan.mbt` (`split_language`), `src/build/site_context.mbt` (`attach_languages`) |
| Filter or engine | `src/engine/engine.mbt`, `filters.mbt`, `builtin.mbt` |
| Data format | `src/formats/formats.mbt` (`FormatRegistry`) |
| Page format | `src/content/format.mbt` (`ContentRegistry`) |
| Validation findings | `src/check/check.mbt` |
| Dev server | `src/serve/serve.mbt` (HTTP), `src/serve/watch.mbt` (`plan_rebuild`), `src/serve/live_reload.mbt` (version endpoint) |
| Scaffold produced by `init` / `new` | the init template in `src/cli/`, plus `examples/fresh/` in the **same commit** (CI diffs them) |
| Landing-page figures | `site/diagrams/` (Archify sources + `make_figures.py`) → `site/_includes/diagram-*.jinja`; palette/motion in `site/static/style.css` |

## Documentation surfaces

| File | Audience | Language |
| --- | --- | --- |
| `README.md` | users: install, commands, config, templates, deploy | English |
| `README.mbt.md` | MoonBit ecosystem; the `moon.mod` readme | English |
| `docs/i18n/README.<lang>.md` | the same page for other languages, named by BCP 47 tag | as named |
| `docs/SKILL.md` | agents using Fus; frontmatter is the trigger surface | English |
| `docs/references/*.md` | deep chapters: commands, configuration, caching, serve, formats, troubleshooting, embedding, extending, roadmap | English |
| `src/*/README.mbt.md` | one page per library package: ownership, public surface, pipeline position | English |
| `src/README.md` | the executable package (main) | English |

Translations live in `docs/i18n/` and link back to `../../README.md`. Add the
language to the switcher line at the top of both English files in the same
change. When behaviour changes, update the user-facing chapter **and** every
README, plus `docs/references/formats.md` or `roadmap.md` if the supported
surface moved. A broken relative link is a failure, not a nit.
