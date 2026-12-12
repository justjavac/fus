# AGENTS.md

Guidance for agents and contributors working **on** Fus. This file is about
changing the repository. To *use* Fus — CLI, config, templates, generators — read
[docs/SKILL.md](docs/SKILL.md) and [README.md](README.md).

## What this project is

Fus is a static site generator for MoonBit. Three invariants shape every change:

1. **Native only.** `src` and `src/serve` declare
   `supported_targets = "native"`. There is no wasm backend and no `cmd/` tree.
   Do not reintroduce one; `serve` needs native HTTP and filesystem APIs.
2. **One executable, many libraries.** The module root (`src`) holds `main` and
   nothing else. The command table is the `cli` library, the server is the
   `serve` library. Every other package is a library with one job.
3. **`@api.*` is the public API.** `src/api/api.mbt` re-exports each subpackage
   with `pub using`. Embedders import `justjavac/fus/api` only. When you add
   public API, add it to the facade; a subpackage must never import the facade.

The module is `justjavac/fus` with `source = "src"`, `preferred_target = "native"`
and an MIT license. Packages are therefore `justjavac/fus/<name>`. The module
root is the executable package, which is why `moon install justjavac/fus` works
and the installed binary is `fus`; the facade is one level down, at
`justjavac/fus/api`.

## Commands

Run everything from the module root.

| Task | Command |
| --- | --- |
| Type-check + regenerate `.mbti` | `moon check --target native --deny-warn` |
| Tests | `moon test --target native` |
| Format | `moon fmt`, verify with `moon fmt --check` |
| Build the CLI | `moon build --target native --release` → `_build/native/release/build/fus.exe` |
| Run a command | `moon run src -- check --root examples/sample` |
| Build the sample site | `moon run src -- build --root examples/sample` (7 writes, then 0 writes / 7 cached) |
| Eject the theme | `moon run src -- theme eject _build/theme-check --root examples/sample` → 9 files under an ignored path (the DIR may appear before or after flags); ejecting into `examples/sample/themes/` would change what that site builds |
| Packaging sanity | `moon package --list` |

`FUS_DEBUG=1` prints each build stage with its duration. A second build of an unchanged site must
report `0 writes, N cached`.

## Layout

