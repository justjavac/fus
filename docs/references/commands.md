# Commands

Every command and global option. Options follow the command name.

```text
fus <command> [options]
```

Examples assume `fus` is on your `PATH` (`moon install justjavac/fus`).
Inside a checkout, prefix the same arguments with `moon run src --`.

## Command list

| Command | What it does |
| --- | --- |
| `build` | Build the site and print a summary. Default when no command is given |
| `run` | Build, then serve and watch the site. The shortest path to a preview |
| `serve` | Same pipeline as `run`, named for scripts that start a server |
| `check` | Validate the site, render it in memory, exit 1 on errors; writes nothing |
| `pages` | List scanned pages, URLs and skip reasons |
| `snapshot [FILE]` | Hash the generated files for later comparison |
| `diff [BASELINE]` | Compare the output with a snapshot; exits 1 when it differs |
| `init [DIR]`, `new [DIR]` | Scaffold a full example site at `DIR` (default `.`) |
| `agent-init` | Insert or refresh the managed agent block in `AGENTS.md` |
| `theme eject [DIR]` | Write the built-in theme as editable files at `DIR` (default `themes/fus`) |
| `clean` | Remove the output directory, the cache, or both |
| `help [COMMAND]` | Show the command list, or usage for one command |
| `version`, `-v`, `--version` | Print `fus 0.4.0`; `--json` prints `{ command, ok, version }` |

## build

```bash
fus build --root my-site
fus build --root my-site --dest dist --force
fus build --root my-site --config custom.yaml --drafts
fus build --root my-site --quiet
fus build --root my-site --json
```

The summary reads:

```text
Built 5 pages, 1 paginated, 1 assets in 3 ms (7 writes, 0 cached)
```

- `pages`: source pages plus generated taxonomy pages
- `paginated`: generated archive pages
- `assets`: planned assets — site `static/`, the theme's static files and the
  built-in stylesheet, one per output path. The number stays the same on a
  cached rebuild, and it matches `check --json`
- `writes`: files actually written to disk
- `cached`: files served from the cache — page renders and copied assets, not
  pages alone

With `--json`, the same facts arrive as one compact object. `--json` overrides
`--quiet`, and warnings stay in an array instead of being printed as lines.
`template_errors` names the pages that rendered an error comment this run, one
entry per file, so an agent does not have to split the warning text:

```json
{"command":"build","ok":true,"pages":5,"generated":1,"assets":1,"writes":0,"cached":7,"elapsed_ms":42,"warnings":[],"template_errors":[]}
```

The exit status remains 0: warnings never fail a build.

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
fus check --root my-site --no-render
fus check --root my-site --json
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
| Layout, include or page template fails to render | error |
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

With `--json`, the report is one object. `ok` mirrors the exit status and every
finding carries its level and message:

```json
{"command":"check","ok":false,"errors":1,"warnings":1,"pages":3,"assets":0,"issues":[{"level":"error","message":"b.md: output same/index.html collides with a.md"},{"level":"warning","message":"d.md: draft, excluded unless --drafts is passed"}]}
```

The exit status is `1` when at least one error was reported, `0` otherwise.

Template errors are the last finding on the list and the only one that costs a
render: a template that fails to compile does not raise, the engine writes an
`<!-- template error -->` comment into the page, and a build ships it. `check`
therefore runs the build pipeline a second time in memory — same data, same
collections, same engine selection — with every write turned off, and reports one
error per source file. Nothing is written: no `_site`, no `.fus-cache`, no stale
file removed. `--no-render` skips that pass for a structural-only check, which is
faster but cannot catch a broken template.

`build` reports the same condition as a warning, and only for pages it rendered
in that run: a cached page keeps its previous output, so the warning does not
reappear on an unchanged rebuild. `check` always re-renders, which is why it is
the reliable gate.

`pages` counts source pages and `assets` counts the asset set the build plans,
so the two commands agree on assets. `build` additionally counts generated
taxonomy pages in `pages`; a site with `taxonomies` therefore reports more pages
there than `check` does.
Warnings never fail the command.

## pages

Read-only view of page discovery. It answers "was my file scanned, and if not,
why?" without building anything.

```bash
fus pages --root my-site --json
fus pages --root my-site --explain drafts/secret.md --json
```

