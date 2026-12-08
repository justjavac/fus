---
title: Introducing Fus
description: A native MoonBit static site generator — and why the boring parts are the point.
layout: post
nav: blog
date: 2026-12-01
reading_time: 4
tags: [moonbit, ssg, design]
---
Most static site generators have grown into application frameworks. You install
a runtime, a package manager, several hundred transitive dependencies, and a
plugin for the thing you actually wanted: turning Markdown into HTML.

Fus goes the other way. It is a single native binary that reads a directory and
writes a directory. The pipeline has eight stages, the public API is one facade
package, and the whole thing builds this site in a few milliseconds.

## Why MoonBit

MoonBit compiles to native code with a small runtime, and its toolchain treats
warnings as errors by default. That combination is a good fit for a build tool:
fast startup, predictable memory behaviour, and a compiler that refuses to let
sloppy code through.

It also means `fus` has no package manager of its own. There is no `node_modules`
in your site, no lockfile to update, and no ecosystem breakage when a dependency
publishes a major version on a Friday.

## The data model

Pages are files, layouts are templates, `_data` is data, and a generator is a
function over the output. The build keeps that shape on purpose and leaves out
remote imports, a plugin registry with network access, and a dev server that has
to run JavaScript.

The pipeline reads, in order:

```text
config → templates → data → scan → collections → render → assets → generators
```

Each stage is a package, and dependencies point one way only. Adding a data
format means registering a parser; adding a template engine means constructing a
`TemplateEngine` value. The build loop does not know what YAML or Jinja is.

## What it does not do

- **No client-side JavaScript.** Output is HTML, CSS and files you copied.
- **No hydration, no islands, no partials over the wire.** If a page needs
  interactivity, that is your script, not the generator's problem.
- **No remote content.** Content is on disk, which is what makes incremental
  builds cheap and reproducible.
- **No theme marketplace.** A layout is a file. Copy it, change it, own it.

## What it does do

Incremental builds hash each page against its front matter, body, layout and the
shared data tree, so an untouched page is not even rendered. `fus run` serves the
output directory and rebuilds on save. `fus check` validates the same scanner the
build uses, which means it cannot disagree with a real build.

Multi-language sites are a config block plus language folders: URLs get a prefix,
`page.strings` merges translation catalogues, and collections are filtered per
language so `/blog/` and `/zh/blog/` never mix.

## Where it goes next

The roadmap is deliberately short: incremental watching, a `--serve` mode for
`check`, and more data formats. If you want something bigger — MDX, an image
pipeline, a CMS bridge — the registries are public and the facade is one import.

```bash
git clone https://github.com/justjavac/fus
cd fus && moon build --target native --release
```

That is the whole install story.
