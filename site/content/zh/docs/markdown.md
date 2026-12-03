---
title: Markdown 与代码高亮
description: 渲染器支持哪些语法、标题锚点怎么生成，以及高亮输出的 CSS class。
layout: doc
nav: docs
doc: markdown
---
# Markdown 与代码高亮

`render_markdown` 基于 `moonbit-community/cmark`（CommonMark + GFM），随后补上
标题锚点与代码高亮。原始 HTML 原样透传，因为页面正文被视为受信任内容。

## 支持的语法

- ATX 与 Setext 标题，渲染后自动加 `id`
- 围栏代码块与缩进代码块
- GFM 表格（含对齐）、任务列表、删除线
- 有序 / 无序 / 嵌套列表、引用块、分割线、硬换行
- 行内强调、粗体、代码、链接、图片、引用式链接

重复标题会加数字后缀，和主流静态站点生成器一致：`intro`、`intro-2`、`intro-3`。

## 代码高亮

只要围栏写了语言标签，Fus 就会把代码切成 `hl-*` 片段——没有 JS，没有内联颜色，
也没有把主题编译进二进制。

```moonbit
/// 构建站点。
pub async fn build_site(options : BuildOptions) -> BuildResult {
  let cfg = @config.load_config(options.root, options.config, options.dest)
  println("built \{cfg.dest}")
  BuildResult::{ pages: 1 }
}
```

| class | 含义 |
| --- | --- |
| `hl-kw` | 关键字（`fn`、`let`、`if`、`const`） |
| `hl-str` | 字符串与字符字面量 |
| `hl-num` | 数字 |
| `hl-com` | 注释 |
| `hl-fn` | 函数名（标识符后紧跟 `(`） |
| `hl-typ` | 首字母大写的标识符、命名空间 |
| `hl-attr` | 数据文件的键、HTML 属性 |
| `hl-tag` | HTML / XML 标签名 |
| `hl-op` | 运算符 |

支持的语言标签：`moonbit`、`rust`、`javascript` / `typescript`、`python`、`go`、
`c` / `cpp`、`bash` / `sh`、`json`、`yaml` / `toml` / `ini`、`css`，以及
`html` / `xml` / `svg`。未知语言只做转义、不加片段，代码不会丢。

在样式表里给这些 class 上色即可：

```css
pre { background: #0b0c0e; padding: 16px 18px; border-radius: 8px; }
.hl-kw { color: #ff7b72; }
.hl-str { color: #a5d6ff; }
.hl-com { color: #8b949e; font-style: italic; }
```

## 先模板，后 Markdown

页面正文先交给模板引擎，再交给 Markdown。因此循环可以生成列表项或表格行，
Markdown 会把它们当作真正的块来解析：

{% raw %}
```jinja
{% for tag in page.tags %}
- {{ tag }}
{% endfor %}
```
{% endraw %}

## 锚点与链接

每个标题都会得到稳定的 slug，所以 `[配置](../configuration/#plugins)` 可以直接用。
slug 会转成小写，保留非 ASCII 字符（中文标题因此仍可读），并自动去重。

## 表格与任务列表

| 写法 | 输出 |
| --- | --- |
| `\| a \| b \|` | 带对齐的 `<table>` |
| `- [x] 已完成` | `<input type="checkbox" checked>` |
| `~~删掉~~` | `<del>删掉</del>` |
