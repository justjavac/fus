---
title: 沒有高亮函式庫的語法高亮
description: 一個自成一體的 tokenizer 怎麼取代語法高亮函式庫，以及它的代價。
layout: post
nav: blog
date: 2026-11-24
reading_time: 4
tags: [moonbit, markdown, design]
---
為程式碼區塊上色看起來是個已解決的問題：裝個函式庫、設個主題、送出 200 KB 的
JavaScript。但 Fus 沒有 JavaScript 執行環境，也沒有相依樹可以藏一個高亮器，於是要嘛
自己寫一個，要嘛不要。

## 限制

轉譯器只輸出 HTML。一個會產生 `<span class="hl-kw">` 的高亮器就夠了；顏色屬於網站的
樣式表。這讓問題換了個樣子：我們需要的是 tokenizer，不是主題引擎，也不是語言伺服器。

所以需求很窄：

1. 認得 MoonBit 網站實際會用到的語言。
2. 永遠不遺失、不調換任何字元。
3. 只輸出 span 與類別名稱。
4. 小到可以一次讀完。

## 怎麼運作

一個 `LangSpec` 描述一種語言：關鍵字、行註解前綴、有沒有區塊註解、哪些引號會開啟字串，
以及 `key:` 這種配對要不要當成屬性高亮。

```moonbit
priv struct LangSpec {
  keywords : Array[String]
  line_comments : Array[String]
  block_comment : Bool
  quotes : String
  key_colon : Bool
}
```

Tokenizer 依序把程式碼走一遍：

- 空白原樣複製
- 行註解或區塊註解變成一個 token
- 引號包起來的片段變成 `hl-str`，並尊重反斜線轉義
- 數字開啟 `hl-num`
- 識別字依上下文變成 `hl-kw`、`hl-attr`、`hl-fn` 或 `hl-typ`，否則就是純文字
- 其他一律轉義後複製

標記語言需要第二個小掃描器，因為 HTML 不是 C 系語言：它追蹤 `<tag`、屬性名稱、引號
值，以及 `<!-- -->` 註解。

## 兩個值得解釋的決定

**只做 HTML 轉義，不做消毒。** cmark 會轉義程式碼區塊的內容，所以 tokenizer 先解開
`&lt;`、`&gt;`、`&quot;` 與 `&#39;`，對真正的文字切 token，再把每個 token 轉義回去。
先解碼，`hl-str` 與 `hl-tag` 才看得到真正的字元。

**不認得的語言原樣通過。** 如果 fence 寫的是 `kotlin` 而沒有對應的 spec，區塊會被轉義
輸出，不含任何 span。少一點顏色是外觀問題；程式碼被弄壞是正確性問題。

## 代價

- 沒有逐 token 的錯誤復原：一個壞掉的字串可能吞掉整個區塊剩下的部分。對文件範例可以
  接受，因為它們本來就是合法的。
- 沒有語意分析：函式只是「後面接著 `(` 的識別字」，不是解析過的符號。這是高亮器，不是
  編譯器。
- 語言覆蓋刻意很小。加一種語言就是一個 `match` 分支加一份關鍵字清單。

## 回報

本站的 Markdown 頁面連同高亮大約一毫秒轉譯完成。除了那十條 `hl-*` 規則之外沒有主題
CSS 要下載，而且輸出在 `view-source` 裡很好讀，因為它就只是 span。

```html
<span class="hl-kw">fn</span> main {
  <span class="hl-fn">println</span>(<span class="hl-str">"hello"</span>)
}
```

如果你需要更多語言，tokenizer 在 `src/highlight/highlight.mbt`，含註解大約 650 行。
