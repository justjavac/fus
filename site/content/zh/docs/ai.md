---
title: AI 原生
description: Fus 在设计上就是 AI 原生的：输入全是文本，命令都是确定性的，还有一个真正的停止条件；再配上交给代理的上下文与提示词。
layout: doc
nav: docs
doc: ai
---
# AI 原生

大多数工具是事后接上 AI：仪表盘里加个对话框、做个插件、开一个托管接口。Fus 走的是
另一条路——从第一行代码起，它就按「代理能像人一样完成所有事」来设计，用的是同一批
文件、同一套命令，不需要任何内部通道。

这来自三个性质：

- **接口就是文本。** 内容是带 front matter 的 Markdown，数据是 YAML / JSON / TOML /
  INI / CSV / TSV，模板是 Jinja 或 Liquid。没有代理看不见的仪表盘状态。
- **一个二进制，没有依赖图。** `moon install justjavac/fus` 得到单个可执行文件；
  不需要重建 `node_modules`，也没有要守着的守护进程。
- **每个结论都能验证。** `fus check` 遇到配置、布局、include 或 permalink 错误时非零
  退出；`fus build` 把普通文件写进 `_site`。代理可以自证，而不是自述。

后面就是照着做的手册：该给代理什么上下文、哪些提示词有效、怎么让这个循环保持诚实。

## 给代理上下文

按以下顺序把代理指向：

1. 你的仓库：先看 `AGENTS.md` 里的规则，再以 `README.md` 和 `docs/references/` 为准。
2. `https://fus.justjavac.com/llms.txt`——带描述的页面索引。
3. `https://fus.justjavac.com/llms-full.txt`——用于深度检索的原始页面正文。
4. 本站文档，尤其是[快速开始](../)、[命令](../commands/)与[配置](../configuration/)。

`llms.txt` 和 `llms-full.txt` 由 `llms` 生成器写出，默认开启。若站点把它关掉了，在
`fus.config.yaml` 里重新打开：

```yaml
generate:
  llms: true
```

命令面同样固定：`init`、`check`、`build`、`pages`、`snapshot`、`diff`、
`agent-init`、`run`、`clean`，参数稳定，都写进了 `llms.txt`。所有会返回结果的
命令都接受 `--json`，代理不需要解析自然语言。`fus init` 与 `fus agent-init`
还会在站点的 `AGENTS.md` 中写入受管段落，把同样的规则放在代理会去找的地方。

## 提示词模板

**从零建站**

```text
使用 Fus（MoonBit 原生静态站点生成器）。先读 llms.txt 以及 Getting started /
Configuration 页面。
1. 执行 `fus init my-site`。
2. 配置标题、URL 与两种语言（默认 en，另有 zh）。
3. 用双语写首页、文档页和关于页。
4. 保持 sitemap、robots 与 llms 生成器开启。
5. 执行 `fus check` 与 `fus build`，报告输出摘要。
```

**给已有站点加页面**

```text
在 content/en/docs/deploy.md 添加 Markdown 页面，并在
content/zh/docs/deploy.md 添加中文翻译。front matter 包含 title、description
和 doc: deploy。把两个链接加入文档导航。每个代码示例都要能直接复制运行。
报告成功前先执行 fus check 和 fus build。
```

**审查现有站点**

```text
审查这个 Fus 站点的 SEO 与 GEO：每个页面是否有 description、canonical、
hreflang、JSON-LD，以及 sitemap.xml、robots.txt、llms.txt 是否生成。
只修模板/配置问题，不改文风。每次修改后执行 fus check 和 fus build。
```

## 要求它走这个循环

```bash
# 1. 读：机器可读的现状，不启动服务器
fus check --root . --json
fus pages --root . --json
fus pages --root . --explain about.md --json   # 某个文件为何被跳过

# 2. 写：代理只编辑 content/、_layouts/、_data/ 与 fus.config.yaml

# 3. 验证：结构问题快速失败
fus check --root . --json        # 有错误时退出码 1

# 4. 构建：产出可审阅的文件
fus build --root . --json

# 5. 证明改了什么：先存基线，修改，重建，比较
fus snapshot --root . base.json
fus build --root . --json
fus diff --root . base.json --json   # 有差异时退出码 1

# 6. 检查：看生成的 HTML 与附带产物
ls _site
head -40 _site/llms.txt
```

快照会为每个生成文件记录哈希，并为 HTML 页面记录 `title`、`canonical`、
`hreflang`、`json_ld` 和 `template_error`，因此即使正文没变，元数据变化也能看出来。

明确告诉代理：**不要手动编辑 `_site/` 或 `.fus-cache/`**，**不要为了看构建结果而启动
`serve` 或 `run`**，**`fus check --json` 报错时不要宣称完成**。

## 让站点更易被模型读取

最好的 GEO 其实就是良好的结构：

- 每个页面写不同的 `description`；它会进入 meta 标签、Open Graph、JSON-LD 和
  `llms.txt`。
- 一页一个主题，使用真正的 `<h2>` / `<h3>` 标题。模型检索的是段落，不是含糊的宣传语。
- 把内容写进 Markdown，而不是 JavaScript 渲染的小组件。需要 hydration 才可见的内容，
  爬虫看不到。
- 设置 `site.url`，让 canonical、hreflang 与 sitemap 保持一致。
- 加入[结构化数据](../seo/)，并把 `llms.txt` 放进页脚，方便代理发现。
- 让翻译保持平行（`content/en/x.md` 与 `content/zh/x.md`），这样 `page.langs` 指向真实
  的替代页面。

## 护栏

- 生成的文字只是草稿：事实性内容要由人核对。
- 在 CI 里跑 `fus check`，不要只信代理自己的报告。
- 提交内容与模板，不要提交 `_site/`。
- 提示词限定目录。短而具体的任务产生的 diff 更小、更容易评审，胜过「重写整个站」。
