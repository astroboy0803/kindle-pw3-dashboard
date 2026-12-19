# 待辦與行程抓取（`dashboard/panel_fetch.lua`）

## 摘要

在背景子行程抓待辦（Google Tasks）、個人（指定的 Google 日曆）與「工作」（發布的 `.ics` 行事曆），寫入快取並記錄更新狀態。

## 職責與邊界

- 負責：讀 `sources.json`、依設定挑日曆、呼叫 [google](../google/spec.md) 與 [ics](../ics/spec.md)、寫 `tasks.json`／`events.json`／`panel_status.json`。
- 不負責：顯示整理（[tasks](../tasks/spec.md)、[agenda](../agenda/spec.md)）、在哪個行程執行（[background](../background/spec.md)）。

## 依賴與前置條件

- `dashboard/store`、`util`、`google`、`ics`、`http`、KOReader `logger`。
- `sources.json`（只在 Kindle，使用者建立）：格式與預設值見 [settings](../settings/spec.md)。
- 執行環境：只在 Kindle 上，背景子行程。

## 公開介面

| 介面 | 輸出 |
|---|---|
| `M.DAYS` | 31（今天到 30 天後） |
| `M.sources()` | `settings.load_sources()` 的結果 |
| `M.run(now)` | 狀態 `{ at, ok_at, errors = { "來源: 錯誤" }, google = "not_authorized"? }`（同時寫入 `panel_status.json`） |

## 資料契約

- `tasks.json`：`{ lists = { {id, title} }, items = { [list_id] = Google 原始項目 }, at }`
- `events.json`：`{ personal = Google 原始事件（加 `_calendar`）, work = ics.expand 實例, from, to, at }`
- `panel_status.json`：見上；`ok_at` 只在全部來源成功時更新，失敗時沿用上一次的值。

## 行為規格

| ID | 行為 |
|---|---|
| PNL-B01 | Google 未授權時跳過 Google，記 `google = "not_authorized"`，**不算錯誤** |
| PNL-B02 | 待辦抓全部清單；任一清單失敗就整批不覆寫 `tasks.json` |
| PNL-B03 | 個人只抓名稱列在 `google_calendars` 的日曆（比對 `summaryOverride` 或 `summary`）；清單為空時只抓主要日曆 |
| PNL-B04 | 事件範圍為今天 00:00 到 31 天後 00:00（台北時間） |
| PNL-B05 | 「工作」下載前去掉網址的 `#…` 片段，逾時 30 秒，用 `ics.parse` 與 `ics.expand` 展開成每日實例 |
| PNL-B06 | 某個來源失敗時保留該來源的舊資料，其他來源照常更新 |
| PNL-B07 | 有錯誤時記錄來源與錯誤代碼到 `crash.log`，不記錄網址或內容 |
| PNL-B08 | `events.json` 只保留 `work`、`personal`、`from`、`to`、`at`；舊版本留下的其他欄位在下次抓取時移除 |

## 實作設計

- 測試接點：無；`ics` 與顯示邏輯另有單元測試，本模組以實機驗證。
