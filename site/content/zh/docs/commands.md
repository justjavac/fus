---
title: 命令
description: build、run、serve、check、init、clean、help 与 version，以及它们接受的参数。
layout: doc
nav: docs
doc: commands
---
# 命令

一个可执行文件，八个命令。`build` 是默认命令，不带参数运行时就是构建当前目录。

| 命令 | 作用 |
| --- | --- |
| `build` | 渲染页面、拷贝资源，只写变化的文件 |
| `run` | 构建后启动服务器并监听变化，最常用的预览方式 |
| `serve` | 与 `run` 同一套实现，给脚本用的名字 |
| `check` | 只读校验配置、布局、include、permalink 与草稿 |
| `init [DIR]` | 生成一份完整的示例站点 |
| `clean` | 删除输出目录与增量缓存 |
| `theme eject [DIR]` | 把内置主题导出到 `DIR`（默认 `themes/fus`） |
| `help [CMD]` | 命令列表，或某个命令的用法 |
| `version` | 打印版本号 |

## 参数

| 参数 | 默认 | 适用命令 | 含义 |
| --- | --- | --- | --- |
| `--root DIR` | `.` | 全部 | 站点根目录 |
| `--dest DIR` | 配置里的 `dest` | build, run, serve, check, clean | 覆盖输出目录 |
| `--config FILE` | `fus.config.yaml` | build、run、serve、check、clean | 覆盖配置文件 |
| `--port N` | `8000` | run, serve | HTTP 端口 |
| `--force` | 关 | build, run, serve | 忽略增量缓存 |
| `--drafts` | 关 | build, run, serve, check | 包含 `draft: true` 的页面 |
| `-q`, `--quiet` | 关 | build | 不打印构建摘要 |

## build

```bash
fus build --root my-site
# Built 7 pages, 1 paginated, 2 assets in 3 ms (10 writes, 0 cached)
```

每个页面都会和它的 front matter、正文、布局以及共享数据一起做哈希。只有哈希
变化的页面会被重新渲染和写入，所以未改动的站点第二次构建几乎不做 I/O。

## run 与 serve

```bash
fus run --root my-site --port 8000
```

`run` 先构建一次，然后在输出目录上启动 HTTP 服务器，同时监听站点根目录。任何
改动都会触发增量构建：

```text
[fus] rebuilt 7 pages in 2 ms
```

监听会忽略配置的输出目录、`.fus-cache` 与 `_build`，生成的文件不会造成重建死循环。
站点根目录下的其他目录仍会被监听；内容扫描另有 `ignore` 选项控制跳过哪些路径。

| 请求 | 返回文件 |
| --- | --- |
| `/` | `_site/index.html` |
| `/docs/` | `_site/docs/index.html` |
| `/style.css` | `_site/style.css` |
| 其他 | `404 Not Found` |

`serve` 与 `run` 是同一套实现，只是名字更适合脚本。

## check

```bash
fus check --root my-site
# warning: content/blog/wip.md: draft, excluded unless --drafts is passed
# Checked 7 pages, 2 assets: 0 errors, 1 warnings
```

`check` 与构建共用扫描器，permalink 与忽略规则不会和真实构建产生偏差。发现
错误时退出码为 1，可以直接当作 CI 门禁。

## init

```bash
fus init my-site
```

生成目录、配置、两个布局、一个 include、一个数据文件、五个 Markdown 页面和
一份样式表。只有内容不同才重写，因此 `init` 可以重复执行。

## theme eject

```bash
fus theme eject                  # themes/fus/
fus theme eject themes/mine
fus theme eject --force          # 覆盖你已经改过的文件
```

```text
themes/fus/
├── _layouts/base.jinja
├── _layouts/post.jinja
└── static/style.css
```

文件落在 `layouts` 与 `static` 指向的位置。磁盘上的主题目录优先于内置主题，所以下次构建
就会用这份副本，不需要改配置。已存在的文件默认保留，加 `--force` 才会覆盖。

## clean

```bash
fus clean                 # 输出 + 缓存
fus clean --output        # 保留缓存
fus clean --cache         # 保留输出
```

内容源文件永远不会被删除。

## 退出码

成功为 `0`；命令失败或 `check` 发现错误为 `1`。
