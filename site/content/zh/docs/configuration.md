---
title: 配置
description: fus.config.yaml 的每个键、默认值与影响范围。
layout: doc
nav: docs
doc: configuration
---
# 配置

Fus 从站点根目录读取 `fus.config.yaml`，也接受 `.yml`、`.json`、`.toml` 与
`.ini`，格式由扩展名决定。

```yaml
site:
  title: My Fus Site
  description: Built with MoonBit
  url: https://example.com

srcDir: content
dest: _site
layouts: _layouts
includes: _includes
dataDir: _data
static: static
layout: base
permalink: /:path/
paginate: 3
plugins: [sitemap, robots]
```

只有与默认值不同的键才需要写。上面把常用键全部列出，方便对照下面的表格。

## 配置键

| 键 | 类型 | 默认 | 含义 |
| --- | --- | --- | --- |
| `site` | map | `{}` | 模板里通过 `site` 读取的站点元信息 |
| `assetBase` | string | `""` | 静态资源 URL 前缀（CSS、JS、图标），例如 `/fus` |
| `theme` | string | `fus` | 主题名（`themes/<name>`）、路径，或 `none` 表示不用主题；见[主题](../theme/) |
| `globals` | map | `{}` | 额外全局变量；`globals.config` 是完整原始配置 |
| `srcDir` | string | `.` | 扫描页面与数据的根目录 |
| `dest` | string | `_site` | 输出目录 |
| `layouts` | string | `_layouts` | 布局目录 |
| `includes` | string | `_includes` | include 目录 |
| `dataDir` | string | `_data` | 数据目录 |
| `static` | string | `static` | 原样拷贝的静态资源目录 |
| `layout` | string | `""` | 没有 `layout` 的页面使用的默认布局 |
| `permalink` | string | `/:path/` | URL 模板 |
| `templateEngine` | string | `minijinja` | 默认引擎：`minijinja` 或 `liquid` |
| `paginate` | int | `0` | 归档页默认分页大小 |
| `pageExtensions` | array | `md, markdown, html, htm, jinja, j2, liquid` | 视为页面的扩展名 |
| `ignore` | array | `_site`、`.git`、`.fus-cache`、`_build`、`node_modules`、`.DS_Store` | 扫描时跳过的前缀 |
| `plugins` | array | `[]` | 内置输出插件 |
| `i18n` | map | — | 多语言站点的语言声明 |

## 优先级

1. 内置默认值
2. 配置文件
3. 命令行参数（`--dest`、`--config`、`--force`、`--drafts`、`--quiet`）

配置文件不存在不算错误，直接使用默认值。

## Permalink

`permalink` 是逐页展开的模板：

| 占位符 | 替换为 |
| --- | --- |
| `:path` | 去掉扩展名的源路径（`index` 变成空） |
| `:slug` | `slug` 字段，或文件名 |
| `:collection` | 目录名 |
| `:title` | 标题的 slug |
| `:date`、`:year`、`:month`、`:day` | 日期各部分 |

取值为 `false` 或 `none` 时整页跳过。页面可以用自己的 front matter
`permalink` 覆盖站点设置。

## 内置插件

`plugins` 是编译进二进制的输出生成器白名单。Fus 没有第三方插件注册表，也不会在构建时加载外部代码。

| 名称 | 输出 |
| --- | --- |
| `sitemap` | `sitemap.xml`，使用 `site.url` |
| `rss` / `feed` | `feed.xml`（RSS 2.0） |
| `jsonfeed` | `feed.json`（JSON Feed 1.1） |
| `robots` | `robots.txt`；同时启用 `sitemap` 时才写入 Sitemap 行 |
| `llms` | `llms.txt`（纯文本索引）与 `llms-full.txt`（原始正文） |
| `minify` | 压缩 `.html` 空白，保留 `<pre>` 内部 |

## 语言设置

```yaml
i18n:
  default: en
  languages: [en, zh]
  names:
    en: English
    zh: 中文
```

默认语言在站点根路径提供服务，其它语言加 `/<code>` 前缀。目录结构与页面字段
见[多语言站点](../i18n/)。
