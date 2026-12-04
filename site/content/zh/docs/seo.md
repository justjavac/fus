---
title: SEO 与 GEO
description: Fus 为搜索引擎与生成式引擎输出什么，以及如何配置 canonical、结构化数据、sitemap、robots 与 llms.txt。
layout: doc
nav: docs
doc: seo
---
# SEO 与 GEO

Fus 不做运行时补丁。渲染页面的同一次构建，也会写出爬虫与检索工具需要的元数据。

## 构建会产出什么

| 产物 | 来源 | 用途 |
| --- | --- | --- |
| `canonical` 链接 | `site.url` + `page.url` | 每页一个权威 URL |
| `hreflang` 链接 | `page.langs` | 语言替代页面 |
| Open Graph / Twitter 标签 | `page.title`、`page.description`、`site.title` | 链接预览 |
| JSON-LD 块 | 页面 front matter 与类型 | 搜索与 GEO 的结构化数据 |
| `sitemap.xml` | `sitemap` 插件 | 可抓取的 URL 列表，含 `lastmod` |
| `robots.txt` | `robots` 插件 | 抓取策略与 sitemap 位置 |
| `llms.txt`、`llms-full.txt` | `llms` 插件 | 适合 LLM 的索引与原始正文 |

前四行由主题写进 `<head>`，不是构建管线：内置主题输出 `title`、`description`、
`canonical`、每个真实译文一条 `hreflang`（外加 `x-default`）、Open Graph 与 Twitter
标签，以及一个 JSON-LD 块——数据全部来自 `page.*` 与 `site.*`，所以没有任何布局的站点
也能拿到。一旦替换 `base`，整个 `<head>` 就归你负责。

替换 shell 不必重写这些规则。构建只解析一次，并以 `page.seo` 交给布局——`title`、
`description`、`canonical`、`og_type`、`og_title`、`og_locale`、`json_ld` 与
`alternates`——所以自定义的 `base.jinja`（包括 `fus theme eject` 生成的副本）输出的是
同一份标签。空字符串表示「拿不到」：没设置 `site.url` 时，`canonical` 与 `json_ld`
都是空的。

在 `fus.config.yaml` 中启用文件产物：

```yaml
site:
  title: My Site
  description: A clear description of the whole site
  url: https://example.com

plugins: [sitemap, robots, llms]
```

`site.url` 必须是真实部署域名。canonical、hreflang、sitemap 条目和 `llms.txt` 里的
链接都由它加前缀。

### 改写生成器输出

三个插件都接受整份覆盖：在 `_includes` 放一个同名模板即可，扩展名决定引擎。

| 插件 | 模板名 | 产物 |
| --- | --- | --- |
| `sitemap` | `sitemap` | `sitemap.xml` |
| `rss` / `feed` | `rss` | `feed.xml` |
| `robots` | `robots` | `robots.txt` |
| `llms` | `llms`、`llms-full` | `llms.txt`、`llms-full.txt` |

模板拿到 `site`、`base` 和 `pages`：每个页面有 `url`、`link`（绝对地址）、`title`、
`date`、`description`，`llms-full` 的条目还带 `body`（原始 Markdown）。XML 里写
`{{ page.link | safe }}`——模板按 HTML 转义，会把 `/` 写成 `&#x2f;`。

```jinja
{# _includes/sitemap.jinja #}
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
{% for page in pages %}  <url><loc>{{ page.link | safe }}</loc></url>
{% endfor %}</urlset>
```

`fus check` 会提示「模板存在但插件没启用」——否则那份文件看起来像是没生效。

## 页面级输入

每个页面都应写 `description`。它同时进入 meta 标签、Open Graph、JSON-LD 与
`llms.txt`——一句话做四件事。

```yaml
---
title: Deploy a Fus site
description: Build _site with one command and upload plain files to any static host.
doc: deploy
---
```

文章日期也会进入 JSON-LD 的 `datePublished`：

```yaml
---
title: Introducing Fus
description: Why a native build tool changes the workflow.
date: 2026-12-01
---
```

## 结构化数据

内置主题按页面形态选类型，只写一个块：语言根页面是 `WebSite`，带 `date` 的页面是
`BlogPosting`，分页列表是 `CollectionPage`，其余是 `WebPage`。一篇文章大致输出：

```json
{"@context":"https://schema.org","@type":"BlogPosting","name":"Introducing Fus","description":"Why a native build tool changes the workflow.","url":"https://example.com/blog/introducing-fus/","inLanguage":"en","headline":"Introducing Fus","datePublished":"2026-12-01"}
```

`name` 是页面标题（不是 `标题 · 站点` 的文档标题），`url` 是 canonical 地址，
`datePublished` 只在带日期的页面上出现。`<`、`>`、`&` 会写成 `\u003c`、`\u003e`、
`\u0026`，因此标题里即使有 `</script>` 也无法提前结束这个块；其余内容保持原样。

官网替换了 `base`，额外输出 `TechArticle`、`AboutPage`、作者与发布者。那是主题代码，
不是 Fus 的功能：换掉外壳，这块也跟着换。

## GEO：不只是被索引，还要被引用

生成式引擎找的是可抽取、可归因的文本。具体来说：

- **发布 `llms.txt`。** `llms` 插件写出按 Documentation、Blog、Pages 分组的短索引，
  每项带一行描述；`llms-full.txt` 包含原始 Markdown 正文，便于深度检索。
- **使用真正的标题。** 一页一个主题，`<h1>` 之后是 `<h2>` / `<h3>`。Fus 会自动为标题
  加 `id`，因此每个段落都可链接。
- **不要把内容藏在 JavaScript 里。** 爬虫和代理读的是构建产出的 HTML；只在 hydration
  之后出现的文本对它们不可见。
- **保持一致。** canonical + hreflang + sitemap + 平行翻译，告诉模型哪个 URL 是权威版本。
- **保留日期和作者。** 文章 JSON-LD 里的 `datePublished` 与 author 有助于归因。
- **让索引可发现。** 官网在页脚和每页的 `<link rel="alternate">` 里都链到 `llms.txt`。

## 发布前清单

```bash
fus check --root .
fus build --root .
grep -c '<loc>' _site/sitemap.xml
head -20 _site/llms.txt
```

然后打开一个渲染后的页面确认：一个 canonical、每种语言一个 hreflang、非空的
description，以及合法的 JSON-LD 块。代理如何持续维护这些，见
[用 Fus 配合 AI](../ai/)。
