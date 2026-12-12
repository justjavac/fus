---
title: 快速开始
description: 安装 Fus、生成站点、配置、写内容、检查并部署——完整的第一条工作流。
layout: doc
nav: docs
doc: start
---
# 快速开始

Fus 是原生的 MoonBit 静态站点生成器。一个可执行文件扫描目录、渲染 Markdown 与模板、
拷贝资源，并且只写真正变化的文件。本文走完从空目录到部署上线的全过程。

## 环境要求

- [MoonBit 工具链](https://www.moonbitlang.com/download/)：Fus 只构建 native 目标。
- 一个终端。不需要 Node.js 或包管理器。

## 1. 安装

```bash
moon install justjavac/fus
```

该命令下载已发布的包、编译二进制，并把 `fus` 放进 `PATH`（位于 `~/.moon/bin`）。
也可以从源码编译：

```bash
git clone https://github.com/justjavac/fus
cd fus
moon build --target native --release
```

可执行文件在 `_build/native/release/build/fus.exe`。把它复制到 `PATH` 中，下面的
例子都按 `fus` 调用。

```bash
fus --version
fus help
```

## 2. 生成站点

```bash
fus init my-site
cd my-site
fus run --port 8000
```

`init` 会写出一个可运行的站点：一个布局槽位、一个 include、一个数据文件，以及带分页的
Markdown 页面。文档外壳、样式表与 SEO 标签来自内置主题。`run` 先构建，再托管输出目录并
监听文件变化：

```text
Built 5 pages, 1 paginated, 1 assets in 2 ms (7 writes, 0 cached)
Serving my-site/_site at http://127.0.0.1:8000
[fus] rebuilt 5 pages in 1 ms
```

打开 `http://127.0.0.1:8000/`，修改 `content/` 下任意文件，刷新即可。

## 3. 配置站点

编辑 `fus.config.yaml`。一份完整的起点：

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

`site` 在模板里是 `site`，`_data` 文件是 `data`，完整原始配置是 `config`。
内置生成器会和页面一起写出 `sitemap.xml`、`robots.txt`、`llms.txt` 与
`llms-full.txt`，用 `generate` 可以关掉其中任何一个。全部配置项见[配置](configuration/)。

## 4. 添加槽位与 include

内置主题已经用 `base` 包住每个页面：`<html>`、带 canonical、Open Graph 与 JSON-LD 的
`<head>`、页头、页脚、分页链接和样式表。你要做的是往上加，而不是整个替换——
`_layouts/head.jinja` 就是加 `<head>` 标签的槽位：

{% raw %}
```jinja
{% if data.site.author %}<meta name="author" content="{{ data.site.author }}">
{% endif %}
<link rel="alternate" type="application/rss+xml" href="{{ page.root | safe }}/feed.xml">
```
{% endraw %}

`{% raw %}{{ body }}{% endraw %}` 是布局里可用的渲染后正文。`page` 里是 front matter 与派生值，例如
`page.url`、`page.lang`、`page.langs`、`page.strings`、`page.root`；分页页上还有顶层的
`pagination` 对象。`_includes/header.jinja` 可以用 `page.langs` 渲染语言切换器：

{% raw %}
```jinja
<nav>
{% for item in page.langs %}
  <a href="{{ item.url }}"{% if item.active %} aria-current="true"{% endif %}>{{ item.name }}</a>
{% endfor %}
</nav>
```
{% endraw %}

写 `_layouts/base.jinja` 会替换整个外壳，包括 `<head>`。确实要这层控制时，从
`fus theme eject` 生成的副本改起：它读 `page.seo`，canonical、Open Graph 与 JSON-LD
仍然有效。见[主题](theme/)。

## 5. 添加数据

`_data/` 下的文件会变成 `data.<路径>`，支持 YAML、JSON、TOML、INI、CSV 和 TSV；
嵌套目录变成嵌套对象：

```yaml
# _data/nav/links.yaml
home: Home
docs: Docs
```

CSV 文件就是一张表：表头行决定字段名，之后每行一个对象。`_data/people.csv` 即
`data.people`，每项带 `name`、`role` 等字段：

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

## 6. 写页面

页面就是 `content/` 下的文件。front matter 提供元数据，正文按扩展名使用 Markdown、
Jinja 或 Liquid。

```markdown
---
title: Hello Fus
description: 我的第一个页面
date: 2026-12-01
tags: [moonbit, ssg]
---
## Hello

Fus 会把它变成 HTML，为标题加上 `id`，并高亮代码块。
```

多语言站点只需把相同路径放进各语言目录：`content/en/about.md` → `/about/`，
`content/zh/about.md` → `/zh/about/`。URL、翻译表、集合与 `page.langs` 自动生成。

页面可以声明集合与每页条数来生成归档：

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

## 7. 检查、构建与部署

`check` 和 `build` 共用扫描器，能在发布前发现配置、布局、include 与 permalink 的问题；
出错时退出码为 `1`。

```bash
fus check --root my-site
fus build --root my-site
# Built 7 pages, 1 paginated, 2 assets in 18 ms (10 writes, 0 cached)
fus build --root my-site
# Built 7 pages, 1 paginated, 2 assets in 3 ms (0 writes, 10 cached)
```

把 `_site/` 传到任意静态托管即可。GitHub Actions 可以很短：

```yaml
- run: moon build --target native --release
- run: _build/native/release/build/fus.exe check --root .
- run: _build/native/release/build/fus.exe build --root .
- uses: actions/upload-artifact@v4
  with:
    path: _site
```

## 项目结构

| 路径 | 用途 |
| --- | --- |
| `fus.config.yaml` | 站点元信息、目录、permalink、生成器、语言 |
| `content/` | 页面：Markdown、HTML、Jinja 或 Liquid |
| `_layouts/` | 布局，按文件名引用 |
| `_includes/` | 通过 `{% raw %}{% include "name" %}{% endraw %}` 引用的片段 |
| `_data/` | YAML / JSON / TOML / INI / CSV / TSV，暴露为 `data.*` |
| `static/` | 原样拷贝到输出根目录的文件 |
| `_site/` | 生成的产物——不要手动修改 |
| `.fus-cache/` | 增量缓存清单 |

## 下一步

- [命令](commands/)——所有命令与参数。
- [配置](configuration/)——完整的配置键。
- [Markdown 与高亮](markdown/)——渲染能力与 CSS class。
- [多语言站点](i18n/)——一次构建，多种语言。
- [SEO 与 GEO](seo/)——元数据、结构化数据与 `llms.txt`。
- [AI 原生](ai/)——为什么 Fus 适合代理，以及哪些提示词有效。
- [性能](performance/)——构建时与运行时实测。
