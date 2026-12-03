---
title: Syntax highlighting without a highlighter dependency
description: How a self-contained tokenizer replaced a syntax-highlighting library, and what it costs.
layout: post
nav: blog
date: 2026-11-24
reading_time: 4
tags: [moonbit, markdown, design]
---
Highlighting a code block looks like a solved problem: add a library, configure a
theme, ship 200 KB of JavaScript. But Fus has no JavaScript runtime and no
dependency tree to hide a highlighter in, so the choice was to write one or go
without.

## The constraint

The renderer only emits HTML. A highlighter that produces `<span class="hl-kw">`
is enough; colours belong to the site's stylesheet. That reframes the problem:
we need a tokenizer, not a theme engine, and not a language server.

So the requirements were narrow:

1. Recognise the languages a MoonBit site actually uses.
2. Never lose or reorder a character.
3. Emit nothing but spans and class names.
4. Stay small enough to read in one sitting.

## How it works

A `LangSpec` describes one language: keywords, line-comment prefixes, whether
block comments exist, which quote characters open strings, and whether `key:`
pairs should be highlighted as attributes.

```moonbit
priv struct LangSpec {
  keywords : Array[String]
  line_comments : Array[String]
  block_comment : Bool
  quotes : String
  key_colon : Bool
}
```

The tokenizer walks the code once, in order:

- whitespace is copied as-is
- a line or block comment becomes one token
- a quoted run becomes `hl-str`, with backslash escapes respected
- a digit starts `hl-num`
- an identifier becomes `hl-kw`, `hl-attr`, `hl-fn` or `hl-typ` depending on
  context, and plain text otherwise
- everything else is escaped and copied

Markup gets a second small scanner, because HTML is not a C-like language: it
tracks `<tag`, attribute names, quoted values, and `<!-- -->` comments.

## Two decisions worth explaining

**HTML escaping, not sanitising.** cmark escapes code block content, so the
tokenizer first decodes `&lt;`, `&gt;`, `&quot;` and `&#39;`, tokenizes the real
text, then escapes each token again. Decoding first is what lets `hl-str` and
`hl-tag` see the actual characters.

**Unknown languages pass through.** If a fence says `kotlin` and no spec exists,
the block is escaped and emitted with no spans. A missing highlight is a cosmetic
problem; mangled code is a correctness problem.

## What it costs

- No per-token error recovery: a malformed string can swallow the rest of the
  block. Acceptable for documentation snippets, which are valid by construction.
- No semantic analysis: a function is "an identifier followed by `(`", not a
  resolved symbol. This is a highlighter, not a compiler.
- Language coverage is deliberately small. Adding a language is one `match` arm
  and a keyword list.

## The payoff

This site's Markdown page renders in about a millisecond, highlighting included.
There is no theme CSS to download beyond the ten `hl-*` rules, and the output is
readable in `view-source` because it is just spans.

```html
<span class="hl-kw">fn</span> main {
  <span class="hl-fn">println</span>(<span class="hl-str">"hello"</span>)
}
```

If you need more languages, the tokenizer is `src/highlight/highlight.mbt` and it
is roughly 650 lines, comments included.
