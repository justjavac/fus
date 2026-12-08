---
title: 介绍 Fus
description: 一个原生 MoonBit 静态站点生成器——以及为什么"无聊"的部分才是重点。
layout: post
nav: blog
date: 2026-12-01
reading_time: 4
tags: [moonbit, ssg, design]
---
大多数静态站点生成器已经长成了应用框架：装一个运行时、一个包管理器、几百个
传递依赖，再加一个插件，才做到你真正想要的那件事——把 Markdown 变成 HTML。

Fus 反着来。它是一个原生可执行文件，读一个目录，写一个目录。流水线只有八个
阶段，公开 API 是一个 facade 包，整站构建只要几毫秒。

## 为什么是 MoonBit

MoonBit 编译成原生代码，运行时很小，而且工具链默认把警告当错误。这几点正好
适合构建工具：启动快、内存行为可预测，编译器也不让含糊的代码溜过去。

这也意味着 `fus` 没有自己的包管理器。你的站点里没有 `node_modules`，没有要
更新的 lockfile，也不会因为某个依赖在周五发了个大版本而全线崩掉。

## 数据模型

页面是文件，布局是模板，`_data` 是数据，生成器是对输出做处理的函数。构建管线有意
保留这套形状，同时不做远程 import、能访问网络的插件注册表，以及必须跑 JavaScript
的开发服务器。

流水线按顺序做这些事：

```text
config → templates → data → scan → collections → render → assets → generators
```

每个阶段是一个包，依赖只朝一个方向。加一种数据格式就是注册一个解析器，加一个
模板引擎就是构造一个 `TemplateEngine` 值——构建循环并不知道 YAML 或 Jinja 是
什么。

## 它不做什么

- **没有客户端 JavaScript。** 产物就是 HTML、CSS 和你自己拷进去的文件。
- **没有 hydration、没有 islands、没有跨线传输的片段。** 页面需要交互，那是你的
  脚本，不是生成器的问题。
- **不拉远程内容。** 内容就在磁盘上，这才让增量构建便宜且可复现。
- **没有主题市场。** 布局就是一个文件。拷走、改掉、归你。

## 它做什么

增量构建会把每个页面与它的 front matter、正文、布局和共享数据一起做哈希，
没改动的页面根本不会被渲染。`fus run` 托管输出目录并在保存时重建；`fus check`
复用构建用的扫描器，因此不会与真实构建产生分歧。

多语言站点就是一个配置块加语言目录：URL 自动加前缀，`page.strings` 合并翻译表，
集合按语言过滤，`/blog/` 与 `/zh/blog/` 永不混排。

## 接下来

路线图故意很短：增量监听、`check --serve`、更多数据格式。如果你想要更大的东西
——MDX、图片流水线、CMS 桥接——注册表是公开的，facade 只有一个 import。

```bash
git clone https://github.com/justjavac/fus
cd fus && moon build --target native --release
```

安装故事就这些。
