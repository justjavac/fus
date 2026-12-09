---
title: 主题
description: 在站点之间复用布局、include、数据与静态资源。介绍主题查找顺序、站点文件如何覆盖主题，以及如何编写主题。
layout: doc
nav: docs
doc: theme
---
# 主题

主题就是一组默认值。Fus 先加载主题，再加载你的站点，所以留在站点里的同名文件总是生效。没有注册表，也没有安装步骤：主题只是磁盘上的目录。

本站就在使用主题：`themes/fus/_layouts/base.jinja` 与 `themes/fus/_includes/header.jinja` 来自主题；页面内容、文档导航、页脚和样式表在站点里。

现成的起点见[主题列表]({{ page.base | safe }}/themes/)。

## 主题如何变成页面

<div class="diagram-wrap">
  {% include "diagram-theme.jinja" %}
</div>

<p class="figure-caption">配置里的名字解析成目录或内置主题，站点叠在它上面，最后由 <code>base</code> 用槽位拼出整份文档。</p>

构建按顺序回答三个问题。

**谁说了算。** 有 `themes/<name>` 目录就用目录，没有就用名字命中的内置主题，两者都不成立就等于没有主题——名字写了却解析不到，`fus check` 会直接报错。目录永远优先，所以把内置主题拷出来改过的站点，`theme: fus` 照样指向自己那份。

**它下面垫着什么。** 解析到的主题的 `extends` 链，从最上层的祖先一路读到当前主题。子主题没提供的文件仍能从父主题找到，一个小主题因此可以叠在公共主题之上。

**谁覆盖谁。** 每一层都先读主题、再读站点：模板按名字，`_data` 按 key，`static` 按路径，配置按 key 逐项覆盖。站点不会输给主题。

渲染再多一步：先渲染页面正文，再交给布局链包裹（文章是 `post` 再套 `base`），`base` 顺手填上它的五个槽位。`_data` 和 `static` 不是模板，它们在第一个页面渲染之前就合并、拷贝完了。

## 主题从哪来

Fus 在二进制里自带一个主题：`base` 布局负责文档外壳，`post` 布局包裹文章，另有一份样式表。
所以只有 `fus.config.yaml` 和 `content/` 的站点也能产出完整页面：

```yaml
title: 我的站点
srcDir: content
```

不写 `theme` 就是用内置主题；`theme: fus` 是显式指名。

磁盘上的目录总是优先于同名内置主题：把副本放进 `themes/fus/`，构建就用它。其它名字同理：

```yaml
theme: ../shared/themes/blog
```

裸名称解析为 `themes/<name>`；含 `/`，或以 `.`、`/` 开头的值按相对站点根的路径处理。
既不是目录、也不匹配内置主题的名字，`fus check` 会报错。

