---
title: 关于
description: Fus 为何存在、架构如何组织，以及为什么纯文本产物对 AI 友好。
layout: base
nav: about
prose: true
---
# 关于 Fus

Fus 是面向 [MoonBit](https://www.moonbitlang.com) 的静态站点生成器。它读取一个装着
Markdown、模板与数据的目录，写出一个装着 HTML、CSS 与静态资源的目录。整个工作由一个
原生可执行文件完成，产物不需要自带运行时。

## 名字

*Fus* 出自《上古卷轴 5：天际》的龙语，是龙吼 **Fus Ro Dah**（不卸之力）的第一个
词，意为「力」。它读起来又像英文的 *fuse*：内容与模板在构建时熔合，浏览器端不剩
任何需要拼装的东西。

## 为什么做它

- **只做 native。** 一个可执行文件，没有运行时，没有 `node_modules`。CLI 与开发
  服务器需要文件系统与 socket API，这正是 native 目标提供的。
- **库是主体，CLI 是薄壳。** 命令表（`src/cli`）与开发服务器（`src/serve`）都是库，
  模块根只保留 `main`；其余每个包只做一件事。
- **返回数据，不打印。** 库只返回值，只有 CLI 面向用户输出。
- **朴素的产物。** HTML、CSS 和拷贝的文件。没有 hydration，没有下季度要升级的框架。

## 架构

构建是一条八阶段的流水线：

```text
config → templates → data → scan → collections → render → assets → generators
```

每个阶段是一个包，依赖只朝一个方向。数据格式、页面格式与模板引擎都是可注册的值：
新增 YAML、Markdown 或 Jinja 不会碰到构建循环。facade 包把这些扩展点暴露给嵌入 Fus
的程序，可执行文件只负责解析参数和打印摘要。

这种形状有实际好处：`check` 与 `build` 共用扫描器，校验关卡不会和真实构建产生分歧；
构建失败时上一次的产物仍在；代理读源码时看到的是一堆普通文件。

## AI 原生

接口就是纯文本：内容是带 front matter 的 Markdown，数据是 YAML / JSON / TOML / INI / CSV / TSV，
CLI 的参数集合固定。没有后台状态需要对账。

- `llms.txt` 与 `llms-full.txt` 发布链接索引和原始页面正文，检索工具可以直接消费。
- `fus check` 校验配置、布局与 permalink，出错时非零退出——代理可以把它当作停止条件。
- `fus build` 写出确定性的文件，构建后出现的 diff 是真正的信号。
- `site.url`、canonical、hreflang 与 JSON-LD 为每个页面给模型和爬虫稳定的上下文。

## 性能

构建耗时是毫秒级：流水线只有一趟原生执行，内容没变化时第二次构建一个文件都不写。
运行时成本就是发一个静态文件：没有应用服务器、hydration 或前端路由。实测数据与取舍
见[性能页面](../docs/performance/)。

## 状态

版本 0.2.1。流水线、增量缓存、生成器、多语言站点、SEO/GEO 产物、分类法、搜索索引、
资产指纹与文档版本都已就位；1.0 之前 API 仍可能调整。刻意缺失的部分列在
[路线图](https://github.com/justjavac/fus/blob/main/docs/references/roadmap.md) 里。

## 协议

MIT。欢迎在 [github.com/justjavac/fus](https://github.com/justjavac/fus) 提 issue 与 PR。
