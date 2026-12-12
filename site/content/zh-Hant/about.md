---
title: 關於
description: Fus 為何存在、架構如何組織，以及為什麼純文字產物對 AI 代理友善。
layout: base
nav: about
prose: true
---
# 關於 Fus

Fus 是給 [MoonBit](https://www.moonbitlang.com) 的靜態網站產生器。它讀取一個裝著
Markdown、樣板與資料的目錄，寫出一個裝著 HTML、CSS 與資源的目錄。一個原生執行檔做完
全部工作；產物本身不需要任何執行時期。

## 名字

*Fus* 是《上古卷軸 V：無界天際》龍語中的一個詞。它是龍吼 **Fus Ro Dah**——*不卸之力*
——的第一個字，意思是「力量」。當成英文讀，它也呼應 *fuse*：內容與樣板在建置時熔在
一起，瀏覽器裡沒有東西要組裝。

## 為何存在

- **只做原生。** 一個執行檔、沒有執行時期、沒有 `node_modules`。CLI 與開發伺服器需要
  檔案系統與 socket API，那正是原生目標提供的東西。
- **一個函式庫，配一層薄薄的 CLI。** 指令表（`src/cli`）與開發伺服器（`src/serve`）
  都是函式庫；模組根只放 `main`。其餘每個套件都只有一件事要做。
- **用資料回報，不用閒聊。** 函式庫回傳值；只有 CLI 負責印出。
- **產物就是純文字。** HTML、CSS 與複製的檔案。沒有東西要 hydrate，下一季也沒有東西
  要升級。

## 架構

建置是八個階段組成的流程：

```text
config → templates → data → scan → collections → render → assets → generators
```

每個階段是一個套件，相依方向只有一邊。資料格式、頁面格式與樣板引擎都是「值的註冊表」：
加入 YAML、Markdown 或 Jinja 永遠不會動到建置迴圈。門面套件把這些擴充點暴露給嵌入
Fus 的程式；執行檔只負責解析參數與印出摘要。

這個形狀有實際好處。`check` 與 `build` 共用同一個掃描器，所以驗證關卡不會和建置實際
做的事走鐘。建置失敗時先前的產物原封不動。而讀原始碼的代理，可以把整條工具鏈當成普通
檔案找出來。

## AI 原生

純文字就是介面：內容是帶 front matter 的 Markdown，資料是 YAML/JSON/TOML/INI/CSV/TSV，CLI
有一組固定的參數。沒有儀表板狀態需要對帳。

- `llms.txt` 與 `llms-full.txt` 以檢索工具本來就看得懂的格式，發佈連結索引與原始頁面
  正文。
- `fus check` 驗證設定、版面與 permalink，有錯就以非零碼結束——代理可以拿它當停止
  條件。
- `fus build` 寫出確定性的檔案，所以產生之後的 diff 是真實的訊號。
- `site.url`、canonical URL、hreflang 與 JSON-LD 為模型與爬蟲提供每個頁面穩定的上下文。

## 效能

建置時間以毫秒計，因為這條流程就是一次原生掃過；內容沒變的第二次建置什麼都不寫。執行
時期的成本就是提供一個靜態檔案的成本：沒有應用伺服器、沒有 hydration、沒有用戶端
路由器。實測數字與推理在[效能頁面](../docs/performance/)。

## 狀態

版本 0.2.1。流程、增量快取、產生器、多語言網站、SEO/GEO 產物、分類法、搜尋索引、
資產指紋與文件版本都已就位；API 在 1.0 之前仍可能變動。[藍圖](https://github.com/justjavac/fus/blob/main/docs/references/roadmap.md)
列出刻意還沒做的部分。

## 授權

MIT。歡迎在 [github.com/justjavac/fus](https://github.com/justjavac/fus) 提出 issue 與
pull request。
