---
title: 用 Fus 配合 AI
description: 用 AI 代理建站的实操手册，以及如何让 Fus 站点被 LLM 检索工具读懂。
layout: doc
nav: docs
doc: ai
---
# 用 Fus 配合 AI

Fus 围绕纯文件与确定性命令设计，因此很适合代理：需要读的都是文本，改的都是文件，
声称完成的每一步都能用命令验证。

## 为什么代理好用 Fus

- **接口就是文本。** 内容是带 front matter 的 Markdown，数据是 YAML / JSON / TOML /
  INI，模板是 Jinja 或 Liquid，没有后台状态。
- **一个二进制，没有依赖图。** `moon install justjavac/fus/fus` 得到单个可执行文件；
  不需要重建 `node_modules`。
- **命令面固定。** `init`、`check`、`build`、`run`、`clean` 及参数都稳定，并写进了
  `llms.txt`。
- **有真正的停止条件。** `fus check` 遇到配置、布局、include 或 permalink 错误时非零
  退出；代理通过检查前不应说「完成」。
- **产物可审阅。** `fus build` 把普通 HTML 写进 `_site`，构建后的 diff 是有意义的。

## 给代理上下文

按以下顺序把代理指向：

1. 你的仓库，以 `README.md` 和 `docs/references/` 为准。
2. `https://fus.justjavac.com/llms.txt`——带描述的页面索引。
3. `https://fus.justjavac.com/llms-full.txt`——用于深度检索的原始页面正文。
4. 本站文档，尤其是[快速开始](../)、[命令](../commands/)与[配置](../configuration/)。

`llms.txt` 和 `llms-full.txt` 由 `llms` 插件生成。在 `fus.config.yaml` 中启用：

```yaml
plugins: [sitemap, robots, llms]
```

## 提示词模板

**从零建站**

```text
使用 Fus（MoonBit 原生静态站点生成器）。先读 llms.txt 以及 Getting started /
Configuration 页面。
1. 执行 `fus init my-site`。
2. 配置标题、URL 与两种语言（默认 en，另有 zh）。
3. 用双语写首页、文档页和关于页。
4. 启用 sitemap、robots 与 llms 插件。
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
# 1. 读：让代理先看现状
fus help
fus check --root .

# 2. 写：代理只编辑 content/、_layouts/、_data/ 与 fus.config.yaml

# 3. 验证：结构问题快速失败
fus check --root .

# 4. 构建：产出可审阅的文件
fus build --root .

# 5. 检查：看生成的 HTML 与附带产物
ls _site
head -40 _site/llms.txt
```

明确告诉代理：**不要手动编辑 `_site/` 或 `.fus-cache/`**，**`fus check` 没通过就不算完成**。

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
