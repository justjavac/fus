# Embedding Fus

The CLI is a thin wrapper. The same build can be started from MoonBit code;
the library targets the native backend, like the CLI.

## Import the library

```moonbit
import {
  "justjavac/fus/api" @api,
  "moonbitlang/core/async/fs" @fs,
}
```

`justjavac/fus/api` is a facade: it re-exports the public API of every subpackage
with `pub using`, so `@api.build_site` and `@api.TemplateEnv` work without
importing eight packages. Earlier releases imported the facade as
`justjavac/fus`: the module root became the executable so that
`moon install justjavac/fus` installs a binary, and the facade moved one level
down with it. When you want the implementation surface only, import the
subpackage directly:

```moonbit
import {
  "justjavac/fus/build" @build,
  "justjavac/fus/formats" @formats,
}
```

The module uses `source = "src"`, so packages are `justjavac/fus/<name>`. The
executable is the module root, `justjavac/fus`; that is also what
`moon install` takes.

## Build from code

```moonbit
async fn main {
  let opts = @api.make_options(
    "my-site", // root
    None,      // config override
    None,      // dest override
    false,     // force
    false,     // drafts
    true,      // quiet
  )
  let result = @api.build_site(opts)
  println("built \{result.pages} pages, \{result.writes} writes")
}
```

`BuildResult` fields: `pages`, `generated`, `assets`, `skipped`, `writes`,
`warnings` and `elapsed_ms` ([commands.md](commands.md) explains the summary).
`warnings` holds non-fatal findings — pages written without a layout and
template compile/render failures detected in the output — so an embedder can
print them alongside its own summary.

To supply your own formats, page formats or engines, use `build_site_with`:

```moonbit
let result = @api.build_site_with(
  opts,
  @api.FormatRegistry::builtin(),
  @api.ContentRegistry::builtin(),
  None, // or Some(prepared_template_env)
)
```

[extending.md](extending.md) shows how to fill each argument.

## Useful API groups

| Need | API |
| --- | --- |
| Run a build | `build_site`, `build_site_with` |
| Drive the CLI from code | `parse_command`, `parse_options`, `dispatch`, `help` |
| Write the theme as files | `eject_theme` |
| Resolve page metadata | `seo_of`, `Seo::to_json` |
| Load configuration only | `load_config`, `load_config_with`, `Config::source_path`, `output_path` |
| Validate without writing | `check_site`, `check_site_with`, `CheckReport` |
| Render Markdown | `render_markdown` |
| Render templates | `render_source`, `render_template`, `render_layout`, `TemplateEnv::add` |
| Pick an engine | `engine_kind`, `TemplateEnv::with_engine`, `TemplateEnv::register` |
| Add a format | `FormatRegistry::register`, `ContentRegistry::register` |
| Parse content | `parse_format`, `parse_yaml`, `parse_ini`, `split_front_matter`, `scalar` |
| Build a context | `jobj`, `jarr`, `get_path`, `set`, `merge` |
| Files and paths | `ensure_dir`, `write_if_changed`, `join_path`, `slugify` |

Public declarations carry detailed `///` docs; browse them with:

```bash
moon doc --serve
```

## Rendering templates from code

```moonbit
let env = @api.TemplateEnv::with_engine(@api.engine_kind("minijinja"))
env.add("card", "<h2>{{ title }}</h2>")
let html = @api.render_template("card", @api.jobj([("title", @api.jstr("Hi"))]), env)
```

A `.liquid` template name is rendered by Liquid automatically. `render_layout`
injects `body` and `content` as trusted HTML, which is what the pipeline uses for
the layout chain.

Liquid files need the engine to see them: register layouts and includes with
`TemplateEnv::add` before rendering.

## Package boundaries

| Package | Public role |
| --- | --- |
| `core` | Values, text, paths, filesystem; no site concepts |
| `formats` | Parsers plus `FormatRegistry` |
| `markdown` | `render_markdown` |
| `engine` | `TemplateEnv`, `TemplateEngine`, filters |
| `content` | `ContentRegistry`, `render_body` |
| `config` | `Config` and loading |
| `build` | Pipeline, collections, generators, cache, theme resolution, `seo_of` |
| `check` | Validation |
| `cli` | Command table: `parse_command`, `parse_options`, `dispatch` |
| `serve` | HTTP server and file watcher |

`check` reuses `build`'s scanner and permalink rules, so validation and a real
build cannot drift apart.

## Adding a command

CLI logic lives in `src/cli/command.mbt`. Add a variant to `Command`, handle it
in `parse_command`, and return the right `Outcome` from `dispatch`. Keep heavy
work in `build` so the CLI stays a thin wrapper, and leave `src/main.mbt`
alone unless the return shape changes.

`parse_command` takes `argv`: the program name is `argv[0]`, so
`parse_command(["fus", "check"])` is a check and `parse_command(["fus"])` is a
build.
