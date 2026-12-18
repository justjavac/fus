---
title: 指令
description: build、run、serve、check、init、clean、help 與 version，以及各自的選項。
layout: doc
nav: docs
doc: commands
---
# 指令

一個執行檔，一組指令。`build` 是預設，所以不帶參數的 `fus` 會建置目前目錄下的網站。

| 指令 | 作用 |
| --- | --- |
| `build` | 轉譯頁面、複製資源、只寫入有變動的檔案 |
| `run` | 建置後提供服務並監看——預覽的最短路徑 |
| `serve` | 與 `run` 相同的流程，名字給腳本用 |
| `check` | 驗證設定、版面、include、連結與樣板；在記憶體中渲染，不寫檔案 |
| `pages` | 列出掃描到的頁面、URL 與跳過原因 |
| `snapshot [FILE]` | 為產生的檔案記錄雜湊，供之後比較 |
| `diff [BASELINE]` | 與快照比較；有差異時結束碼為 1 |
| `init [DIR]` | 產生一個完整的範例網站 |
| `agent-init` | 在 `AGENTS.md` 插入或更新受管的 agent 段落 |
| `theme eject [DIR]` | 把內建主題寫成可編輯的檔案 |
| `clean` | 刪除輸出目錄與增量快取 |
| `help [CMD]` | 列出指令，或顯示單一指令的用法 |
| `version` | 印出版本號；`--json` 輸出 `{ command, ok, version }` |

## 選項

| 選項 | 預設 | 適用於 | 說明 |
| --- | --- | --- | --- |
| `--root DIR` | `.` | 全部 | 網站根目錄 |
| `--dest DIR` | 設定中的 `dest` | build、run、serve、check、clean | 覆寫輸出目錄 |
| `--config FILE` | `fus.config.yaml` | build、run、serve、check、clean | 覆寫設定檔 |
| `--port N` | `8000` | run、serve | HTTP 監聽埠 |
| `--explain PATH` | 關 | pages | 只解釋一個來源檔（相對於 `srcDir`），而不是列出全部 |
| `--json` | 關 | build、check、version、clean、init、agent-init、pages、snapshot、diff、theme eject | 在 stdout 輸出單行 JSON |
| `--force` | 關 | build、run、serve、init | 忽略增量快取；對 `init` 表示覆寫既有網站 |
| `--drafts` | 關 | build、run、serve、check | 納入 `draft: true` 的頁面 |
| `--no-render` | 關 | check | 跳過記憶體渲染，只做結構檢查 |
| `--cache`、`--output` | 兩者都刪 | clean | 只刪一側：`--cache` 保留輸出，`--output` 保留快取 |
| `-q`、`--quiet` | 關 | build | 不輸出建置摘要 |

## build

```bash
fus build --root my-site
# Built 7 pages, 1 paginated, 2 assets in 3 ms (10 writes, 0 cached)
fus build --root my-site --json
# {"command":"build","ok":true,"pages":7,"generated":1,"assets":2,"writes":0,"cached":10,"elapsed_ms":3,"warnings":[],"template_errors":[]}
```

每個頁面都會對它的 front matter、本文、版面與共用資料樹取雜湊。只有雜湊改變的頁面會被
轉譯與寫入，所以重建一個沒動過的網站，除了讀取清單之外沒有任何 I/O。

`assets` 統計的是網站應有的資源數——網站 `static/`、主題的靜態檔與內建樣式表——
所以快取重建時它不變；這次實際做了多少事看 `writes`。`check --json` 報的是同一個數。

`FUS_DEBUG=1` 會逐階段印出耗時。從「建置很慢」到「該看哪段程式」，
這些標籤是最快的路徑：

```text
config loaded → loading layouts → loading data → computing cache →
rendering pages → pagination → assets → alternate outputs → generators →
removing stale outputs → writing manifest
```

## run 與 serve

```bash
fus run --root my-site --port 8000
```

`run` 先建置一次，接著在輸出目錄上啟動 HTTP 伺服器，並監看網站根目錄。每一批事件都會
先被判斷，再決定要做什麼：

```text
[fus] rebuilt 7 pages in 2 ms
[fus] copied 1 asset(s); no rebuild needed
```

到不了輸出的變更——編輯器的 swap 檔、`.git` 的索引、`node_modules`——什麼都不做。變更
靜態檔案時只把它複製到對應的輸出路徑；開啟 `assetHash` 或 `imageDimensions` 時會退回
完整建置，因為頁面會用到檔案的名稱或固有尺寸。其餘變更走增量快取建置。

監看器會忽略設定中的輸出目錄、`.fus-cache`、`_build`、`node_modules`、`.git`、`.hg`
與 `.svn`。內容掃描另有 `ignore` 選項，它控制的是另一份清單。

