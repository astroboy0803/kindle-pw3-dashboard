# 月曆格與台灣假日測試規格

## 驗收原則

- 全部案例在本機 luajit 通過，不連網。
- 以公開的 2026 年辦公日曆 JSON 驗證實際月份。

## 測試範圍

- 涵蓋：解析、合併、月曆格位置與分類（含補班、週末有名稱、個人休假、缺年度資料、跨年今天）、需要的年度。
- 不涵蓋：
  - 下載與快取（fetcher）。
  - 月曆的繪製與假日說明文字。

## 案例

| ID | 標題 | 行為 | Given | When | Then |
|---|---|---|---|---|---|
| CAL-T01 | 解析 2026 | CAL-B01 | 2026 年 JSON | `parse_tw` | 365 筆；12/25 有名稱；12/24 `{holiday=false}` |
| CAL-T02 | 壞資料 | CAL-B01 | nil；混有數字、字串、壞日期 | `parse_tw` | `{}` 與錯誤；只留合法項 |
| CAL-T03 | YYYY-MM-DD | CAL-B01 | `date="2027-01-01"`、空描述 | `parse_tw` | `{ holiday=true }`，沒有 name |
| CAL-T04 | 6×7 位置 | CAL-B02 | 2026-12 | `month_grid` | 12/1 在第 1 列第 3 欄；31 日在第 5 列第 5 欄；第 6 列空 |
| CAL-T05 | 今天 | CAL-B05 | today = 12/19 | `month_grid` | 第 3 列第 7 欄 today，kind weekend |
| CAL-T06 | 分類 | CAL-B03、CAL-B04 | 12 月，12/24 特休 | `month_grid` | 25 national、20 weekend、24 leave、23 workday |
| CAL-T07 | 週末有名稱 | CAL-B03 | 2/28、10/25、2/15 | `month_grid` | national |
| CAL-T08 | 補班 | CAL-B03、CAL-B04 | 假設 2027-02-20 週六 isHoliday=false；另加特休 | `month_grid` | workday＋makeup；請假時 leave＋makeup |
| CAL-T09 | 週末請假 | CAL-B04 | 12/19 週六特休 | `month_grid` | 仍是 weekend |
| CAL-T10 | 6 列月份 | CAL-B02 | 2026-08 | `month_grid` | 1 日在第 1 列第 7 欄、31 日在第 6 列第 2 欄 |
| CAL-T11 | 沒有 2027 資料 | CAL-B06 | 只有 2026 資料 | `month_grid(2027, 1)` | 1/1 workday、1/2 weekend |
| CAL-T12 | 跨年今天 | CAL-B05 | today = 2027-01-01 00:00 | `month_grid(2027, 1)` | 1/1 today |
| CAL-T13 | today 格式 | CAL-B05 | 字串、epoch、nil | `month_grid` | 前兩者標今天，nil 不標 |
| CAL-T14 | leaves 陣列寫法 | CAL-B04、CAL-B09 | `{ {date="20261224", label="特休"} }` | `month_grid` | 24 為 leave |
| CAL-T15 | 全年分類與天數 | CAL-B02、CAL-B03 | 2026 年 12 個月 | `month_grid` | 週末欄位非 weekend／national 時必為補班；天數正確 |
| CAL-T16 | 一般月份 | CAL-B07 | 2026-06 | `years_needed` | {2026} |
| CAL-T17 | 12 月 | CAL-B07 | 2026-12 | `years_needed` | {2026, 2027} |
| CAL-T18 | 1 月 | CAL-B07 | 2027-01 | `years_needed` | {2027} |
| CAL-T19 | epoch | CAL-B07 | 12/31 23:59 的 epoch | `years_needed` | {2026, 2027} |
| CAL-T20 | 合併兩年 | CAL-B08 | 2026 年資料＋只有 2027 元旦的資料 | `merge`、`has_year` | 2026、2027 都有，2028 沒有；合併後 2027-01-01 的名稱是「開國紀念日」 |

`norm_leaves` 的對照表寫法與沒有名稱時的「休假」（CAL-B09 其餘部分）沒有直接測試，只經 `month_grid` 間接涵蓋。

## 測試實作

| 案例 | 測試 |
|---|---|
| CAL-T01 | `spec/calendar_spec.lua` › `describe calendar.parse_tw` › `it 實際 2026 年資料 365 天` |
| CAL-T02 | `spec/calendar_spec.lua` › `describe calendar.parse_tw` › `it 壞資料不當掉` |
| CAL-T03 | `spec/calendar_spec.lua` › `describe calendar.parse_tw` › `it 也接受 YYYY-MM-DD` |
| CAL-T04 | `spec/calendar_spec.lua` › `describe calendar.month_grid` › `it 6×7，週日起算，12/1 在週二` |
| CAL-T05 | `spec/calendar_spec.lua` › `describe calendar.month_grid` › `it 今天` |
| CAL-T06 | `spec/calendar_spec.lua` › `describe calendar.month_grid` › `it 國定假日、週末、個人休假、上班日` |
| CAL-T07 | `spec/calendar_spec.lua` › `describe calendar.month_grid` › `it 週末但有名稱 → national（2/28 和平紀念日週六、10/25 光復節週日）` |
| CAL-T08 | `spec/calendar_spec.lua` › `describe calendar.month_grid` › `it 補班：週末但 isHoliday=false` |
| CAL-T09 | `spec/calendar_spec.lua` › `describe calendar.month_grid` › `it 週末請假不改變 kind` |
| CAL-T10 | `spec/calendar_spec.lua` › `describe calendar.month_grid` › `it 需要 6 列的月份（2026-08：1 日週六）` |
| CAL-T11 | `spec/calendar_spec.lua` › `describe calendar.month_grid` › `it 2027 沒有資料 → 只依星期判斷週末` |
| CAL-T12 | `spec/calendar_spec.lua` › `describe calendar.month_grid` › `it 跨年 today：1/1 是今天` |
| CAL-T13 | `spec/calendar_spec.lua` › `describe calendar.month_grid` › `it today 可以是字串或 epoch；nil 時沒有今天` |
| CAL-T14 | `spec/calendar_spec.lua` › `describe calendar.month_grid` › `it leaves 的陣列寫法` |
| CAL-T15 | `spec/calendar_spec.lua` › `describe calendar.month_grid` › `it 所有 2026 月份：週末 kind 正確、天數正確` |
| CAL-T16 | `spec/calendar_spec.lua` › `describe calendar.years_needed` › `it 一般月份` |
| CAL-T17 | `spec/calendar_spec.lua` › `describe calendar.years_needed` › `it 12 月` |
| CAL-T18 | `spec/calendar_spec.lua` › `describe calendar.years_needed` › `it 1 月` |
| CAL-T19 | `spec/calendar_spec.lua` › `describe calendar.years_needed` › `it epoch 秒` |
| CAL-T20 | `spec/calendar_spec.lua` › `describe calendar.merge／has_year` › `it 合併兩年` |

執行：`cd kindle/dashboard.koplugin && luajit spec/run.lua calendar_spec`

## 實機驗證

| ID | 步驟 | 預期 |
|---|---|---|
| CAL-M01 | 部署後連網觸發更新，查看 Kindle 上的假日快取；12 月時再看一次 | 有今年的假日資料；12 月時也有明年的資料（若已公布）。狀態：未執行 |
