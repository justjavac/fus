# Commands

Every command and global option. Options follow the command name.

```text
fus <command> [options]
```

Examples assume `fus` is on your `PATH` (`moon install justjavac/fus/fus`).
Inside a checkout, prefix the same arguments with `moon run src/fus --`.

## Command list

| Command | What it does |
| --- | --- |
| `build` | Build the site and print a summary. Default when no command is given |
| `run` | Build, then serve and watch the site. The shortest path to a preview |
| `serve` | Same pipeline as `run`, named for scripts that start a server |
| `check` | Validate the site without writing output; exits 1 on errors |
| `init [DIR]`, `new [DIR]` | Scaffold a full example site at `DIR` (default `.`) |
| `theme eject [DIR]` | Write the built-in theme as editable files at `DIR` (default `themes/fus`) |
| `clean` | Remove the output directory, the cache, or both |
| `help [COMMAND]` | Show the command list, or usage for one command |
| `version`, `-v`, `--version` | Print `fus 0.1.11` |

## build

```bash
fus build --root my-site
fus build --root my-site --dest dist --force
fus build --root my-site --config custom.yaml --drafts
fus build --root my-site --quiet
```

The summary reads:

```text
Built 5 pages, 1 paginated, 1 assets in 3 ms (7 writes, 0 cached)
```

- `pages`: source pages plus generated pages
- `paginated`: generated archive pages
- `assets`: static files copied in this run
- `writes`: files actually written to disk
- `cached`: pages whose render was reused

## run

Builds once, then serves the output and rebuilds whenever a file under the
site root changes.

```bash
fus run --root my-site
fus run --root my-site --port 3000
```

The first two lines of output are the build summary and the URL, so a fresh
checkout is servable without a separate `build`. See [serve.md](serve.md) for
request handling and watcher details.

## serve

Identical to `run`; both names run the same code so scripts can keep saying
`serve` while people type `run`.

```bash
fus serve --root my-site --port 8000
```

## check

Read-only validation. Nothing is written, so it is safe in CI and before a
deploy.

```bash
fus check --root my-site
fus check --root my-site --drafts
```

It reports:

| Finding | Level |
| --- | --- |
| Configuration file missing or empty | warning |
| Configuration cannot be parsed | error |
| Content directory missing | error |
| Layouts directory missing while a default layout is set | error |
| Front matter opens with `---` but never closes | error |
| Page or layout names a layout that does not exist | error |
| Two pages resolve to the same output path | error |
| Internal link points to a page or asset that will not be written | error |
| Layout chain loops back on itself | error |
| `include "name"` target missing | warning |
| Unknown generator name | warning |
| Page without a `title` | warning |
| Draft page, when `--drafts` is absent | warning |

Internal links are Markdown `[label](target)` and HTML `href`/`src` targets in
page bodies. Code fences, inline code and `{% raw %}` blocks are ignored, so
documentation can show examples without false positives. Targets containing
template expressions (`{{ ... }}` or `{% ... %}`) are skipped because their
destination is only known at render time. External schemes (`http:`, `https:`,
`mailto:`, `tel:`, `data:`), protocol-relative URLs, fragments and query strings
are not fetched. `.md` targets accept both the clean URL and a `.html` sibling,
and generated pagination pages count as existing outputs.

Output looks like this:

```text
error: b.md: output same/index.html collides with a.md
warning: d.md: draft, excluded unless --drafts is passed
Checked 3 pages, 0 assets: 1 errors, 1 warnings
```

The exit status is `1` when at least one error was reported, `0` otherwise.
Warnings never fail the command.

## init

Creates directories and files only when their content differs. An existing
site is kept unless `--force` is passed; `new` is an alias.

```bash
fus init my-site
fus new my-site       # same thing
fus init .            # scaffold in the current directory
```

Created files: `fus.config.yaml`, `_layouts/head.jinja`,
`_includes/hello.jinja`, `_data/site.yaml`, and several Markdown pages under
`content/`. The site renders through the built-in theme, so it starts with the
document shell, the stylesheet and the SEO tags; `head.jinja` adds to one slot
instead of replacing the shell.

## theme eject

```bash
fus theme eject                 # writes themes/fus
fus theme eject my-theme        # writes my-theme
fus theme eject --force         # replace an existing copy
```

Writes the compiled theme as files: `_layouts/base.jinja`, `_layouts/post.jinja`,
`_layouts/head.jinja`, the four include slots, `static/style.css` and a
`README.md`. This is a copy, not a link — Fus keeps improving the compiled
theme and the copy does not change with it. To upgrade, eject into an empty
directory and `diff -r`.

`DIR` is positional and may appear before or after the flags, so both
`fus theme eject my-theme --root site` and `fus theme eject --root site my-theme`
write `site/my-theme`.

An existing non-empty target is left alone; `--force` overwrites it. The copy
renders the same HTML as the compiled theme because `base.jinja` reads
`page.seo`, which the build fills with the canonical URL, Open Graph values and
JSON-LD.

## clean

```bash
fus clean --root my-site            # output and cache
fus clean --root my-site --output   # keep the cache
fus clean --root my-site --cache    # keep the output
```

Paths come from the loaded configuration, so a custom `dest` such as
`public/` is removed instead of `_site`. Content sources, layouts, includes
and data files are never touched. When nothing exists the command prints
`Nothing to clean`.

A `dest` that resolves to the site root (`dest: .`, `./` or a `..` segment), or
to a configured source directory (`dest: content`, `_layouts`, `_data` and so
on), is refused with exit status 1 rather than deleted, so a wrong output path
cannot erase the sources.

## help

```bash
fus help
fus help check
```

## Global options

| Option | Default | Applies to | Meaning |
| --- | --- | --- | --- |
| `--root DIR` | `.` | every command | Site root directory |
| `--dest DIR` | config `dest` | build, run, serve, check, clean | Output directory override |
| `--config FILE` | `fus.config.yaml` | build, run, serve, check, clean | Config file override; `.json` also accepted |
| `--port N` | `8000` | run, serve | HTTP listen port |
| `--force` | off | build, run, serve, init, theme eject | Ignore the incremental cache; for `init` and `theme eject`, overwrite the target |
| `--drafts` | off | build, run, serve, check | Include pages with `draft: true` |
| `--output` | off | clean | Remove only the output directory |
| `--cache` | off | clean | Remove only `.fus-cache` |
| `-q`, `--quiet` | off | build | Suppress the build summary |

Unknown options, missing values and invalid `--port` values are reported as
errors and exit with status `1` instead of being silently ignored. Options may
appear before or after positional arguments, and `--root=X` is accepted as an
alternative to `--root X`. A relative `--config` path is resolved against
`--root`, not the process working directory.

## Exit behaviour

| Command | Exit status |
| --- | --- |
| `check` | `1` when an error was found, `0` otherwise |
| `theme eject` | `1` when the target already has files and `--force` is absent |
| `clean` | `1` when `dest` resolves to the site root or a source directory, `0` otherwise |
| `build`, `run`, `serve` | `1` when the configuration file is missing, empty or unparsable, `0` otherwise; other build problems are printed rather than raised |
| `init` | `1` when an existing site is kept without `--force`, `0` otherwise |
| unknown command | `1`, after printing the command list |

When a build appears to succeed but the output looks wrong, run `check` first,
then read [troubleshooting.md](troubleshooting.md).
