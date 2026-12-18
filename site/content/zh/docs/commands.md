---
title: 命令
description: build、run、serve、check、init、clean、help 与 version，以及它们接受的参数。
layout: doc
nav: docs
doc: commands
---
# 命令

一个可执行文件，一套命令。`build` 是默认命令，不带参数运行时就是构建当前目录。

| 命令 | 作用 |
| --- | --- |
| `build` | 渲染页面、拷贝资源，只写变化的文件 |
| `run` | 构建后启动服务器并监听变化，最常用的预览方式 |
| `serve` | 与 `run` 同一套实现，给脚本用的名字 |
| `check` | 只读校验配置、布局、include、链接与模板；在内存中渲染，不写文件 |
| `pages` | 列出扫描到的页面、URL 与跳过原因 |
| `snapshot [FILE]` | 为生成的文件记录哈希，供之后比较 |
| `diff [BASELINE]` | 与快照比较；有差异时退出码 1 |
| `init [DIR]` | 生成一份完整的示例站点 |
| `agent-init` | 在 `AGENTS.md` 中插入或更新受管的 agent 段落 |
| `theme eject [DIR]` | 把内置主题写成可编辑的文件 |
| `clean` | 删除输出目录与增量缓存 |
| `help [CMD]` | 命令列表，或某个命令的用法 |
| `version` | 打印版本号；`--json` 输出 `{ command, ok, version }` |

## 参数

| 参数 | 默认 | 适用命令 | 含义 |
| --- | --- | --- | --- |
| `--root DIR` | `.` | 全部 | 站点根目录 |
| `--dest DIR` | 配置里的 `dest` | build, run, serve, check, clean | 覆盖输出目录 |
| `--config FILE` | `fus.config.yaml` | build、run、serve、check、clean | 覆盖配置文件 |
| `--port N` | `8000` | run, serve | HTTP 端口 |
| `--explain PATH` | 关 | pages | 只解释一个源文件（相对于 `srcDir`），而不是列出全部 |
| `--json` | 关 | build、check、version、clean、init、agent-init、pages、snapshot、diff、theme eject | 在 stdout 输出单行 JSON |
| `--force` | 关 | build, run, serve, init | 忽略增量缓存；对 `init` 表示覆盖已有站点 |
| `--drafts` | 关 | build, run, serve, check | 包含 `draft: true` 的页面 |
| `--no-render` | 关 | check | 跳过内存渲染，只做结构检查 |
| `--cache`、`--output` | 都删 | clean | 只删一侧：`--cache` 保留输出，`--output` 保留缓存 |
| `-q`, `--quiet` | 关 | build | 不打印构建摘要 |

## build

```bash
fus build --root my-site
# Built 7 pages, 1 paginated, 2 assets in 3 ms (10 writes, 0 cached)
fus build --root my-site --json
# {"command":"build","ok":true,"pages":7,"generated":1,"assets":2,"writes":0,"cached":10,"elapsed_ms":3,"warnings":[],"template_errors":[]}
```

每个页面都会和它的 front matter、正文、布局以及共享数据一起做哈希。只有哈希
变化的页面会被重新渲染和写入，所以未改动的站点第二次构建几乎不做 I/O。

`assets` 统计的是站点应有资源数——站点 `static/`、主题的静态文件和内置样式表——
所以缓存重建时它不变；本次真正做了多少事看 `writes`。`check --json` 报的是同一个数。

`FUS_DEBUG=1` 会逐阶段打印耗时。从“构建很慢”到“该看哪段代码”，这些标签是最快的路径：

```text
config loaded → loading layouts → loading data → computing cache →
rendering pages → pagination → assets → alternate outputs → generators →
removing stale outputs → writing manifest
```

## run 与 serve

```bash
fus run --root my-site --port 8000
```

`run` 先构建一次，然后在输出目录上启动 HTTP 服务器，同时监听站点根目录。每一批事件都会先被判断再决定做什么：

```text
[fus] rebuilt 7 pages in 2 ms
[fus] copied 1 asset(s); no rebuild needed
```

到达不了输出的改动——编辑器的 swap 文件、`.git` 的索引、`node_modules`——什么都不做。
改动静态文件时只把它拷到对应的输出路径；打开 `assetHash` 或 `imageDimensions` 时会退回
完整构建，因为页面会用到文件的名字或固有尺寸。其余改动走增量缓存构建。

