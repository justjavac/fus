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
generate:
  search: true
```

只有与默认值不同的键才需要写。上面把常用键全部列出，方便对照下面的表格。

## 配置键

| 键 | 类型 | 默认 | 含义 |
| --- | --- | --- | --- |
| `site` | map | `{}` | 模板里通过 `site` 读取的站点元信息 |
| `assetBase` | string | `""` | 静态资源 URL 前缀（CSS、JS、图标），例如 `/fus` |
| `theme` | string | `fus` | 主题名（`themes/<name>`）、路径，或 `none` 表示不用主题；见[主题](../theme/) |
| `globals` | map | `{}` | 额外全局变量；`globals.config` 是完整原始配置 |
| `srcDir` | string | `content` | 扫描页面与数据的目录 |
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
| `ignore` | array | `_site`、`.git`、`.fus-cache`、`_build`、`node_modules`、`.DS_Store`、`AGENTS.md` | 扫描时跳过的前缀 |
| `generate` | bool 或 map | `sitemap, rss, jsonfeed, robots, llms` | 内置生成器的开关：一个键开或关一个，`false` 全部关闭 |
| `taxonomies` | array | `[]` | 当作标签用的 front matter 字段，会生成词条页与索引页 |
| `assetHash` | bool | `false` | 把 CSS/JS 改名为 `name.<hash>.ext` 并改写引用 |
| `bundles` | array | `[]` | 把 `static/` 下的 CSS/JS 按顺序合并成一个输出；见下文 |
| `imageDimensions` | bool | `false` | 从图片头部读出宽高，写到本地 `<img>` 上 |
| `alternateOutputs` | array | `[]` | 在页面旁额外写出的表示：`md`、`txt` |
| `docsVersions` | array | `[]` | `docs/` 下的版本文档目录，用于版本切换器 |
| `docsLatest` | string | `""` | 切换器标记为当前的版本；默认取列表最后一项 |
| `i18n` | map | — | 多语言站点的语言声明 |

## 优先级

1. 内置默认值
2. 配置文件
3. 命令行参数（`--dest`、`--config`、`--force`、`--drafts`、`--quiet`）

配置文件本身是必需的：缺失、为空或无法解析时，`build`、`check`、`serve`、`run`
都会报错退出。文件里的每个键都有默认值，所以一个 `site:` 块加一个 `content/` 目录就是完整站点。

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

## 内置生成器

生成器是编译进二进制的输出写出器，集合是封闭的：没有第三方注册表，也不会在构建时加载外部代码。

`generate` 里每个生成器一个开关；没写的键保留默认值，所以 `generate: { search: true }` 是在标准集合上追加搜索索引，`generate: false` 则全部关闭。`search` 与 `minify` 默认关闭：前者会为每页再写一份正文，后者会改写每个页面以及每份被复制的样式表与脚本的字节。`feed` 仍可作为 `rss` 的另一个名字。

| 名称 | 输出 |
| --- | --- |
| `sitemap` | `sitemap.xml`，使用 `site.url` |
| `rss` / `feed` | `feed.xml`（RSS 2.0） |
| `jsonfeed` | `feed.json`（JSON Feed 1.1） |
| `robots` | `robots.txt`；`sitemap` 运行且设置了 `site.url` 时才写入 Sitemap 行 |
| `llms` | `llms.txt`（纯文本索引）与 `llms-full.txt`（原始正文） |
| `search` | `search.json`，每页一条文档：`url`、`title`、`description`、`lang`、`tags`、`body` |
| `minify` | 压缩 `.html` 空白，保留 `<pre>` 内部，并压缩复制过去的 `.css`/`.js`；需要显式启用，因为它会改写每个页面与资源的字节 |

有两种情况不会写出文件，都会给出提示：站点自己已经发布了同名文件——`static/robots.txt` 按原样输出，`robots` 生成器被跳过；以及缺少 `site.url` 时，`sitemap`、`rss`、`jsonfeed` 会被跳过，因为它们依赖绝对链接。

### 从 0.1 升级

0.1 的站点用列表挑选生成器。`plugins: [sitemap, robots]` 仍能构建，语义仍是「恰好这些名字」，
但 `fus build` 与 `fus check` 现在都会提示已弃用。开关块是对默认集的覆盖，不是枚举，
所以同样的集合要写成关掉列表里没有的那些：

```yaml
generate:
  rss: false
  jsonfeed: false
  minify: false
