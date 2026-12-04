---
title: 指令
description: build、run、serve、check、init、clean、help 與 version，以及各自的選項。
layout: doc
nav: docs
doc: commands
---
# 指令

一個執行檔，八道指令。`build` 是預設，所以不帶參數的 `fus` 會建置目前目錄下的網站。

| 指令 | 作用 |
| --- | --- |
| `build` | 轉譯頁面、複製資源、只寫入有變動的檔案 |
| `run` | 建置後提供服務並監看——預覽的最短路徑 |
| `serve` | 與 `run` 相同的流程，名字給腳本用 |
| `check` | 驗證設定、版面、include、permalink 與草稿，但不寫出檔案 |
| `init [DIR]` | 產生一個完整的範例網站 |
| `clean` | 刪除輸出目錄與增量快取 |
| `theme eject [DIR]` | 把內建主題匯出到 `DIR`（預設 `themes/fus`） |
| `help [CMD]` | 列出指令，或顯示單一指令的用法 |
| `version` | 印出版本號 |

## 選項

| 選項 | 預設 | 適用於 | 說明 |
| --- | --- | --- | --- |
| `--root DIR` | `.` | 全部 | 網站根目錄 |
| `--dest DIR` | 設定中的 `dest` | build、run、serve、check、clean | 覆寫輸出目錄 |
| `--config FILE` | `fus.config.yaml` | build、run、serve、check、clean | 覆寫設定檔 |
| `--port N` | `8000` | run、serve | HTTP 監聽埠 |
| `--force` | 關 | build、run、serve | 忽略增量快取 |
| `--drafts` | 關 | build、run、serve、check | 納入 `draft: true` 的頁面 |
| `-q`、`--quiet` | 關 | build | 不輸出建置摘要 |

## build

```bash
fus build --root my-site
# Built 7 pages, 1 paginated, 2 assets in 3 ms (10 writes, 0 cached)
```

每個頁面都會對它的 front matter、本文、版面與共用資料樹取雜湊。只有雜湊改變的頁面會被
轉譯與寫入，所以重建一個沒動過的網站，除了讀取清單之外沒有任何 I/O。

## run 與 serve

```bash
fus run --root my-site --port 8000
```

`run` 先建置一次，接著在輸出目錄上啟動 HTTP 伺服器，並監看網站根目錄。任何變更都會觸發
增量重建：

```text
[fus] rebuilt 7 pages in 2 ms
```

監看器會忽略設定中的輸出目錄、`.fus-cache` 與 `_build`，因此產生的檔案不會造成重建
迴圈。網站根目錄下的其他目錄會像內容一樣被監看；要控制內容掃描器跳過哪些路徑，請用
另一個 `ignore` 選項。

| 請求 | 提供的檔案 |
| --- | --- |
| `/` | `_site/index.html` |
| `/docs/` | `_site/docs/index.html` |
| `/style.css` | `_site/style.css` |
| 未知 | `404 Not Found` |

`serve` 是同一份實作；這個名字是給已經寫成 `serve` 的腳本用的。

## check

```bash
fus check --root my-site
# warning: content/blog/wip.md: draft, excluded unless --drafts is passed
# Checked 7 pages, 2 assets: 0 errors, 1 warnings
```

`check` 與建置共用同一個掃描器，所以它的 permalink 與 ignore 規則不會和真正的建置
走鐘。發現錯誤時結束碼為 1，因此可以直接當成 CI 的關卡。

## init

```bash
fus init my-site
```

建立目錄、設定檔、兩個版面、一個 include、一個資料檔、五個 Markdown 頁面與一份樣式表。
既有檔案只在內容不同時才會被覆寫，所以 `init` 可以安全地重複執行。

## theme eject

```bash
fus theme eject                  # themes/fus/
fus theme eject themes/mine
fus theme eject --force          # 覆寫你已經改過的檔案
```

```text
themes/fus/
├── _layouts/base.jinja
├── _layouts/post.jinja
└── static/style.css
```

檔案落在 `layouts` 與 `static` 指向的位置。磁碟上的主題目錄優先於內建主題，所以下次建置
就會用這份副本，不必改設定。已存在的檔案預設保留，加 `--force` 才會覆寫。

## clean

```bash
fus clean                 # 輸出 + 快取
fus clean --output        # 保留快取
fus clean --cache         # 保留輸出
```

內容來源永遠不會被動到。

## 結束碼

成功為 `0`；指令失敗或 `check` 發現錯誤時為 `1`。