```text
src/
├── main.mbt           main only: dispatch + serve, nothing else
├── api/               facade: pub using re-exports, no logic
│   ├── api.mbt
│   └── site_test.mbt  black-box tests of the facade
├── core/              Json values, text, paths, fs (value/text/path/fs.mbt)
├── formats/           FormatRegistry, YAML/JSON/TOML/INI/CSV/TSV, front matter
├── highlight/         fenced code blocks → hl-* spans
├── i18n/              translation catalogues and language prefixes
├── markdown/          render_markdown (cmark) + heading anchors
├── engine/            TemplateEnv, TemplateEngine, Jinja + Liquid, filters
├── content/           ContentRegistry: page format → HTML
├── config/            Config struct, file discovery, normalisation
├── theme/             built-in theme: compiled .mtpl layouts + the eject copy
├── build/             model/scan/collections/cache/generate/theme plus the
│                      split site pipeline: site.mbt (orchestration),
│                      site_input (templates/data/pages), site_cache (keys),
│                      site_context (collections/i18n), site_assets,
│                      site_writes (batched concurrent output), site_render
├── check/             read-only validation (CheckReport); renders in memory
├── cli/               parse_command, dispatch, init/build/check/clean/eject, help
├── serve/             HTTP server + watcher
└── tests/             integration tests (fixtures under _build/)
examples/              sites kept buildable: sample/ and fresh/
docs/                  manual for users and agents
```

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
root      -> cli, serve                  the executable, at the module root
```

A new package goes on the correct side of that arrow and needs `moon.pkg`
entries plus, if public, a `pub using` line in `src/api/api.mbt`. Never create an
import cycle to reach a helper — move the helper down instead.

## Where to change what

| Task | Files |
| --- | --- |
| Add or change a CLI command or flag | `src/cli/command.mbt` (`parse_command`, help text, `dispatch`), `src/main.mbt` only if the return shape changes |
| Add a config key | `src/config/config.mbt` (parse + default), consumers in `src/build/`, then the config table in `site/content/en/docs/configuration.md` and `docs/references/configuration.md` |
| Change theme resolution | `src/build/theme.mbt` (`resolve_theme`, `page_shell` — the build and `check` share it), `src/config/config.mbt` (`theme_value`, `theme_directory`), `src/build/site_input.mbt` (`load_templates`, `load_data`, assets) |
| Change the built-in theme | `src/theme/templates/*.mtpl`, then regenerate with `moonx justjavac/template_codegen --scan src/theme/tpl.mbt -o src/theme/tpl.generated.mbt` and bump `@theme.signature()` (the test prints the new value); layouts are compiled, so `theme eject` is the supported way to hand a site an editable copy |
| Change what `theme eject` writes | `src/theme/eject.mbt` — the Jinja copy must render byte-for-byte what the compiled template renders; `src/tests/eject_test.mbt` builds both and checks the shell and the metadata |
| Change page discovery, ignore rules or permalinks | `src/build/scan.mbt` |
| Change collections or pagination | `src/build/collections.mbt` |
| Change caching or the manifest | `src/build/cache.mbt`, `src/build/site_cache.mbt` (the two signatures) |
| Change write order or the build loop | `src/build/site.mbt` |
| Add or change a generator | `src/config/config.mbt` (`generator_names`, `generate_value`) and `src/build/generate.mbt`, then the table in `site/content/en/docs/configuration.md` and `docs/references/generators.md` |
| Change Markdown output | `src/markdown/markdown.mbt` |
| Change how code blocks are highlighted | `src/highlight/highlight.mbt` |
| Change language prefixes, `page.strings` or switchers | `src/build/scan.mbt` (`split_language`), `src/build/site_context.mbt` (`attach_languages`) |
| Add a filter or engine | `src/engine/engine.mbt`, `filters.mbt`, `builtin.mbt` |
| Add a data format | `src/formats/formats.mbt` (`FormatRegistry`) |
| Add a page format | `src/content/format.mbt` (`ContentRegistry`) |
| Change validation findings | `src/check/check.mbt` |
| Change the dev server or watcher | `src/serve/serve.mbt` (server), `src/serve/watch.mbt` (`plan_rebuild`: what a watcher burst does), `src/serve/live_reload.mbt` (version endpoint) |
| Change the landing-page figures | `site/diagrams/` (Archify JSON sources and `make_figures.py`), which writes `site/_includes/diagram-*.jinja`; palette and motion in `site/static/style.css` |

`dispatch` returns `Outcome { Done; Fail; Serve(String, BuildOptions, Int32) }`.
`main` translates that into an exit code or a server; adding a command must not
touch `main.mbt`. `parse_command` takes `argv` with the program name at index 0,
so a test or embedder passes `["fus", "check"]`, not `["check"]`.

## Code conventions

- Split by responsibility, not by type. A file holds one concern; `src/build/site.mbt`
  was already split once for growing too large — keep it that way.
- Separate top-level items with `///|`. Files are not namespaces; moving a
  declaration between files in the same package is free.
- Public API gets a `///` doc comment that says what it does and what it returns.
  Internal helpers get a single `//` line, at most two.
- Prefer returning data over printing. Only `src/main.mbt` reaches the user's
  stdout, through `cli`.
- Errors are checked: declare `raise` and let it propagate, or handle it where
  the user-facing decision is made. Do not `try!` in library code.
- Context values are `Json`. Build them with `jobj`/`jarr`/`jstr`. `set` returns a
  **copy** — use it when merging into a context, so a self-referential value
  (`ctx.site = ctx`) cannot form and blow the stack in the engine's deep
  conversion. Mutating a fresh tree in place is fine and is what
  `build_collections` does.

## MoonBit pitfalls seen in this repo

- `pub using @pkg { type X, fn }` is how the facade re-exports. Enum variants
  across packages are written `@cli.Done`; `@cli::Done` is a syntax error.
- Struct fields are immutable — mutable state needs `Ref[T]`
  (`FormatRegistry.fallback` is one).
- `alias` is a keyword, hence `register_alias`.
- A function-typed struct field cannot be called as `x.f(...)`; write `(x.f)(...)`.
- `fn f(self : T, ...)` is deprecated; define methods as `fn T::f(...)` and pass
  the receiver as an ordinary named parameter.
- A loop variable cannot be `_`: `for _ = 0; ...` does not parse.
- `StringView` methods often return views; call `.to_owned()` before storing in
  a `Map[String, _]` or returning a `String`.
- Strings are UTF-16 and indexed by **code unit**: `s.length()` counts code
  units, `s[i]` is a `Byte`, and an emoji occupies two indexes. `@core.char_at`
  is the O(1) way to read a `Char`; never loop with `s.to_array()` inside the
  loop, that re-decodes the whole string per iteration (it cost 12 s per build
  in `minify`). Prefer scanning with `find` and copying whole runs.
- `String::replace` rewrites **only the first match**; `replace_all` is the one
  that means "everywhere". Chained `replace` calls silently left the rest of the
  text alone in five places (the `json` filter, heading slugs, custom date
  patterns, numeric separators, permalink placeholders). If a helper advertises
  a substitution, decide which one it is and test with two matches.
- `Json` objects are shared maps. `@core.get(tree, "key")` hands back the live
  map, so writing the whole tree into a value that already lives inside it
  creates a cycle, and `stringify` then recurses until the process dies — that
  is how a `globals:` block used to crash the build. Build such views from
  copies (`@core.set` copies; direct `map.set` does not).
- `@env.now()` returns **milliseconds**. Dividing by 1,000,000 to get "ms" made
  every build print `0 ms` until 0.1.0.
- `@async.with_timeout` also counts **milliseconds**, while `@tests.within(n, …)`
  takes seconds and converts. A test that passes 60 straight through gets a 60 ms
  deadline and fails at random.
- Closures cannot write back captured mutable locals. Return a tuple
  (`(copied, skipped, writes)`) instead.
- Path helpers disagree on separators: `@core.set_path` splits on `/` (file-style,
  used for `_data` keys) while `@core.get_path` splits on `.`. Mixing them writes a
  flat key that nothing reads — that is how tag collections silently went missing.
  `@core.set` returns a copy, so incremental tree building needs an in-place
  `put_field` (see `src/build/collections.mbt`).
- `moon fmt` is package-scoped, and `moon fmt --check` fails on cosmetic issues
  such as a blank line between a leading comment and `///|`.
- `pkg.generated.mbti` is generated by `moon check`. Never edit it by hand; review
  its diff as the public-API signal.
- `.mbt.md` fences are not type-checked in this toolchain. Verified inside a
  package: a `test` block in `src/core/README.mbt.md` left the test count
  unchanged, and an invalid block still passed `moon check`. Keep examples as
  `mbt nocheck` so nobody assumes they are compiled. The extension still marks
  the file as a blackbox test input, which is why a `.mbt.md` in the **main**
  package triggers a warning. The executable at the module root therefore uses
  plain `README.md`; every library package keeps `README.mbt.md`.

## Testing

- `src/api/site_test.mbt` — black-box tests of the facade, calling `@api.*`.
- `src/tests/` — integration tests. `support.mbt` provides `reset_dir`,
  `write_file` and `within(seconds, body)`; fixtures are built under `_build/`
  and tests must never touch the repository tree.
- `src/cli/command_test.mbt` — argument parsing. Keep it in `src/cli`: a test
  package that imports the executable is deprecated by the toolchain, and
  `moon check` reports a test-only import as unused.
- Use snapshot assertions (`inspect(value, content="...")`,
  `debug_inspect`, `json_inspect`) and `moon test -u` only for intended changes.
- Every bug fix needs a regression test; every new public API needs a docstring
  example or a black-box test.
- Async tests run in parallel: isolate ports, paths and environment variables.

## Documentation

| File | Audience | Language |
| --- | --- | --- |
| `README.md` | users: install, commands, config, templates, deploy | English |
| `README.mbt.md` | the MoonBit ecosystem: short overview, quick start; this is the `moon.mod` readme | English |
| `docs/i18n/README.<lang>.md` | the same page for other languages, named by BCP 47 tag (`README.zh-CN.md`) | as named |
| `docs/SKILL.md` | agents: index of the manual | English |
| `docs/references/*.md` | deep chapters: overview, operations, formats, commands, configuration (including themes and slots), caching, serve, troubleshooting, content, templates, collections, i18n, generators, extending, embedding, roadmap | English |
| `src/*/README.mbt.md` | one short page per package: what it owns, its public surface, where it sits in the pipeline (`src/README.md` for the executable, which is a main package) | English |

`README.md` is the English page GitHub renders at the repository root.
`README.mbt.md` is a shorter English entry point for the MoonBit ecosystem and is
what `moon.mod` points at, because mooncakes renders the `readme` field. Every
translation lives in `docs/i18n/` as `README.<BCP 47>.md` and links back to
`../../README.md`; add the language to the switcher line at the top of both
English files in the same change. When behaviour changes, update the user-facing
chapter **and** every README, and `docs/references/formats.md` or `roadmap.md`
when the supported surface moves.
Check relative links (including anchors) before handoff; a broken link is a
failure, not a nit. `docs/SKILL.md` frontmatter is the skill trigger surface —
keep the description aligned with what the CLI can actually do.

## Definition of done

1. `moon check --target native --deny-warn` — 0 errors, 0 warnings.
2. `moon test --target native` — all tests pass.
3. `moon fmt --check` — clean.
4. `moon run src -- check --root examples/sample` — 0 errors.
5. `moon run src -- build --root examples/sample` — builds, and a second run
   reports `0 writes, 6 cached`.
6. Docs updated and links valid; `pkg.generated.mbti` diff reviewed.
7. `README.md`, `README.mbt.md`, `docs/i18n/README.*.md` and `docs/` still describe
   reality — if this file or those docs drift, fix them in the same change.
