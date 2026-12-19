# 行程實例（`dashboard/agenda.lua`）

## 摘要

把 Google Calendar events.list 的事件轉成與 [ics](../ics/spec.md) 相同格式的「行程實例」，並提供依日期篩選、計算一筆行程在當天的時間範圍等小工具。本模組不含任何顯示邏輯。

## 職責與邊界

- 負責：
  - Google Calendar events.list 的正規化（時區換算、全天、跨日、取消、去重、日期範圍）。
  - 依日期篩選行程實例。
  - 一筆行程在當天的 `[開始, 結束)` 分鐘數，與 `HH:MM` 互轉。
- 不負責：
  - ics 解析與週期展開（[ics](../ics/spec.md)）。
  - 網路請求、OAuth、快取（[panel_fetch](../panel_fetch/spec.md)、[google](../google/spec.md)）。
  - 排序、狀態文字（全天／進行中）、分頁與日期標籤，由使用這份資料的畫面自行決定。

## 使用情境

- [panel_fetch](../panel_fetch/spec.md) 把 Google 日曆的 events.list 結果存進快取；畫面讀取後呼叫 `agenda.normalize(items, from, to)` 得到行程實例。發布的 `.ics` 行事曆由 `ics.expand` 直接產生同格式的實例。
- 畫面用 `agenda.for_date(items, date)` 取某一天的行程，再用 `agenda.span(item)` 判斷是否已開始或結束。

## 依賴與前置條件

- 外部服務：Google Calendar API events.list（`singleEvents=true`，見 [dependencies/README.md](../../dependencies/README.md)）。
- 依賴：[util](../util/spec.md)。
- 執行環境：純 Lua。
- 前提：Kindle 本地時區為台北，時間換算的結果都是台北時間。

## 公開介面

| 介面 | 輸入 | 輸出 | 失敗 |
|---|---|---|---|
| `M.normalize(api_items, from?, to?)` | events.list 的 `items`（可含 `_calendar`）；日期範圍 `[from, to]`（含頭含尾） | 行程實例陣列 | 壞項目略過 |
| `M.for_date(items, date)` | 行程實例陣列、`"YYYY-MM-DD"` | `{ { src = 實例, idx = 原陣列位置 }, ... }` | `items` 非 table 回空陣列 |
| `M.span(item)` | 一筆行程實例 | `start_min, finish_min`；全天或沒有開始時間回 `nil` | — |
| `M.hm_to_min(s)` | `"HH:MM"` 或 `"H:MM"` | 分鐘數 | 非字串或格式不對回 `nil` |
| `M.min_to_hm(n)` | 分鐘數 | `"HH:MM"` | — |
| `M.NO_TITLE` | — | `"（無標題）"`，給畫面在標題空白時使用 | — |

測試用的內部函式：`M._parse_datetime`。

## 資料契約

**行程實例**（ics.expand、ics.day、normalize 的輸出都相同）：

```lua
{ date = "2026-12-19"|nil, start = "09:30", finish = "10:00"|"24:00"|nil,
  all_day = bool, title = "週會", cancelled = bool, calendar = "家庭"|nil, uid = …|nil }
```

`date` 為 `nil` 時視為「已經是要顯示那天的行程」（例如 `ics.day` 的結果）。

## 行為規格

| ID | 行為 |
|---|---|
| AGD-B01 | `for_date` 只留 `date` 等於目標日期或沒有 `date` 的項目；`cancelled=true` 與非 table 的項目略過；保留原陣列位置 `idx`，供呼叫端做穩定排序。 |
| AGD-B02 | `span`：沒有 `finish` 或 `finish == start` 時視為 1 小時（最多到 24:00）；`finish` 早於 `start`、超過 24:00 或為 `"24:00"` 時視為到當天 24:00（跨午夜的第一天）；全天或沒有開始時間回 `nil`。 |
| AGD-B03 | `hm_to_min` 把 `"H:MM"`／`"HH:MM"` 轉成分鐘數，`min_to_hm` 轉回兩位數格式。 |
| AGD-B04 | `normalize` 有時間的事件：任何時區偏移（Z、+08:00、-05:00）都換成台北時間，可能換到不同日期。 |
| AGD-B05 | `normalize` 全天事件：`end.date` 不含（RFC 5545），每天各一筆 `all_day`；正確跨年。 |
| AGD-B06 | `normalize` 跨日有時間事件：第一天到 `"24:00"`，之後每一天（含最後一天）都是全天，與 ics 的 ICS-B10 一致；剛好午夜結束時不多產生一天。 |
| AGD-B07 | `normalize`：`status="cancelled"` 標 `cancelled=true`（不刪除，由使用端略過）；同一 iCalUID 在同一天同一開始時間只留一筆；`_calendar` 轉成 `calendar`；只輸出 `[from, to]`（含頭含尾）範圍內的日期；結果依日期與時間排序。 |
| AGD-B08 | `nil`、非 table、缺欄位或日期格式錯的項目不會讓 `normalize`、`for_date` 當掉。 |

## 錯誤與失敗行為

- 所有函式容錯，壞資料略過，不 throw。

## 待釐清

- 時間換算假設 Kindle 本地時區為台北，見 UTL-M01。

## 實作設計

- 實作位置：[kindle/dashboard.koplugin/dashboard/agenda.lua](../../kindle/dashboard.koplugin/dashboard/agenda.lua)
- 執行環境：純 Lua。
- 測試接點：`_parse_datetime` 公開給測試；`spec/helpers.lua` 的 `H.load_without_koreader()` 確認不載入 KOReader 模組。