| 請求 | 提供的檔案 |
| --- | --- |
| `/` | `_site/index.html` |
| `/docs/` | `_site/docs/index.html` |
| `/style.<hash>.css` | `_site/style.<hash>.css` |
| 未知 | `404 Not Found` |

`serve` 是同一份實作；這個名字是給已經寫成 `serve` 的腳本用的。

## check

```bash
fus check --root my-site
# warning: content/blog/wip.md: draft, excluded unless --drafts is passed
# Checked 7 pages, 2 assets: 0 errors, 1 warnings
fus check --root my-site --json
# {"command":"check","ok":true,"errors":0,"warnings":1,"pages":7,"assets":2,"issues":[{"level":"warning","message":"..."}]}
```

`check` 與建置共用同一個掃描器，所以它的 permalink 與 ignore 規則不會和真正的建置
走鐘。它也會檢查 Markdown 與 HTML 中的站內斷鏈，並忽略程式碼範例與外部 URL。
發現錯誤時結束碼為 1，因此可以直接當成 CI 的關卡。

樣板編譯失敗不會拋出例外：引擎會在頁面裡寫入 `<!-- template error -->` 註解，建置
照樣把它寫出去，只留下一則警告。因此 `check` 還會在記憶體中把網站渲染一次——同樣的
資料、同樣的集合、同樣的引擎——只是不寫任何檔案，並按檔案逐一報錯。它不會寫
`_site`、不會寫 `.fus-cache`，也不會刪除任何東西。這一輪渲染就是 `check` 耗時接近
一次無快取建置的原因；`--no-render` 可以退回只做結構檢查的快速模式。

## 面向 agent 的指令

`pages`、`snapshot` 與 `diff` 讓建置過程可以檢查，不必啟動開發伺服器。三者都支援
`--json`；`pages --explain PATH` 還會給出某個檔案被納入或跳過的設定依據。

```bash
fus pages --root my-site --json
fus pages --root my-site --explain drafts/wip.md --json
fus snapshot --root my-site base.json
fus diff --root my-site base.json --json
```

快照為每個產生的檔案保存雜湊，並記錄 HTML 的 `title`、`canonical`、`hreflang`、
`json_ld` 與 `template_error`。快照路徑相對於目前目錄。`diff` 在檔案新增、刪除或
改變時結束碼為 1，代理與 CI 都能據此證明一次改動到底改了什麼。加上 `--json`
會回傳三個帶雜湊的陣列；不加則每個差異檔案一行，並給出把目前輸出接受為新基線的
`snapshot` 指令。

`--explain` 的路徑相對於 `srcDir`（寫 `drafts/wip.md`，不是
`content/drafts/wip.md`）。比對不到任何檔案時結束碼為 1，而不是回傳空清單：
「沒有這個檔案」與「沒有被跳過的檔案」是兩個不同的答案。

`fus agent-init --root my-site` 會把這些規則寫進 `AGENTS.md` 的受管段落；
`fus init` 為新網站寫入同樣的段落。`BEGIN`/`END` 標記之外的內容不會被改動。

## init

```bash
fus init my-site
```

建立目錄、設定檔、`AGENTS.md`、一個版面槽位（`_layouts/head.jinja`）、一個 include、
一個資料檔與五個 Markdown 頁面。網站由內建主題渲染，所以開箱即有文件骨架、樣式表與 SEO 標籤；
這個槽位示範如何只增加其中一塊，而不替換整個骨架。既有網站會被保留，除非傳入
`--force`；使用 `--force` 時，只有內容不同才會被覆寫。

## theme eject

```bash
fus theme eject            # 寫到 themes/fus
fus theme eject my-theme   # 寫到 my-theme
```

把編譯進二進位的佈景主題寫成 `DIR`（預設 `themes/fus`）下的檔案：
`_layouts/base.jinja`、`post.jinja`、`head.jinja`、四個 include 槽位、
`static/style.css` 與一份 `README.md`。這是副本而非連結：Fus 會持續改進編譯版
佈景主題，這些檔案不會跟著變。升級時把它 eject 到空目錄再 `diff -r`。
`DIR` 非空時預設保留，只有 `--force` 才覆寫。

## clean

```bash
fus clean                 # 輸出 + 快取
fus clean --output        # 保留快取
fus clean --cache         # 保留輸出
```

內容來源永遠不會被動到：`dest` 指向網站根或來源目錄時會被拒絕。

## 結束碼

成功為 `0`；指令失敗或 `check` 發現錯誤時為 `1`。`fus help` 指定不存在的指令也算失敗，
這樣腳本裡的錯字不會被當成成功。
