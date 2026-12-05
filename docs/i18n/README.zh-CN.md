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
moon install justjavac/fus/fus
```

该命令会编译已发布的包，并把 `fus` 放进 `PATH`。也可以从源码编译：

```bash
git clone https://github.com/justjavac/fus
cd fus
moon build --target native --release
```

把 `_build/native/release/build/fus/fus.exe` 放进 `PATH`，或者直接使用该路径。

作为库使用时，在 `moon.pkg` 中导入：

```mbt nocheck
// moon.pkg
import { "justjavac/fus" @fus }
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
  let opts = @fus.make_options("my-site", None, None, false, false, true)
  let result = @fus.build_site(opts)
  println("built \{result.pages} pages")
}
```

## 更多文档

- [完整手册](../../site/content/zh/docs/index.md)：命令、配置、Markdown、模板、主题、多语言、SEO / GEO、AI 与性能。
- [README.mbt.md](../../README.mbt.md)：MoonBit 生态的快速上手版。
- [docs/SKILL.md](../SKILL.md)：面向 Agent 的索引；[AGENTS.md](../../AGENTS.md)：维护者指南。

## 许可

[MIT](../../LICENSE)
