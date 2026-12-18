# Fus — MoonBit 静态站点生成器

[English](../../README.md) | **简体中文** | [日本語](README.ja.md) | [Français](README.fr.md) | [Deutsch](README.de.md)

Fus 是一个原生 MoonBit 静态站点生成器。它用一个可执行文件把 Markdown、模板和数据渲染成纯 HTML；构建与开发服务器共用同一条管线，预览的就是要发布的内容。名字取自龙吼 *Fus Ro Dah* —— 不卸之力。

**[fus.justjavac.com](https://fus.justjavac.com)**：安装说明、完整手册，以及用 Fus 自己构建的项目站点。

## 面向 Agent 的指南

如果你是处理 Fus 站点的 agent，本节就是约定：你需要的命令都是非交互的、输出 JSON，并且从不启动服务器。

**安装与先读什么。** 单个原生二进制，不需要 Node.js：

```bash
moon install justjavac/fus
```

在仓库检出中运行时，把下文的 `fus` 换成 `moon run src --` 即可。

- 先读 [docs/SKILL.md](../SKILL.md)——CLI 手册索引；其中[命令](../references/commands.md)与[配置](../references/configuration.md)两章是权威依据：不要猜选项名或配置键名。未知选项以退出码 1 结束；未知配置键会被静默忽略。
- 可选：`npx skills add justjavac/fus --skill fus` 把手册安装为技能。
- 修改 Fus 本身（不是构建站点）的技能在 [skills/](../../skills/) 下。

**把规则写进站点。** `fus agent-init --root my-site` 会在站点 `AGENTS.md` 的 `<!-- BEGIN FUS AGENTS -->` 与 `<!-- END FUS AGENTS -->` 之间插入或刷新受管块，不改动标记之外的文本；只有单个标记的文件会被拒绝。`fus init` 会为新站点做同样的事。

**工作流程。**

1. **检查输入。** `fus pages --root my-site --explain path.md --json` 回答某个源文件是否被扫描；若没有，原因是什么。路径相对于 `srcDir`，没有匹配文件时退出 1。
2. **只改源文件**——`content/`、`_layouts/`、`_includes/`、`_data/`、`static/` 和 `fus.config.yaml`。不要手改 `_site/` 或 `.fus-cache/`；需要重置时用 `fus clean`（当 `dest` 指向站点根或源目录时它会拒绝执行）。
3. **校验。** `fus check --root my-site --json` 有错误退出 1，且不写任何文件。它会在内存中渲染整个站点；只想做结构检查时加 `--no-render`，此时无法发现模板错误。
4. **构建。** `fus build --root my-site --json` 报告数量与写入情况。`0 writes, N cached` 表示成功，而不是什么都没跑。`check` 才是可靠的模板检查门：`build` 只针对本次实际渲染的页面报告模板错误。
5. **证明改动。** 改动前 `fus snapshot --root my-site base.json`，改动后 `fus diff --root my-site base.json`；只要有文件新增、删除或变化，`diff` 就退出 1。快照路径相对于当前目录，而不是站点根；不带文件的 `diff` 读取 `.fus-snapshot.json`。

不要为了查看构建结果而启动 `fus serve` 或 `fus run`——它们会阻塞在服务器上；`pages`、`check` 和 `build` 无需服务器即可回答。

**JSON 约定。** `check`、`build`、`pages`、`snapshot`、`diff`、`init`、`agent-init`、`clean`、`theme eject` 和 `version` 都接受 `--json`。每条命令在 stdout 输出单个紧凑 JSON 对象，退出码与不加 `--json` 时相同。失败统一为 `{"command":"pages","ok":false,"error":"..."}`。警告不会让命令失败。

```json
{"command":"check","ok":true,"errors":0,"warnings":0,"pages":5,"assets":1,"issues":[]}
{"command":"build","ok":true,"pages":5,"generated":1,"assets":1,"writes":0,"cached":7,"elapsed_ms":8,"warnings":[],"template_errors":[]}
```

| 命令 | 回答的问题 | 除 `command` 和 `ok` 外的 JSON 字段 | 退出 1 的情况 |
| --- | --- | --- | --- |
| `check` | 站点是否有效？ | `errors`、`warnings`、`pages`、`assets`、`issues`（`{level, message}`） | 存在任何错误 |
| `pages` | 每个文件是否被扫描？没被扫描的原因？ | `root`、`count`、`pages`（`src`、`path`、`dest`、`url`、`lang`、`collection`、`page`、`skip`、`reason`、`reasons`）；带 `--explain` 时还有 `explain`、`found`、`config` | `--explain` 没有匹配文件 |
| `build` | 构建做了什么？ | `pages`、`generated`、`assets`、`writes`、`cached`、`elapsed_ms`、`warnings`、`template_errors` | 配置缺失、为空或无法解析 |
| `snapshot` | 当前输出是什么？ | 打印时：`root`、`dest`、`count`、`files`（`path`、`hash`，HTML 的 `meta` 含 `title`、`canonical`、`hreflang`、`json_ld`、`template_error`）；写入文件时：`path`、`count` | 还没有输出（先运行 `build`） |
| `diff` | 相对基线改了什么？ | `baseline`、`added`、`removed`、`changed`（`path`、`before`、`after`） | 有新增、删除或变化 |

`init` 和 `theme eject` 在未带 `--force` 且保留已有目标时退出 1；`clean` 在拒绝危险的 `dest` 时退出 1；`version` 始终退出 0。

**源文件与生成物。** 编辑 `content/`、`_layouts/`、`_includes/`、`_data/`、`static/` 和 `fus.config.yaml`。把 `_site/`、`.fus-cache/` 以及 `AGENTS.md` 中的受管块视为 Fus 所有：`fus clean` 删除前两者，`fus agent-init` 刷新受管块。

## 优点

- **快**：单趟构建，内容哈希缓存，没有变化就不写磁盘。
- **完整**：CommonMark + GFM、Jinja2 与 Liquid 双模板引擎、布局链、include、数据文件、集合与分页。
- **面向 AI**：每条命令都有 `--json` 形式，`fus agent-init` 会把站点规则写进 `AGENTS.md`，输出还带 `llms.txt` / `llms-full.txt`。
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

## 更多文档

- [完整手册](../../site/content/zh/docs/index.md)：命令、配置、Markdown、模板、主题、多语言、SEO / GEO、AI 与性能。
- [README.mbt.md](../../README.mbt.md)：MoonBit 生态的快速上手版。
- [docs/SKILL.md](../SKILL.md)：面向 Agent 的索引；[AGENTS.md](../../AGENTS.md)：维护者指南。

## 许可

[MIT](../../LICENSE)