`fus theme eject` 帮你生成这份副本：文档骨架、文章布局、head 槽位、四个 include 槽位与
样式表会落到 `themes/fus/`。它是快照而不是链接——编译版主题会继续改进，副本不会——所以
升级时把它 eject 到空目录，再 diff 两份。见[命令](../commands/#theme-eject)。

`theme: none` 关闭主题。此时页面不指定布局就只输出片段，`fus build` 与 `fus check` 都会
提示——没有 `<html>` 包裹多半是失误。确实想要裸片段时写 `layout: none`；正文本身以
`<!doctype` 或 `<html>` 开头的页面不会被再包一层，自己输出整份 HTML 的模板不受影响。

## 覆盖内置主题

内置主题的布局是编译进二进制的（`justjavac/template`，渲染时不解析模板），但没有因此变
成黑盒：布局按名字寻址，站点放一个同名文件就顶掉它。

```text
# 只换外壳，文章布局继续用二进制里的 post
_layouts/base.jinja

# 只换样式表
static/style.css
```

`_layouts/base.liquid` 也可以——扩展名决定用哪个引擎，名字决定它顶替谁。名字对不上就是
新布局，不会影响内置的那两个。

要连结构一起改，就复制内置布局再改：它只有 base 与 post 两个文件，正文结构全部是固定
的 class，改样式通常不用动 HTML。

### 只换一块：槽位

`base` 由五个槽位拼成，每个槽位独立解析，所以改一个位置不用复制整份外壳：

| 槽位 | 默认 | 渲染内容 |
| --- | --- | --- |
| `head` | 空 | `<head>` 末尾的注入点 |
| `header` | 内置 | 站点标题与导航容器 |
| `menu` | 内置 | 导航项：首页，有 `blog` 集合时加文章 |
| `footer` | 内置 | 站点描述与 Fus 署名 |
| `pagination` | 内置 | 分页列表的上一页／下一页 |

放一个同名文件到 `_layouts` 或 `_includes` 就替换该片段，扩展名决定引擎：

```text
_includes/head.jinja      # 统计脚本、字体
_includes/menu.liquid     # 换成自己的导航
static/style.css          # 只改样式
```

`head` 默认什么都不输出，是纯注入点：往里加脚本不会带走 `base` 自己输出的元数据——
标题、description、canonical、`hreflang`、Open Graph／Twitter 与 JSON-LD，全部由页面
自身字段生成。详见 [SEO 与 GEO](../seo/)。`pagination` 只在带 `pagination` 对象的页面上渲染；
列表页自己画了翻页时，用 front matter 的 `paginationLinks: false` 关掉默认那份。

槽位只属于内置的 `base`。自己写了一份 `base.jinja`，就在里面用
`{% raw %}{% include "menu.jinja" %}{% endraw %}` 引入片段——那时槽位不再参与。

## 模板能用什么

后缀是 `.jinja` 或 `.j2` 的文件按 Jinja 渲染，后缀是 `.liquid` 的按 Liquid 渲染。
看的是文件，不是配置：即便站点把 `templateEngine` 设成 Jinja，`_layouts/base.liquid`
仍然是一份 Liquid 外壳。

| 指令 | 写法 |
| --- | --- |
| `if` / `elif` / `else` | `{% raw %}{% if page.date %}…{% elif page.draft %}…{% else %}…{% endif %}{% endraw %}` |
| `for` | `{% raw %}{% for post in collections.blog %}…{% endfor %}{% endraw %}` |
| `set` | `{% raw %}{% set label = site.title %}{% endraw %}` |
| `include` | `{% raw %}{% include "menu" %}{% endraw %}` |
| `extends` / `block` | `{% raw %}{% extends "base.jinja" %}{% block main %}…{% endblock %}{% endraw %}` |
| `macro` | `{% raw %}{% macro card(title) %}<h2>{{ title }}</h2>{% endmacro %}{% endraw %}` |
| `filter` | `{% raw %}{% filter upper %}text{% endfilter %}{% endraw %}` |
| `raw` | 原样输出一段，不当作模板解析，就像本页的示例 |

`for` 里有 `loop.index`（从 1 开始）、`loop.index0`、`loop.first`、`loop.last`
和 `loop.length`。`{% raw %}{%-{% endraw %}` 与 `{% raw %}-%}{% endraw %}` 削掉两侧空白；
独占一行的块标签不会留下空行，所以循环生成的列表不会松垮。

转义是那种“主题悄悄坏掉”的规则：所有值都会转义，`/` 也会，写在正文里无害，写进 URL 就是错的。

{% raw %}
```jinja
{{ page.root | safe }}/style.css      {# /repo/style.css #}
{{ page.root }}/style.css             {# &#x2f;repo&#x2f;style.css —— 加载不到 #}
```
{% endraw %}

Fus 在标准过滤器之外加了六个，两种引擎都认：

| 过滤器 | 作用 |
| --- | --- |
| `slugify` | 把任意值变成 URL slug |
| `date("en")` | 格式化 ISO 日期；`long`、`en`、`short`、`iso`、`time`、`rfc822`、`full`，或 `YYYY-MM-DD` 模式 |
| `markdown` | 把字符串按 Markdown 渲染并标记为安全 |
| `url` | 源路径转站点绝对 URL：`blog/index.html` 变成 `/blog/` |
| `truncate(n)` | 截到 `n` 个字符（含结尾的 `...`） |
| `json` | 输出 JSON 文本，可以安全放进 `<script>` |

其余都来自引擎：`upper`、`lower`、`title`、`trim`、`replace`、`join`、`default`、
`length`、`sort`、`map`、`select`、`tojson`，以及 minijinja 的其余标准集合。
Liquid 换几个名字——`upcase` 对 `upper`、`assign` 对 `set`、`forloop.index` 对
`loop.index`——而且不会转义它输出的内容。

## 模板里注入了什么

| 变量 | 内容 |
| --- | --- |
| `site.*` | `site:` 配置块 |
| `config.*` | 整份配置文档 |
| `data.*` | `_data` 里的数据，主题与站点合并后的结果 |
| `page.*` | front matter 合并下面那张表算出来的字段 |
| `strings.*` | 当前语言的翻译表 |
| `collections.*` | 派生出来的页面列表，例如 `collections.blog` |
| `pagination.*` | `page`、`size`、`total`、`total_pages`、`pages`、`prev`、`next`，只在设了 `paginate` 的页面上有 |
| `body`、`content` | 被包裹的页面，以可信 HTML 形式出现，只在布局里 |
| `page.seo` | canonical、Open Graph 与 JSON-LD，只在布局里 |

两处的 `page` 不是同一个对象，这点不知道会白调半天。布局里它是整个上下文，所以
`page.collections`、`page.strings`、`page.seo` 都取得到；页面正文里它只是这一页的数据：
front matter 加上下面这些计算字段。`page.site` 和 `page.strings` 还在，因为它们本来就
属于这份数据；派生出来的 collections、pagination 和 `page.seo` 不在，正文要用
`collections.*`、`pagination.*`，或者从包裹它的布局里取。

下面这些字段每页都会算出来。你在 front matter 里写了的（`title`、`date`、`slug`、
`collection`）以你为准，其余由构建填：

| 字段 | 例子 | 含义 |
| --- | --- | --- |
| `page.url` | `/blog/hello/` | 按 permalink 算出的站点相对 URL |
| `page.src` | `blog/hello.md` | 相对 `srcDir` 的源路径 |
| `page.file` | `hello.md` | 源文件名 |
| `page.slug` | `hello` | 文件名算出的 slug |
| `page.path` | `blog/hello` | 去掉后缀的源路径 |
| `page.dir` | `blog` | 源文件所在目录 |
| `page.lang` | `zh` | 语言代码，单语言站点为空 |
| `page.base` | `/zh` | 语言前缀，默认语言为空 |
| `page.root` | `/repo` | `assetBase`，给样式表和图片用 |
| `page.date` | `2026-12-01` | `date` 字段，否则取文件名里的日期 |
| `page.collection` | `blog` | 集合名，默认取目录 |
| `page.category` | `blog` | `category`，否则 `collection`，否则 `posts` |
| `page.tags` | `["moonbit"]` | 标签数组 |
| `page.draft` | `false` | 草稿标记 |
| `page.translations` | 数组 | 每种语言的 `code`、`name`、`url`、`active`、`translated` |

其中两个最容易被写死：`page.base` 带着语言前缀，跨页面的链接要靠它；`page.root`
带着 `assetBase`，`style.css` 和图片要靠它。两个都要 `| safe`，原因见上。

槽位拿到的上下文和包含它的布局完全一样，所以 `head`、`header`、`menu`、`footer`、
`pagination` 可以读上面两张表里的任何东西。只有 `head` 默认是空的：站点不给就什么都不输出，
`base` 自己那套 `<title>`、canonical、Open Graph 和 JSON-LD 也不会被顶掉——那些来自
`page.seo`，布局也可以直接读，详见 [SEO 与 GEO](../seo/)。

## 主题可以包含什么

```text
my-site/
├── fus.config.yaml
├── themes/
│   └── fus/
│       ├── theme.yaml          # 可选的配置默认值
│       ├── _layouts/           # 基础布局
│       ├── _includes/          # 片段
│       ├── _data/              # 共享数据
│       └── static/             # 共享 CSS、JS、图片
├── _layouts/                   # 站点覆盖
├── _includes/
├── _data/
├── static/
└── content/
```

两层使用相同的目录名，也就是配置里的 `layouts`、`includes`、`dataDir` 与 `static`；改了目录名，主题也跟着改。

## 查找顺序

| 层 | 主题 | 站点 |
| --- | --- | --- |
| 布局与 include | 先加载 | 同名文件替换主题版本 |
| `_data` | 基础树 | 深度合并，站点键优先 |
| `static/` | 先复制 | 同路径覆盖主题资源 |
| 配置 | `theme.yaml` 默认值 | `fus.config.yaml` 逐键覆盖 |

按名称覆盖，与扩展名无关：站点里的 `base.jinja` 会替换主题里的 `base.jinja`，同时也可以作为 `base` 使用。模板会先收集完再注册，因此 `include` 与 `extends` 看到的也是覆盖后的版本。

数据是按键合并。主题提供 `_data/site.yaml`：`author: Theme`、`headline: Hello`，站点只写 `author: Me`，结果是 `author: Me` 加上 `headline: Hello`。

主题文件不参与内容扫描，即使 `srcDir` 是站点根目录也一样。改动主题的布局、include 或数据会让下一次构建重建所有页面；改动静态资源只重建该资源。

## 主题配置默认值

`theme.yaml` 接受与 `fus.config.yaml` 相同的键。放主题运行所需的最小值，通常是布局、永久链接格式和模板引擎：

```yaml
layout: base
permalink: /blog/:year/:month/:slug/
templateEngine: minijinja
```

站点配置优先。页面 front matter 里的 `layout` 仍可继续覆盖。

## 继承另一个主题

主题可以建立在另一个主题之上，不必复制一份。`theme.yaml` 支持 `extends`，链按「父主题在前、子主题在后」读取：

```yaml
# themes/acme-docs/theme.yaml
extends: base          # themes/base
```

```text
themes/base/           # 布局、include、数据、静态资源
themes/acme-docs/      # 继承 base，只覆盖一个 include
```

子主题没有提供的文件仍然从父主题解析，最上层的祖先优先级最低：子主题的
`_includes/note.jinja` 会替换父主题的，而只有父主题才有的布局照样能找到。
`_data` 沿链按键合并，`static/` 先拷父主题，每个 `theme.yaml` 也按同样顺序
合并在站点自己的配置之前。

相对路径的 `extends`（`..`、`./shared`）相对主题目录解析；只写名字表示站点根下的
`themes/<name>`，`extends: none` 表示到此为止。出现环时会在第一个重复的目录停下，
所以写错的依赖图不会无限递归；`fus check` 读的是同一条链，从父主题继承来的布局
不会被报成缺失。

## 编写主题

1. 主题里不要放正文。文案放进 `_data/i18n/<code>.yaml`，通过 `strings.*` 读取，这样一个主题可以服务所有语言。
2. 站内链接用 `page.base`（带语言前缀），静态资源用 `page.root`（带 `assetBase`）。写死 `/style.css` 会让翻译页和子路径部署失效。
3. 提供 `base` 布局，保持布局链尽量短；页面可以自己写 `layout: post`，不必改主题。
4. `_data` 放配置而不是内容：导航标签、社交链接、少量默认值合适，写死的文章列表不合适。
5. 把主题和站点一起纳入版本管理，或者用 git submodule 共享。Fus 只读取本地文件，构建时不会联网拉取主题。

## 校验与缓存

```bash
fus check --root my-site
fus build --root my-site
```

`check` 会在两层里查找布局与 include，在覆盖之后校验父布局链和 include 目标，主题目录缺失时会报错。增量缓存把主题模板和数据与站点的放在一起做哈希，因此改主题和改本地布局一样都会触发重建。
