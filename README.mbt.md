# Fus

**English** | [简体中文](docs/i18n/README.zh-CN.md) | [日本語](docs/i18n/README.ja.md) | [Français](docs/i18n/README.fr.md) | [Deutsch](docs/i18n/README.de.md)

A native static site generator for MoonBit. One executable turns Markdown,
templates and data into plain HTML — no Node.js runtime in the loop.

**[fus.justjavac.com](https://fus.justjavac.com)** — installation, the full
manual, and the project site, built with Fus itself.

## For agents

Read [docs/SKILL.md](docs/SKILL.md) first — it indexes the CLI manual, and its
commands and configuration chapters are authoritative. Run
`fus agent-init --root my-site` to put the rules into a site's `AGENTS.md`, edit
sources only (never `_site/` or `.fus-cache/`), validate with
`fus check --root my-site --json`, explain skipped pages with
`fus pages --root my-site --explain path.md --json`, and prove changes with
`fus snapshot` / `fus diff`. Do not start `serve` or `run` just to inspect a
build. See [README.md](README.md#for-agents) for the full loop, JSON fields and
exit codes.

## Highlights

- **Fast** — single-pass builds, content-hash cache, zero writes when nothing changed.
- **Complete** — CommonMark + GFM, Jinja2 and Liquid, layouts, includes, data, collections, pagination.
- **AI-ready** — every command has a `--json` form, `fus agent-init` writes site rules into `AGENTS.md`, and the output ships `llms.txt` / `llms-full.txt`.
- **Themes and i18n** — themes provide defaults the site overrides; languages and translation tables come from config.
- **Embeddable** — the core is a library, the CLI is a thin wrapper.

## Quick start

```bash
moon install justjavac/fus           # install the CLI
fus init my-site                       # scaffold a site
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

## Use as a library

```text
// moon.pkg
import {
  "justjavac/fus/api",
}
```

```mbt nocheck
// main.mbt
async fn main {
  let opts = @api.make_options("my-site", None, None, false, false, true)
  let result = @api.build_site(opts)
  println("built \{result.pages} pages")
}
```

Every subpackage is re-exported through `@api`; `build_site_with` accepts custom
format, page-format and template-engine registries.

## Commands

| Command | What it does |
| --- | --- |
| `fus init [dir]` | Scaffold a new site. |
| `fus theme eject [dir]` | Write the built-in theme as editable files. |
| `fus build` | Render the site into `_site/`. |
| `fus check` | Validate config, content and templates without writing. |
| `fus pages` | List scanned files, their URLs and why one was skipped. |
| `fus snapshot [file]` | Hash the generated output for later comparison. |
| `fus diff [baseline]` | Compare output with a snapshot; exit 1 on any change. |
| `fus run` | Build, serve and rebuild on change. |
| `fus serve` | Same as `run`, for scripts that name the server. |
| `fus agent-init` | Insert or refresh the managed block in `AGENTS.md`. |
| `fus clean` | Remove the output directory and cache. |
| `fus version` | Print the version. |
| `fus help` | Print the command list. |

`check`, `build`, `pages`, `snapshot`, `diff`, `init`, `agent-init`, `clean`,
`theme eject` and `version` accept `--json`: one object on stdout, the same exit
codes, and no server. That is how an agent or a CI job reads a result.