```

## 分类法

`taxonomies` 指定哪些 front matter 字段当作标签使用。`fus build` 会为每个名字，
从带有该字段的页面派生出页面：

| 输出 | 来源 |
| --- | --- |
| `/<name>/` | 全部词条的索引，带条目数 |
| `/<name>/<term>/` | 归入某个词条的所有页面 |
| `/<lang>/<name>/…` | 同上两项，带语言前缀 |

```yaml
taxonomies: [tags, categories]
```

```yaml
---
title: 构建缓存
tags: [moonbit, build]
---
```

取值可以是单个字符串或列表；显示标签保留原始写法，URL 使用 slug
（`MoonBit 0.6` → `/tags/moonbit-0-6/`）。派生页在其它方面都是普通页面：
会用站点布局、计入页面总数、和其它页面一样走缓存。每个页面还会得到
`page.taxonomies`，即「分类名 → 该页带的词条」：

```jinja
{% for term in page.taxonomies.tags %}
  <a href="{{ page.base | safe }}{{ term.url | safe }}">{{ term.label }}</a>
{% endfor %}
```

默认是 `[]`，也就是不配置就不生成任何东西。

## 资源指纹

```yaml
assetHash: true
```

打开后，`static/` 下的每个 `.css`、`.js` 会写成 `name.<hash>.ext`
（hash 取内容哈希的前 8 位），同时渲染结果里所有 `/<路径>` 引用会被改写成新名字。
这样长缓存头才安全：文件变了名字就变，文件没变 URL 就不变。

其它类型原样拷贝——它们的名字通常本身有意义（`favicon.ico`、`CNAME`），
或者由构建看不到的加载器解析。默认关闭，因为它会改变每个输出路径。

## 合并资源

```yaml
bundles:
  - output: app.css
    files: [reset.css, theme.css]
    minify: true
  - output: app.js
    files: [nav.js, app.js]
```

`output` 是输出目录下的路径；`files` 是 `static/` 下的路径（也可以是主题的
`static/` 或内容目录下的非页面文件），按列出的顺序拼接。源文件仍会原样输出，页面
可以继续引用其中一个；要使用合并结果，把页面指向 `/app.css`。

`minify` 缺省跟随 `minify` 生成器是否开启。每一段先压缩再拼接，所以 JavaScript 的
换行仍是文件之间的边界。开启 `assetHash` 时，合并产物像其它资源一样带指纹改名，页面
里的链接也会跟着改。

以下情况会拒绝该 bundle（`check` 报 error，`build` 给警告并跳过）：输入文件不存在；
输出路径会覆盖站点已发布的文件；JavaScript 输入使用了 `import`/`export`（模块无法
拼接）。

CSS 里的相对 `url(...)` 与 `@import` 会按输出目录重写，所以 `css/` 下的样式表可以
合并到根目录或 `assets/` 下：`url(../img/bg.png?v=1)` 会变成 `url(img/bg.png?v=1)`
或 `url(../img/bg.png?v=1)`。查询串、片段与引号风格保留；根相对、协议、`data:` 和
`#fragment` 引用保持原样。

## 图片尺寸

```yaml
imageDimensions: true
```

本地 `<img>` 会从图片头部读出 `width` 与 `height` 写到标签上，让浏览器在下载前
就预留空间，避免页面跳动。支持 PNG、JPEG、GIF、WebP、BMP；不引入编解码库，
构建仍是单个原生二进制，也不会解码图片。远程地址（`https://…`）、`data:`
开头以及构建找不到的文件保持原样。

## 附加输出

```yaml
alternateOutputs: [md, txt]
```

页面会在 HTML 旁边多写一份纯文本和/或 Markdown 副本：`/blog/post/` 同时发布
`/blog/post.md` 与 `/blog/post.txt`。副本就是页面源文件本身，所以 LLM 或
`curl` 拿到的是正文而不是主题外壳。只接受 `md` 与 `txt`，其它值会被忽略。

每个页面会暴露这些链接，布局里可以放一个「查看源码」：

```jinja
{% for alt in page.alternates %}
  <a href="{{ page.root | safe }}{{ alt.url | safe }}">{{ alt.format }}</a>
{% endfor %}
```

派生页与分页页会被跳过：词条页没有可复制的源文件。

## 文档版本

```yaml
docsVersions: [v1, v2]
docsLatest: v2
```

文档树可以在 `content/docs/<version>/…` 下并排放置多个版本，版本目录就是 URL 的
一部分，与磁盘一致：`content/docs/v2/guide.md` 输出为 `/docs/v2/guide/`。

每个文档页面随后带上切换所需字段：

| 字段 | 值 |
| --- | --- |
| `page.version` | 该页所属版本（`v2`） |
| `page.versionPath` | 版本目录下的路径（`guide`） |
| `page.latest` | 是否为最新版本 |
| `page.versions` | 全部版本，含 `code`、`url`、`active` |

```jinja
{% for v in page.versions %}
  <a href="{{ page.root | safe }}{{ v.url | safe }}"
     {% if v.active %}aria-current="true"{% endif %}>{{ v.code }}</a>
{% endfor %}
```

`docsLatest` 默认取 `docsVersions` 的最后一项。不在 `docs/` 下的页面，
或位于不在列表中的目录下，不会得到版本字段。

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
