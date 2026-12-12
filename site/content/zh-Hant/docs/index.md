---
title: 快速開始
description: 安裝 Fus、產生網站骨架、設定、撰寫內容、檢查並部署產物——完整的第一次工作流程。
layout: doc
nav: docs
doc: start
---
# 快速開始

Fus 是原生的 MoonBit 靜態網站產生器。一個執行檔掃描目錄、轉譯 Markdown 與樣板、
複製資源，且只寫入有變動的檔案。本頁帶你走完從空目錄到上線的完整路徑。

## 需求

- [MoonBit 工具鏈](https://www.moonbitlang.com/download/)——Fus 只支援原生目標。
- 一個終端機。不需要 Node.js，也不需要套件管理器。

## 1. 安裝

```bash
moon install justjavac/fus
```

這會下載已發佈的套件、建置執行檔，並把 `fus` 放進你的 `PATH`（位於 `~/.moon/bin`）。
如果想從原始碼建置：

```bash
git clone https://github.com/justjavac/fus
cd fus
moon build --target native --release
```

執行檔會出現在 `_build/native/release/build/fus.exe`。把它複製到 `PATH` 上的任何
位置；以下範例都假設指令名為 `fus`。

```bash
fus --version
fus help
```

## 2. 產生網站骨架

```bash
fus init my-site
cd my-site
fus run --port 8000
```

`init` 會寫出一個可運作的網站：一個版面槽位、一個 include、一個資料檔，以及帶分頁的
Markdown 頁面。文件外殼、樣式表與 SEO 標籤來自內建主題。`run` 會先建置一次、提供輸出
目錄，然後監看變更：

```text
Built 5 pages, 1 paginated, 1 assets in 2 ms (7 writes, 0 cached)
Serving my-site/_site at http://127.0.0.1:8000
[fus] rebuilt 5 pages in 1 ms
```

打開 `http://127.0.0.1:8000/`，修改 `content/` 下的任何東西，然後重新整理。

## 3. 設定網站

編輯 `fus.config.yaml`。一份完整的起點：

```yaml
site:
  title: My Site
  description: Notes about MoonBit and static sites
  url: https://example.com

srcDir: content
dest: _site
layouts: _layouts
includes: _includes
dataDir: _data
static: static
layout: base
permalink: /:path/

i18n:
  default: en
  languages: [en, zh]
  names:
    en: English
    zh: 中文
```

`site` 在樣板中是 `site`，`_data` 下的檔案是 `data`，原始設定則是 `config`。內建
產生器會在頁面旁寫出 `sitemap.xml`、`robots.txt`、`llms.txt` 與 `llms-full.txt`，
用 `generate` 可以關掉其中任何一個。所有鍵值請見[設定](configuration/)。

## 4. 新增槽位與 include

內建主題已經用 `base` 包住每個頁面：`<html>`、帶 canonical、Open Graph 與 JSON-LD 的
`<head>`、頁首、頁尾、分頁連結與樣式表。你要做的是往上加，而不是整個替換——
`_layouts/head.jinja` 就是加 `<head>` 標籤的槽位：

{% raw %}
```jinja
{% if data.site.author %}<meta name="author" content="{{ data.site.author }}">
{% endif %}
<link rel="alternate" type="application/rss+xml" href="{{ page.root | safe }}/feed.xml">
```
{% endraw %}

`{% raw %}{{ body }}{% endraw %}` 是版面裡可用的轉譯後頁面。`page` 存放 front matter 與衍生值，例如
`page.url`、`page.lang`、`page.langs`、`page.strings`、`page.root`；分頁頁面還有頂層的
`pagination` 物件。`_includes/header.jinja` 可以用 `page.langs` 畫出語言切換器：

{% raw %}
```jinja
<nav>
{% for item in page.langs %}
  <a href="{{ item.url }}"{% if item.active %} aria-current="true"{% endif %}>{{ item.name }}</a>
{% endfor %}
</nav>
```
{% endraw %}

寫 `_layouts/base.jinja` 會替換整個外殼，包括 `<head>`。確實需要這層控制時，從
`fus theme eject` 產生的副本改起：它讀 `page.seo`，canonical、Open Graph 與 JSON-LD
仍然有效。見[主題](theme/)。

## 5. 加入資料

`_data/` 下的檔案會變成 `data.<path>`。YAML、JSON、TOML、INI、CSV 與 TSV 都支援，
巢狀目錄會變成巢狀物件：

```yaml
# _data/nav/links.yaml
home: Home
docs: Docs
```

CSV 檔就是一份表格：表頭列決定欄位名，之後每列一個物件。`_data/people.csv` 即
`data.people`，每項帶 `name`、`role` 等欄位：

```csv
name,role
Ada,engineer
Bob,writer
```

{% raw %}
```jinja
<ul>
{% for person in data.people %}
  <li>{{ person.name }} — {{ person.role }}</li>
{% endfor %}
</ul>
```
{% endraw %}

{% raw %}
```jinja
<a href="/">{{ data.nav.links.home }}</a>
```
{% endraw %}

## 6. 撰寫頁面

頁面就是 `content/` 裡的一個檔案。front matter 設定中介資料；本文依副檔名是 Markdown、
Jinja 或 Liquid。

```markdown
---
title: Hello Fus
description: My first page
date: 2026-12-01
tags: [moonbit, ssg]
---
## Hello

Fus turns this into HTML, adds an `id` to the heading and highlights code blocks.
```

多語言網站請把相同路徑放進各語言目錄：`content/en/about.md` → `/about/`，
`content/zh/about.md` → `/zh/about/`。URL、翻譯對照表、集合與 `page.langs` 都會自動
推導。

頁面可以宣告集合與每頁筆數，用來產生彙整頁：

```yaml
---
title: Blog
collectionSrc: blog
paginate: 5
---
```

{% raw %}
```jinja
{% for post in pagination.pages %}
  <a href="{{ post.url }}">{{ post.title }}</a>
{% endfor %}
```
{% endraw %}

## 7. 檢查、建置與部署

`check` 與 `build` 共用同一個掃描器，所以能在發佈前抓到設定、版面、include 與 permalink
的錯誤；有錯誤時結束碼為 `1`。

```bash
fus check --root my-site
fus build --root my-site
# Built 7 pages, 1 paginated, 2 assets in 18 ms (10 writes, 0 cached)
fus build --root my-site
# Built 7 pages, 1 paginated, 2 assets in 3 ms (0 writes, 10 cached)
```

把 `_site/` 上傳到任何靜態主機即可。GitHub Actions 的工作可以短到這樣：

```yaml
- run: moon build --target native --release
- run: _build/native/release/build/fus.exe check --root .
- run: _build/native/release/build/fus.exe build --root .
- uses: actions/upload-artifact@v4
  with:
    path: _site
```

## 專案結構

| 路徑 | 用途 |
| --- | --- |
| `fus.config.yaml` | 網站中介資料、目錄、permalink、產生器、語言 |
| `content/` | 頁面：Markdown、HTML、Jinja 或 Liquid |
| `_layouts/` | 版面，以檔名指定 |
| `_includes/` | 以 `{% raw %}{% include "name" %}{% endraw %}` 使用的片段 |
| `_data/` | YAML / JSON / TOML / INI / CSV / TSV，暴露為 `data.*` |
| `static/` | 原樣複製到輸出根目錄的檔案 |
| `_site/` | 產生的輸出——不要手動編輯 |
| `.fus-cache/` | 增量快取清單 |

## 接下來

- [AI 原生](ai/)——為什麼 Fus 適合代理，以及可用的提示詞。
- [指令](commands/)——每個指令與參數。
- [設定](configuration/)——完整的鍵值清單。
- [Markdown 與高亮](markdown/)——轉譯器支援與 CSS 類別。
- [多語言網站](i18n/)——一次建置，多種語言。
- [SEO 與 GEO](seo/)——中介資料、結構化資料與 `llms.txt`。
- [效能](performance/)——建置與執行時期的數字。
