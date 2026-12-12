---
title: AI 原生
description: Fus 在設計上就是 AI 原生的：輸入全是文字，指令都是確定性的，還有一個真正的停止條件；再加上交給代理的上下文與提示詞。
layout: doc
nav: docs
doc: ai
---
# AI 原生

大多數工具是事後才接上 AI：儀表板裡加個對話框、做個外掛、開一個託管介面。Fus 走的
是另一條路——從第一行程式碼起，它就按「代理能像人一樣完成所有事」來設計，用的還是
同一批檔案、同一套指令，不需要任何內部通道。

這來自三個性質：

- **介面就是文字。** 內容是帶 front matter 的 Markdown，資料是 YAML / JSON / TOML /
  INI / CSV / TSV，樣板是 Jinja 或 Liquid。沒有代理看不見的儀表板狀態。
- **一個二進位檔，沒有相依圖。** `moon install justjavac/fus` 得到單一執行檔；
  不需要重建 `node_modules`，也沒有要守著的常駐程式。
- **每個結論都能驗證。** `fus check` 遇到設定、版面、include 或 permalink 錯誤時以
  非零碼結束；`fus build` 把普通檔案寫進 `_site`。代理可以自證，而不是自述。

後面就是照著做的手冊：該給代理什麼上下文、哪些提示詞有效、怎麼讓這個迴圈保持誠實。

## 給代理上下文

按以下順序把代理指向：

1. 你的儲存庫：先看 `AGENTS.md` 的規則，再以 `README.md` 和 `docs/references/` 為準。
2. `https://fus.justjavac.com/llms.txt`——帶說明的頁面索引。
3. `https://fus.justjavac.com/llms-full.txt`——用於深度檢索的原始頁面正文。
4. 本站文件，尤其是[快速開始](../)、[指令](../commands/)與[設定](../configuration/)。

`llms.txt` 和 `llms-full.txt` 由 `llms` 產生器寫出，預設開啟。若站台把它關掉了，在
`fus.config.yaml` 裡重新打開：

```yaml
generate:
  llms: true
```

指令集同樣固定：`init`、`check`、`build`、`pages`、`snapshot`、`diff`、
`agent-init`、`run`、`clean`，參數穩定，都寫進了 `llms.txt`。所有會回傳結果的
指令都接受 `--json`，代理不必解析自然語言摘要。`fus init` 與 `fus agent-init`
也會把同樣的規則寫進網站的 `AGENTS.md` 受管段落。

## 提示詞範本

**從零建站**

```text
使用 Fus（MoonBit 原生靜態網站產生器）。先讀 llms.txt 以及 Getting started /
Configuration 頁面。
1. 執行 `fus init my-site`。
2. 設定標題、URL 與兩種語言（預設 en，另有 zh）。
3. 用雙語寫首頁、文件頁和關於頁。
4. 保持 sitemap、robots 與 llms 產生器開啟。
5. 執行 `fus check` 與 `fus build`，回報輸出摘要。
```

**給既有網站加頁面**

```text
在 content/en/docs/deploy.md 新增 Markdown 頁面，並在
content/zh/docs/deploy.md 新增中文翻譯。front matter 包含 title、description
和 doc: deploy。把兩個連結加入文件導覽。每個程式碼範例都要能直接複製執行。
回報成功前先執行 fus check 和 fus build。
```

**稽核現有網站**

```text
稽核這個 Fus 網站的 SEO 與 GEO：每個頁面是否有 description、canonical、
hreflang、JSON-LD，以及 sitemap.xml、robots.txt、llms.txt 是否產生。
只修樣板/設定問題，不改文風。每次修改後執行 fus check 和 fus build。
```

## 要求它走這個迴圈

```bash
# 1. 讀：用機器可讀的輸出看現況，不必啟動伺服器
fus check --root . --json
fus pages --root . --json
fus pages --root . --explain about.md --json   # 某個檔案為何被跳過

# 2. 寫：代理只編輯 content/、_layouts/、_data/ 與 fus.config.yaml

# 3. 驗證：結構問題快速失敗
fus check --root . --json        # 有錯誤時結束碼為 1

# 4. 建置：產出可審閱的檔案
fus build --root . --json

# 5. 證明改了什麼：先存快照，改完重建再比較
fus snapshot --root . base.json
fus build --root . --json
fus diff --root . base.json --json   # 有差異時結束碼為 1

# 6. 檢查：看產生的 HTML 與附帶產物
ls _site
head -40 _site/llms.txt
```

快照會為每個產生的檔案記錄雜湊，並為 HTML 記錄 `title`、`canonical`、
`hreflang`、`json_ld` 與 `template_error`，所以即使本文不變，中繼資料的改變也看得出來。

明確告訴代理：**不要手動編輯 `_site/` 或 `.fus-cache/`**、
**不要為了看建置結果而啟動 `serve` 或 `run`**、
**`fus check --json` 回報錯誤時就不算完成**。

## 讓網站更易被模型讀取

最好的 GEO 其實就是良好的結構：

- 每個頁面寫不同的 `description`；它會進入 meta 標籤、Open Graph、JSON-LD 和
  `llms.txt`。
- 一頁一個主題，使用真正的 `<h2>` / `<h3>` 標題。模型檢索的是段落，不是含糊的宣傳語。
- 把內容寫進 Markdown，而不是 JavaScript 繪製的小元件。需要 hydration 才看得見的內容，
  爬蟲看不到。
- 設定 `site.url`，讓 canonical、hreflang 與 sitemap 保持一致。
- 加入[結構化資料](../seo/)，並把 `llms.txt` 放進頁尾，方便代理發現。
- 讓翻譯保持平行（`content/en/x.md` 與 `content/zh/x.md`），這樣 `page.langs` 指向真正
  的替代頁面。

## 護欄

- 產生的文字只是草稿：事實性內容要由人核對。
- 在 CI 裡跑 `fus check`，不要只信代理自己的回報。
- 提交內容與樣板，不要提交 `_site/`。
- 提示詞限定目錄。短而具體的任務產生的 diff 更小、更容易審閱，勝過「重寫整個網站」。
