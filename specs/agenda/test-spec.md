# 行程實例測試規格

## 驗收原則

- 全部案例在本機 luajit 通過，不連網，資料一律自編。

## 測試範圍

- 涵蓋：Google events.list 正規化（時區、全天、跨日、跨年、取消、去重、日期範圍、壞資料）。
- 不涵蓋：
  - ics 的展開（[ics test-spec](../ics/test-spec.md)）。
  - 畫面上的排序與狀態文字。
  - 實際 Google API 回應，改由實機驗證（AGD-M01）。

## 案例

| ID | 標題 | 行為 | Given | When | Then |
|---|---|---|---|---|---|
| AGD-T01 | 正規化綜合 | AGD-B04、AGD-B05、AGD-B07 | 有時間、全天、取消、UTC、重複 iCalUID | `normalize` | 台北時間、去重、取消標記、calendar |
| AGD-T02 | -05:00 | AGD-B04 | 12/19 20:00-05:00 | `normalize` | 12/20 09:00 |
| AGD-T03 | 跨日有時間 | AGD-B06 | 12/24 15:00–12/26 10:00；12/20 23:00–12/21 00:00 | `normalize` | 12/24 15:00–24:00、12/25 與 12/26 全天；午夜結束的 12/21 沒有 |
| AGD-T04 | 全天跨年 | AGD-B05 | 12/31–1/3（不含） | `normalize` | 12/31、1/1、1/2 三筆；1/3 沒有 |
| AGD-T05 | 範圍 | AGD-B07 | 同一批事件 | `normalize(API, "2026-12-25", "2026-12-31")` | 3 筆，日期都在 12/25～12/31（含 12/31） |
| AGD-T06 | 取消標記 | AGD-B07 | 含 `status="cancelled"` 的事件 | `normalize` | 至少一筆 `cancelled=true`（沒有被刪掉） |
| AGD-T07 | 壞資料 | AGD-B08 | nil、數字、空表、缺 start、壞日期 | `normalize` | 不 throw、回空陣列 |

`for_date`（AGD-B01）、`span`（AGD-B02）、`hm_to_min`／`min_to_hm`（AGD-B03）目前沒有公開版的單元測試：**未測試**。

## 測試實作

| 案例 | 測試 |
|---|---|
| AGD-T01 | `spec/agenda_spec.lua` › `describe agenda.normalize（Google Calendar events.list）` › `it 有時間、全天、取消、UTC 轉台北、同一場會議去重` |
| AGD-T02 | `spec/agenda_spec.lua` › `describe agenda.normalize（Google Calendar events.list）` › `it -05:00 換到台北隔天 09:00` |
| AGD-T03 | `spec/agenda_spec.lua` › `describe agenda.normalize（Google Calendar events.list）` › `it 跨日有時間：第一天到 24:00、之後全天；午夜結束不多一天` |
| AGD-T04 | `spec/agenda_spec.lua` › `describe agenda.normalize（Google Calendar events.list）` › `it 全天跨年（end.date 不含）` |
| AGD-T05 | `spec/agenda_spec.lua` › `describe agenda.normalize（Google Calendar events.list）` › `it from／to 範圍` |
| AGD-T06 | `spec/agenda_spec.lua` › `describe agenda.normalize（Google Calendar events.list）` › `it 取消的事件標成 cancelled` |
| AGD-T07 | `spec/agenda_spec.lua` › `describe agenda.normalize（Google Calendar events.list）` › `it 壞資料不當掉` |

執行：`cd kindle/dashboard.koplugin && luajit spec/run.lua agenda_spec`

## 實機驗證

| ID | 步驟 | 預期 |
|---|---|---|
| AGD-M01 | 在 Google 日曆建立自編測試事件（全天、跨日、另一個時區），部署後觸發更新，在範例畫面看今天的行程 | 時間換成台北時間；全天與跨日事件在正確的日期出現；取消的事件不出現。狀態：未執行 |
