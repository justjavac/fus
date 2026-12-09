# Operations

Requirements, the shortest working path and how to produce standalone artifacts.

## Requirements

- MoonBit toolchain with a working `moon` command (`moon --version`). It is
  needed to install Fus and to build it from source; the resulting binary has no
  runtime dependency on it.
- A native linker, because the CLI targets the native backend only.
- Dependencies are fetched by `moon install` (or the first `moon build`):
  `moonbit-community/yaml`, `moonbit-community/toml`, `moonbit-community/cmark`,
  `bobzhang/minijinja` and `moonbit-community/liquid`.

## Install

```bash
moon install justjavac/fus    # ~/.moon/bin/fus
```

The registry package is `justjavac/fus`, which *is* the executable package: it
is the module root, so the installed binary takes the module name. The facade an
embedder imports is `justjavac/fus/api`.

## Shortest working path

```bash
fus init my-site
fus check --root my-site
fus run --root my-site --port 8000
```

`init` creates a complete example site under `my-site`: configuration, one
layout slot, an include, data, Markdown pages, and the built-in theme behind
them. `check` validates it without
writing anything and exits `1` on errors. `build` writes the finished site to
`my-site/_site`. `run` builds first, then adds a watcher and HTTP server
([serve.md](serve.md)).

## Building from a checkout

Maintainers run the same commands through `moon`, without installing anything:

```bash
moon run src -- check --root examples/sample
moon build --target native --release
# _build/native/release/build/fus.exe
```

The executable can be called directly:

```bash
_build/native/release/build/fus.exe build --root my-site
```

## Verifying the toolchain

```bash
moon check --target native
moon test  --target native
moon build --target native --release
```

`moon check` must report zero warnings: the module builds with `--deny-warn`.
Set `FUS_DEBUG=1` to print each build stage with its duration while developing.

## Common workflows

| Goal | Command |
| --- | --- |
| Rebuild everything | `build --force` |
| Build into a different folder | `build --dest dist` |
| Use another config file | `build --config custom.yaml` |
| Include drafts | `build --drafts` |
| Switch the default template engine | `templateEngine: liquid` in the config |
| Own the built-in theme's files | `theme eject`, then edit `themes/fus` |
| Start over | `clean`, then `build` |
| Keep the built site after cleaning | copy `_site/` before `clean` |

Full flag reference: [commands.md](commands.md).
