---
title: 不依赖高亮库的代码高亮
description: 一个自研 tokenizer 取代语法高亮库，代价是什么。
layout: post
nav: blog
date: 2026-11-24
reading_time: 4
tags: [moonbit, markdown, design]
---
给代码块做高亮看起来是个已解决的问题：装个库、配个主题、发 200 KB JavaScript。
但 Fus 没有 JS 运行时，也没有依赖树可以藏一个高亮库，所以只有两个选择：自己写，
或者不做。

## 约束

渲染器只输出 HTML。高亮只要产出 `<span class="hl-kw">` 就够了，颜色归站点的
样式表管。这把问题重新定义了：我们需要的是 tokenizer，不是主题引擎，更不是
语言服务器。

于是需求变得很窄：

1. 认识 MoonBit 站点真正会用到的语言。
2. 绝不丢失或重排任何一个字符。
3. 只输出 span 和 class。
4. 小到可以一次读完。

## 做法

一个 `LangSpec` 描述一种语言：关键字、行注释前缀、有没有块注释、哪些引号开启
字符串，以及 `key:` 这类键值对是否要高亮成属性。

```moonbit
priv struct LangSpec {
  keywords : Array[String]
  line_comments : Array[String]
  block_comment : Bool
  quotes : String
  key_colon : Bool
}
```

tokenizer 从头到尾扫一遍：

- 空白原样拷贝
- 行注释或块注释整体是一个 token
- 引号串成为 `hl-str`，处理反斜杠转义
- 数字开头进入 `hl-num`
- 标识符按上下文变成 `hl-kw`、`hl-attr`、`hl-fn` 或 `hl-typ`，否则按普通文本
- 其它字符转义后拷贝

HTML 另有一个小扫描器，因为标记语言不是 C 系语言：它要跟踪 `<tag`、属性名、
带引号的值和 `<!-- -->` 注释。

## 两个值得解释的决定

**先解码，再 tokenize。** cmark 输出的代码块内容是转义过的，所以 tokenizer 先
把 `&lt;`、`&gt;`、`&quot;`、`&#39;` 还原成真实字符，切分完再把每个 token 转义
回去。先解码，`hl-str` 和 `hl-tag` 才能看到真正的字符。

**未知语言原样输出。** 如果围栏写的是 `kotlin` 而没有对应 spec，就只转义、不加
片段。漏掉高亮只是观感问题，把代码搞坏才是正确性问题。

## 代价

- 没有逐 token 的错误恢复：一个没闭合的字符串会吞掉后面的内容。文档里的代码
  片段本来就合法，可以接受。
- 没有语义分析：函数只是"后面跟着 `(` 的标识符"，不是解析后的符号。这是高亮器，
  不是编译器。
- 语言覆盖故意很小。加一门语言就是加一个 `match` 分支和一组关键字。

## 收益

这个站点的 Markdown 页面渲染大约一毫秒，包含高亮。除了十条 `hl-*` 规则之外
没有要下载的主题 CSS，产物在 `view-source` 里也读得懂，因为它就是 span。

```html
<span class="hl-kw">fn</span> main {
  <span class="hl-fn">println</span>(<span class="hl-str">"hello"</span>)
}
```

如果还不够用，tokenizer 在 `src/highlight/highlight.mbt`，算上注释约 650 行。
