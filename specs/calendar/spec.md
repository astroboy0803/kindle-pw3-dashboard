# 月曆格與台灣假日（`dashboard/calendar.lua`）

## 摘要

解析台灣辦公日曆 JSON，產生月曆的 6×7 格（每格標出週末、國定假日、補班、今天與選用的個人休假），並告訴抓取端需要哪些年度的資料。本模組不含說明文字等顯示邏輯。

## 職責與邊界

- 負責：
  - 假日資料解析與合併。
  - 每格的分類（放假、國定、補班、今天、個人休假）。
  - 個人休假資料的格式整理。
  - 需要下載的年度。
- 不負責：
  - 下載與快取（[fetcher](../fetcher/spec.md)）。
  - 月曆的繪製、切換月份、假日說明文字，由使用這份資料的畫面自行決定。

## 使用情境

- [fetcher](../fetcher/spec.md) 依 `years_needed(now)` 下載缺少的年度，以 `parse_tw` 解析後存進快取。快取中的 `holiday_years` 以字串為 key。
- 畫面重畫月曆時呼叫 `calendar.month_grid(y, m, today, holidays, leaves)`；不需要標個人休假時 `leaves` 傳空表或 `nil`。

## 依賴與前置條件

- 外部資料：ruyut/TaiwanCalendar 年度 JSON（人事行政總處辦公日曆，每年一份，含是否放假與節日名稱；見 [dependencies/README.md](../../dependencies/README.md)）。
- 依賴：[util](../util/spec.md)。
- 執行環境：純 Lua。

## 公開介面

| 介面 | 輸入 | 輸出 | 失敗 |
|---|---|---|---|
| `M.parse_tw(arr)` | 年度 JSON 陣列 | `{ ["YYYY-MM-DD"] = { holiday, name? } }` | 非陣列回 `{}, "calendar: not an array"`；壞項目略過 |
| `M.merge(...)` | 多個 parse_tw 結果 | 合併表 | 非 table 參數略過 |
| `M.has_year(holidays, year)` | 假日表、年 | 布林 | — |
| `M.month_grid(year, month, today, holidays, leaves)` | `today`：tm table、epoch、`"YYYY-MM-DD"` 或 `nil` | `grid[1..6][1..7]` | 缺假日資料時只依星期分類 |
| `M.base_kind(year, month, day, holidays)` | — | `kind, makeup`（不含個人休假） | — |
| `M.norm_leaves(leaves)` | leaves（兩種寫法，見資料契約） | `{ ["YYYY-MM-DD"] = 名稱 }` | 非 table 回空表 |
| `M.years_needed(now)` | `now` | `{2026}`；12 月 `{2026, 2027}` | — |

## 資料契約

**來源 JSON**（每天一筆）：

```json
{ "date": "20261225", "week": "五", "isHoliday": true, "description": "行憲紀念日" }
```

`date` 也接受 `"2026-12-25"`。

**格子**：

```lua
{ day = 19|nil, date = "2026-12-19"|nil, kind = "weekend"|"national"|"leave"|"workday"|nil,
  today = bool, makeup = bool, name = 字串|nil, leave = 字串|nil }
```

**leaves**（選用）：

```lua
{ ["2026-12-24"] = "特休" }
-- 或
{ { date = "20261224", label = "特休" } }
```

## 行為規格

| ID | 行為 |
|---|---|
| CAL-B01 | `parse_tw` 每天存一筆（上班日也存，用來判斷補班）；`name` 只在 description 非空時存在；格式錯的項目略過。 |
| CAL-B02 | `month_grid` 固定 6 列 × 7 欄、週日起算；沒有日期的格子 `day=nil`；需要 6 列的月份（例如 2026-08）也放得下。 |
| CAL-B03 | 分類：<br>· 國定＝isHoliday 且非週末，或週末但有名稱（2/28 週六、10/25 週日、小年夜）。<br>· 週末放假＝週末且 isHoliday。<br>· 補班＝週末且 isHoliday=false，記為 `kind="workday", makeup=true`。<br>· 其餘為上班日。 |
| CAL-B04 | 個人休假只會把上班日（含補班日）改成 `kind="leave"`；落在週末或國定假日時不改變 kind。 |
| CAL-B05 | `today` 標記今天，接受 tm table、epoch、日期字串；`nil` 時沒有今天；跨年時 1/1 正確標記。 |
| CAL-B06 | 該年沒有假日資料時只依星期分類（例如 2027-01-01 週五會顯示為上班日，直到資料下載）。 |
| CAL-B07 | `years_needed`：平常是今年；12 月是今年與明年（提早準備跨年後的資料）。 |
| CAL-B08 | `merge` 合併多年資料，`has_year` 判斷某年是否有資料。 |
| CAL-B09 | `norm_leaves` 接受「日期 → 名稱」對照表或 `{date, label}` 陣列兩種寫法，日期可寫 `YYYYMMDD` 或 `YYYY-MM-DD`；沒有名稱時用「休假」；格式錯的略過。 |

## 錯誤與失敗行為

- 假日 JSON 格式錯：`parse_tw` 回空表與錯誤字串；fetcher 只在陣列非空時才存。
- 下一年資料尚未公布（404）：該年只依星期分類（CAL-B06），下次抓取再試。

## 待釐清

- 個人休假（`leaves`）目前沒有資料來源，介面保留給需要標示休假的畫面使用。

## 實作設計

- 實作位置：[kindle/dashboard.koplugin/dashboard/calendar.lua](../../kindle/dashboard.koplugin/dashboard/calendar.lua)
- 執行環境：純 Lua；星期與天數用 util 的日序運算，不依賴 `os.time`。
- 測試接點：`today` 注入；`spec/fixtures/tw-calendar-2026.json` 為公開的 2026 年辦公日曆（structure.md 允許的例外）。
