---
title: 認識 Fus
description: 一個原生 MoonBit 靜態網站產生器——以及為什麼那些「無聊」的部分才是重點。
layout: post
nav: blog
date: 2026-12-01
reading_time: 4
tags: [moonbit, ssg, design]
---
大多數靜態網站產生器已經長成應用框架。你得裝一個執行時期、一個套件管理器、幾百個傳遞
相依，以及一個外掛——就為了你真正想做的事：把 Markdown 變成 HTML。

Fus 走反方向。它是一個原生執行檔，讀一個目錄、寫一個目錄。流程有八個階段，公開 API 是
一個門面套件，而整個東西建置本站只要幾毫秒。

## 為什麼是 MoonBit

MoonBit 編譯成原生程式碼，執行時期很小，而且工具鏈預設把警告當錯誤。這樣的組合很適合
建置工具：啟動快、記憶體行為可預測，還有一個不肯放過草率程式碼的編譯器。

這也意味著 `fus` 沒有自己的套件管理器。你的網站裡沒有 `node_modules`、沒有要更新的
lockfile，也不會因為某個相依在週五發了大版本，整個生態就跟著壞掉。

## 資料模型

頁面是檔案，版面是樣板，`_data` 是資料，產生器則是對輸出作用的一個函式。建置刻意維持
這個形狀，並且拿掉了遠端匯入、能上網的外掛市集，以及一個非得跑 JavaScript 的開發
伺服器。

流程依序讀取：

```text
config → templates → data → scan → collections → render → assets → generators
```

每個階段是一個套件，相依只有一個方向。加一種資料格式就是註冊一個解析器；加一個樣板
引擎就是構造一個 `TemplateEngine` 值。建置迴圈並不知道 YAML 或 Jinja 是什麼。

## 它不做什麼

- **沒有用戶端 JavaScript。** 產物是 HTML、CSS 與你自己複製的檔案。
- **沒有 hydration、沒有 islands、沒有把 partial 丟過網路。** 頁面需要互動，那是你的
  腳本，不是產生器的問題。
- **沒有遠端內容。** 內容在磁碟上，這正是增量建置便宜又可重現的原因。
- **沒有主題市集。** 版面就是一個檔案。複製它、改它、據為己有。

## 它做什麼

增量建置會對每個頁面的 front matter、本文、版面與共用資料樹取雜湊，所以沒動過的頁面
連轉譯都不會發生。`fus run` 提供輸出目錄並在存檔時重建。`fus check` 驗證的是建置所用
的同一個掃描器，所以它不可能和真正的建置唱反調。

多語言網站就是一個設定區塊加上語言目錄：URL 得到前綴、`page.strings` 合併翻譯詞條、
集合依語言過濾，所以 `/blog/` 與 `/zh/blog/` 永遠不會混在一起。

## 接下來

藍圖刻意很短：增量監看、給 `check` 的 `--serve` 模式，以及更多資料格式。如果你想要
更大的東西——MDX、圖片處理流程、CMS 橋接——那些註冊表是公開的，門面只有一個 import。

```bash
git clone https://github.com/justjavac/fus
cd fus && moon build --target native --release
```

整個安裝故事就這樣。
