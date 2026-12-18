# Fus — a static site generator for MoonBit

**English** | [简体中文](docs/i18n/README.zh-CN.md) | [日本語](docs/i18n/README.ja.md) | [Français](docs/i18n/README.fr.md) | [Deutsch](docs/i18n/README.de.md)

Fus is a native static site generator for [MoonBit](https://www.moonbitlang.com/).
It turns Markdown, templates and data into plain HTML with a single executable.
The build pipeline and the dev server share one code path, so what you preview is
what you publish. The name comes from the dragon shout *Fus Ro Dah* — "Unrelenting
Force".

**[fus.justjavac.com](https://fus.justjavac.com)** — installation, the full
manual, and the project site, built with Fus itself.

## For agents

If you are an agent working on a Fus site, this section is the contract: every
command you need is non-interactive, returns JSON and never starts a server.

**Install and read first.** One native binary, no Node.js:

```bash
moon install justjavac/fus
```

From a checkout, prefix every command below with `moon run src --` instead of
`fus`.

- Read [docs/SKILL.md](docs/SKILL.md) — the index to the CLI manual. Its
  [commands](docs/references/commands.md) and
  [configuration](docs/references/configuration.md) chapters are authoritative:
  do not guess flag names or config keys. Unknown options exit 1; unknown config
  keys are silently ignored.
- Optional: install the manual as a skill with
  `npx skills add justjavac/fus --skill fus`.
- Skills for changing Fus itself (not for building a site) live under
  [skills/](skills/).

**Write the rules into the site.** `fus agent-init --root my-site` inserts or
refreshes the managed block between `<!-- BEGIN FUS AGENTS -->` and
`<!-- END FUS AGENTS -->` in the site's `AGENTS.md`, leaving text outside the
markers alone and refusing a file with only one marker. `fus init` does this for
a new site.

**Working loop.**

1. **Inspect inputs.** `fus pages --root my-site --explain path.md --json`
   answers whether a source file is scanned and, if not, why. The path is
   relative to `srcDir`, and the command exits 1 when no file matches.
2. **Edit sources only** — `content/`, `_layouts/`, `_includes/`, `_data/`,
   `static/` and `fus.config.yaml`. Never hand-edit `_site/` or `.fus-cache/`;
   use `fus clean` to reset them (it refuses a `dest` that points at the site
   root or a source directory).
3. **Validate.** `fus check --root my-site --json` exits 1 on errors and writes
   nothing. It renders the site in memory; add `--no-render` for a
   structural-only pass that cannot catch template errors.
4. **Build.** `fus build --root my-site --json` reports counts and writes.
   `0 writes, N cached` means success, not that nothing ran. `check` is the
   reliable template gate: `build` only reports template errors for pages it
   rendered in that run.
5. **Prove the change.** `fus snapshot --root my-site base.json` before and
   `fus diff --root my-site base.json` after; `diff` exits 1 when any file was
   added, removed or changed. Snapshot paths are relative to the current
   directory, not the site root, and `diff` without a file reads
   `.fus-snapshot.json`.

Never start `fus serve` or `fus run` just to inspect a build. They block on a
server; `pages`, `check` and `build` answer without one.

**JSON contract.** `--json` is accepted by `check`, `build`, `pages`,
`snapshot`, `diff`, `init`, `agent-init`, `clean`, `theme eject` and `version`.
Each prints one compact JSON object on stdout and keeps the same exit codes as
without `--json`. Failures use one shape:
`{"command":"pages","ok":false,"error":"..."}`. Warnings never fail a command.

```json
{"command":"check","ok":true,"errors":0,"warnings":0,"pages":5,"assets":1,"issues":[]}
{"command":"build","ok":true,"pages":5,"generated":1,"assets":1,"writes":0,"cached":7,"elapsed_ms":8,"warnings":[],"template_errors":[]}
```

| Command | Answers | JSON fields beside `command` and `ok` | Exits 1 when |
| --- | --- | --- | --- |
| `check` | Is the site valid? | `errors`, `warnings`, `pages`, `assets`, `issues` (`{level, message}`) | any error |
| `pages` | Was each file scanned, and why not? | `root`, `count`, `pages` (`src`, `path`, `dest`, `url`, `lang`, `collection`, `page`, `skip`, `reason`, `reasons`); with `--explain`: `explain`, `found`, `config` | `--explain` matches no file |
| `build` | What did the build do? | `pages`, `generated`, `assets`, `writes`, `cached`, `elapsed_ms`, `warnings`, `template_errors` | the config is missing, empty or unparsable |
| `snapshot` | What is the current output? | printed: `root`, `dest`, `count`, `files` (`path`, `hash`, `meta` with `title`, `canonical`, `hreflang`, `json_ld`, `template_error` for HTML); written to a file: `path`, `count` | there is no output yet (run `build` first) |
| `diff` | What changed since the baseline? | `baseline`, `added`, `removed`, `changed` (`path`, `before`, `after`) | anything was added, removed or changed |

`init` and `theme eject` exit 1 when they keep an existing target without
`--force`; `clean` exits 1 when it refuses a dangerous `dest`; `version` always
exits 0.

**Source vs generated.** Edit `content/`, `_layouts/`, `_includes/`, `_data/`,
`static/` and `fus.config.yaml`. Treat `_site/`, `.fus-cache/` and the managed
block in `AGENTS.md` as Fus-owned: `fus clean` removes the first two,
`fus agent-init` refreshes the block.

## Advantages

- **Fast** — single-pass builds, content-hash cache, zero writes when nothing changed.
- **Complete** — CommonMark + GFM, Jinja2 and Liquid, layouts, includes, data, collections and pagination.
- **AI-ready** — every command has a `--json` form, `fus agent-init` writes site rules into `AGENTS.md`, and the output ships `llms.txt` / `llms-full.txt`.
- **Themes and i18n** — themes provide defaults that the site overrides; languages and translation tables come from the config.
- **Embeddable** — the core is a library; the CLI is a thin wrapper around it.

## Install

Requires the [MoonBit toolchain](https://www.moonbitlang.com/download/). No Node.js; Fus is one native binary.

```bash
moon install justjavac/fus
```

That builds the published package and puts `fus` on your `PATH`. To build from
source instead:

```bash
git clone https://github.com/justjavac/fus
cd fus
moon build --target native --release
```

Put `_build/native/release/build/fus.exe` on your `PATH`, or call that path directly.

To use Fus as a library, import it in your package:

```text
// moon.pkg
import {
  "justjavac/fus/api",
}
```

## Usage

```bash
fus init my-site                       # scaffold a site
fus theme eject --root my-site         # optional: own the theme's files
fus check --root my-site               # validate before building
fus run --root my-site --port 8000     # build, serve and watch
fus build --root my-site               # output: my-site/_site/
```

A page is a Markdown file with front matter:

```markdown
---
title: Hello
layout: base
---
# Hello Fus
```

As a library:

```mbt nocheck
async fn main {
  let opts = @api.make_options("my-site", None, None, false, false, true)
  let result = @api.build_site(opts)
  println("built \{result.pages} pages")
}
```

## Documentation

- [Manual](site/content/en/docs/index.md) — commands, configuration, Markdown, templates, themes, i18n, SEO / GEO, AI and performance.
- [README.mbt.md](README.mbt.md) — quick start for the MoonBit ecosystem (the `moon.mod` readme).
- [docs/SKILL.md](docs/SKILL.md) — index for agents; [AGENTS.md](AGENTS.md) — maintainer notes.

## License

[MIT](LICENSE)