监听会忽略配置的输出目录、`.fus-cache`、`_build`、`node_modules`、`.git`、`.hg` 与
`.svn`。内容扫描另有 `ignore` 选项，它控制的是另一份名单。

| 请求 | 返回文件 |
| --- | --- |
| `/` | `_site/index.html` |
| `/docs/` | `_site/docs/index.html` |
| `/style.<hash>.css` | `_site/style.<hash>.css` |
| 其他 | `404 Not Found` |

`serve` 与 `run` 是同一套实现，只是名字更适合脚本。

## check

```bash
fus check --root my-site
# warning: content/blog/wip.md: draft, excluded unless --drafts is passed
# Checked 7 pages, 2 assets: 0 errors, 1 warnings
fus check --root my-site --json
# {"command":"check","ok":true,"errors":0,"warnings":1,"pages":7,"assets":2,"issues":[{"level":"warning","message":"..."}]}
```

`check` 与构建共用扫描器，permalink 与忽略规则不会和真实构建产生偏差。它还会
检查 Markdown 与 HTML 中的站内断链，忽略代码示例和外部 URL。发现错误时退出码
为 1，可以直接当作 CI 门禁。

模板编译失败不会抛错：引擎会往页面里写一段 `<!-- template error -->` 注释，构建照常
把它写出去，只给一条警告。因此 `check` 还会在内存里把站点渲染一遍——同样的数据、
同样的集合、同样的引擎——只是不写任何文件，并按文件逐个报错。它不会写 `_site`、
不会写 `.fus-cache`、也不会删除文件。这一遍渲染是 `check` 耗时接近一次无缓存构建的原因；
`--no-render` 可以退回只做结构检查的快速模式。

## 面向 agent 的命令

`pages`、`snapshot` 和 `diff` 让构建过程可检查，无需启动开发服务器。三者都支持
`--json`；`pages --explain PATH` 还会给出某个文件被纳入或跳过的配置依据。

```bash
fus pages --root my-site --json
fus pages --root my-site --explain drafts/wip.md --json
fus snapshot --root my-site base.json
fus diff --root my-site base.json --json
```

快照为每个生成文件保存哈希，并记录 HTML 的 `title`、`canonical`、`hreflang`、
`json_ld` 和 `template_error`。快照路径相对于当前目录。`diff` 在文件新增、删除或
改变时退出码为 1，代理和 CI 都能据此证明一次改动到底改了什么。加 `--json` 返回
三个带哈希的数组；不加则每个差异文件一行，并给出把当前输出接受为新基线的
`snapshot` 命令。

`--explain` 的参数相对于 `srcDir`（写 `drafts/wip.md`，不是
`content/drafts/wip.md`）。匹配不到任何文件时退出码为 1，而不是返回空列表：
“没有这个文件”和“没有被跳过的文件”是两个不同的答案。

`fus agent-init --root my-site` 会把这些规则写进 `AGENTS.md` 的受管段落；
`fus init` 为新站点写入同样的段落。`BEGIN`/`END` 标记之外的内容不会被改动。

## init

```bash
fus init my-site
```

生成目录、配置、`AGENTS.md`、一个布局槽位（`_layouts/head.jinja`）、一个 include、
一个数据文件和五个 Markdown 页面。站点由内置主题渲染，因此开箱即有文档骨架、样式表与 SEO 标签；
这个槽位演示如何只增加其中一块，而不替换整个骨架。已有站点会被保留，除非传入
`--force`；使用 `--force` 时，只有内容不同才重写。

## theme eject

```bash
fus theme eject            # 写到 themes/fus
fus theme eject my-theme   # 写到 my-theme
```

把编译进二进制的主题写成 `DIR`（默认 `themes/fus`）下的文件：`_layouts/base.jinja`、
`post.jinja`、`head.jinja`、四个 include 槽位、`static/style.css` 与一份 `README.md`。
这是一份副本而非链接：Fus 会继续改进编译版主题，这些文件不会跟着变。升级时把它
eject 到空目录再 `diff -r`。`DIR` 非空时默认保留，只有 `--force` 才覆盖。

## clean

```bash
fus clean                 # 输出 + 缓存
fus clean --output        # 保留缓存
fus clean --cache         # 保留输出
```

内容源文件永远不会被删除：`dest` 指向站点根或源文件目录时会被拒绝。

## 退出码

成功为 `0`；命令失败或 `check` 发现错误为 `1`。`fus help` 遇到不存在的主题也算失败，
这样脚本里的拼写错误不会被当成成功。
