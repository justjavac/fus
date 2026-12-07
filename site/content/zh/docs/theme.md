---
title: 主题
description: 在站点之间复用布局、include、数据与静态资源。介绍主题查找顺序、站点文件如何覆盖主题，以及如何编写主题。
layout: doc
nav: docs
doc: theme
---
# 主题

主题就是一组默认值。Fus 先加载主题，再加载你的站点，所以留在站点里的同名文件总是生效。没有插件注册表，也没有安装步骤：主题只是磁盘上的目录。

本站就在使用主题：`themes/fus/_layouts/base.jinja` 与 `themes/fus/_includes/header.jinja` 来自主题；页面内容、文档导航、页脚和样式表在站点里。

现成的起点见[主题列表]({{ page.base | safe }}/themes/)。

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