Each entry has `src`, `path`, `dest`, `url`, `lang`, `collection`, `page`,
`skip`, `reason` and the full `reasons` array. A skipped page carries at least
one reason such as `not a configured page extension`, `matches ignore pattern
"skip"` (the entry from `ignore` that matched), `inside excluded directory ...`,
`draft excluded without --drafts`, or `permalink produced an empty URL`.

With `--explain PATH`, only that source path is returned, together with `found`
and a `config` object holding `srcDir`, `pageExtensions`, `ignore`,
`excludedPrefixes` and the effective `drafts` flag. Paths are matched against
the source-relative name shown in `src`, so `content/about.md` never matches
`about.md`. A path that no file matches is an error: it exits `1` and prints
`{ ok: false, error }` instead of an empty page list.

## snapshot and diff

A snapshot records a hash for every generated file plus metadata worth
comparing for HTML: `title`, `canonical`, `hreflang`, `json_ld` and
`template_error`. Nothing is written unless a file name is given.

```bash
fus snapshot --root my-site --json            # print the snapshot
fus snapshot --root my-site base.json         # write a file
fus diff --root my-site base.json --json      # compare with the baseline
```

Snapshot paths are ordinary CLI paths: relative paths are resolved against the
current directory, not the site root. `diff` without a file reads
`.fus-snapshot.json` from the current directory. Both commands return the common
`{ command, ok, ... }` object: `snapshot` prints or writes
`{ command, ok, root, dest, count, files }`, and `diff` prints `added`,
`removed` and `changed` arrays with old and new hashes, with `ok` true only when
the output is identical. Without `--json`
it prints one line per differing file and the command that accepts the new
output as the baseline. It exits `0` when identical and `1` when anything
differs, so it works as a CI gate.

Together with `check --json` and `build --json`, this closes the agent loop:
inspect inputs, verify structure, build, and prove exactly which output bytes
changed.

## init

Creates directories and files only when their content differs. An existing
site is kept unless `--force` is passed; `new` is an alias.

```bash
fus init my-site
fus new my-site       # same thing
fus init .            # scaffold in the current directory
fus init my-site --json
```

Created files: `fus.config.yaml`, `AGENTS.md`, `_layouts/head.jinja`,
`_includes/hello.jinja`, `_data/site.yaml`, and several Markdown pages under
`content/`. The site renders through the built-in theme, so it starts with the
document shell, the stylesheet and the SEO tags; `head.jinja` adds to one slot
instead of replacing the shell.

`AGENTS.md` carries a managed Fus block: the agent-facing commands, the rule
not to start a server just to inspect a build, and the generated files that
must never be hand-edited. The `--json` form reports `root` and `written`.

## agent-init

```bash
fus agent-init --root my-site
fus agent-init --root my-site --json
```

Adds the managed Fus block to an existing site's `AGENTS.md`, or refreshes it
in place. Text outside the `<!-- BEGIN FUS AGENTS -->` and
`<!-- END FUS AGENTS -->` markers is left alone. A file with a BEGIN marker but
no END marker is refused rather than duplicated. The JSON form reports
`changed`, so a CI job can tell whether the managed instructions were stale.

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
cannot erase the sources. A configuration file that exists but cannot be parsed
is refused too, instead of falling back to defaults and deleting paths the
config never named.

## help

```bash
fus help
fus help check
```

`fus help TOPIC` prints the usage of one command and exits `0`. A topic that is
not a command prints the hint and exits `1`: a script asking for help that does
not exist should not look like success.

## Global options

| Option | Default | Applies to | Meaning |
| --- | --- | --- | --- |
| `--root DIR` | `.` | every command | Site root directory |
| `--dest DIR` | config `dest` | build, run, serve, check, clean | Output directory override |
| `--config FILE` | `fus.config.yaml` | build, run, serve, check, clean | Config file override; `.json` also accepted |
| `--port N` | `8000` | run, serve | HTTP listen port |
| `--explain PATH` | off | pages | Explain one source path (relative to `srcDir`) instead of listing all files |
| `--json` | off | build, check, version, clean, init, agent-init, pages, snapshot, diff, theme eject | One compact JSON object on stdout |
| `--force` | off | build, run, serve, init, theme eject | Ignore the incremental cache; for `init` and `theme eject`, overwrite the target |
| `--drafts` | off | build, run, serve, check | Include pages with `draft: true` |
| `--no-render` | off | check | Skip the in-memory render; structural checks only |
| `--cache`, `--output` | both on | clean | Delete one side only: `--cache` keeps the output, `--output` keeps the cache |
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
