# Fus — MoonBit 静态站点生成器

[English](../../README.md) | **简体中文** | [日本語](README.ja.md) | [Français](README.fr.md) | [Deutsch](README.de.md)

Fus 是一个原生 MoonBit 静态站点生成器。它用一个可执行文件把 Markdown、模板和数据渲染成纯 HTML；构建与开发服务器共用同一条管线，预览的就是要发布的内容。名字取自龙吼 *Fus Ro Dah* —— 不卸之力。

**[fus.justjavac.com](https://fus.justjavac.com)**：安装说明、完整手册，以及用 Fus 自己构建的项目站点。

## 优点

- **快**：单趟构建，内容哈希缓存，没有变化就不写磁盘。
- **完整**：CommonMark + GFM、Jinja2 与 Liquid 双模板引擎、布局链、include、数据文件、集合与分页。
- **面向 AI**：输出 `llms.txt` / `llms-full.txt` 与结构化元数据，结果是代理可以直接读取的静态文件。
- **主题与多语言**：主题提供默认值，站点文件逐层覆盖；语言目录和翻译表由配置生成。
- **可嵌入**：核心是库，CLI 只是薄封装。

## 安装

需要 [MoonBit 工具链](https://www.moonbitlang.com/download/)，不需要 Node.js；Fus 就是一个原生二进制。

```bash
moon install justjavac/fus
```

该命令会编译已发布的包，并把 `fus` 放进 `PATH`。也可以从源码编译：

```bash
git clone https://github.com/justjavac/fus
cd fus
moon build --target native --release
```

把 `_build/native/release/build/fus.exe` 放进 `PATH`，或者直接使用该路径。

作为库使用时，在 `moon.pkg` 中导入：

```mbt nocheck
// moon.pkg
import { "justjavac/fus/api" @api }
```

## 使用

```bash
fus init my-site                       # 生成示例站点
fus theme eject --root my-site         # 可选：把内置主题落成可编辑的文件
fus check --root my-site               # 构建前只读校验
fus run --root my-site --port 8000     # 构建、预览并监听变更
fus build --root my-site               # 输出到 my-site/_site/
```

页面就是带 front matter 的 Markdown 文件：

```markdown
---
title: Hello
layout: base
---
# Hello Fus
```

作为库调用：

```mbt nocheck
async fn main {
  let opts = @api.make_options("my-site", None, None, false, false, true)
  let result = @api.build_site(opts)
  println("built \{result.pages} pages")
}
```

## 面向 Agent 的指南

Fus 可以完全无头驱动：agent 需要的命令都输出 JSON、失败时退出码非 0，并且从不启动服务器。

先读 [docs/SKILL.md](../SKILL.md)——它是 CLI 手册的索引，其中[命令](../references/commands.md)与[配置](../references/configuration.md)两章是权威依据，不要猜选项名或配置键名。修改 Fus 本身所需的技能在 [skills/](../../skills/) 下。

为站点写入规则：`fus agent-init --root my-site` 会把受管块写进该站点的 `AGENTS.md`（`fus init` 会为新站点做同样的事）。

工作流程：

1. 只改源文件：`content/`、`_layouts/`、`_includes/`、`_data/`、`static/` 和 `fus.config.yaml`。不要手改 `_site/` 或 `.fus-cache/`，需要重置时用 `fus clean`。
2. 用 `fus check --root my-site --json` 校验，有错误退出 1。它会在内存中渲染，只想做结构检查时加 `--no-render`。
3. 用 `fus build --root my-site --json` 构建。`0 writes, N cached` 表示成功，而不是什么都没跑。
4. 用 `fus pages --root my-site --explain path.md --json` 查明页面为何缺失。路径相对于 `srcDir`，没有匹配文件时退出 1。
5. 用 `fus snapshot --root my-site base.json` 与改动后的 `fus diff --root my-site base.json` 证明改动效果，有任何差异时 `diff` 退出 1。

```bash
fus check --root my-site --json        # 检查结果；有错误退出 1
fus pages --root my-site --json        # 每个被扫描文件及其跳过原因
fus build --root my-site --json        # 页面、写入、缓存
fus snapshot --root my-site base.json  # 为每个生成文件记录哈希
fus diff --root my-site base.json      # 有任何变化即退出 1
```

`check`、`build`、`pages`、`snapshot`、`diff`、`init`、`agent-init`、`clean`、`theme eject` 和 `version` 都接受 `--json`：stdout 输出单个紧凑 JSON 对象，退出码含义不变。不要为了查看构建结果而启动 `serve` 或 `run`。

也可以选择把手册安装为技能：`npx skills add justjavac/fus --skill fus`。

## 更多文档

- [完整手册](../../site/content/zh/docs/index.md)：命令、配置、Markdown、模板、主题、多语言、SEO / GEO、AI 与性能。
- [README.mbt.md](../../README.mbt.md)：MoonBit 生态的快速上手版。
- [docs/SKILL.md](../SKILL.md)：面向 Agent 的索引；[AGENTS.md](../../AGENTS.md)：维护者指南。

## 许可

[MIT](../../LICENSE)
