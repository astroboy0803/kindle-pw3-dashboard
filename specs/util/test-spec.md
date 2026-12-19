# 共用工具測試規格

## 驗收原則

- 全部案例在本機 luajit 通過，不連網、不依賴執行機器的時區。

## 測試範圍

- 涵蓋：數值容錯、日期運算、時間字串、字寬估算。
- 不涵蓋：
  - UTL-B06、UTL-B07（`to_tm`／`to_epoch`）沒有直接測試，只在其他模組的測試中被間接使用；它們依裝置時區換算，本機結果隨 Mac 時區而不同，改由實機確認（UTL-M01）。
  - UTL-B12 以靜態檢查確認（`luajit -bl dashboard/util.lua | grep GSET` 應為空）。

## 案例

| ID | 標題 | 行為 | Given | When | Then |
|---|---|---|---|---|---|
| UTL-T01 | 四捨五入與 null | UTL-B01、UTL-B02 | 20.1、22.5、-2.4、-2.6、nil、JSON null、NaN | `round` | 20、23、-2、-3、nil、nil、nil |
| UTL-T02 | 星期 | UTL-B03 | 2026-12-01、12-19、12-31、2027-01-01、2024-02-29、1970-01-01 | `weekday` | 2、6、4、5、4、4 |
| UTL-T03 | 月份天數與閏年 | UTL-B04 | 2026-12、2026-02、2028-02、2100-02、2000-02 | `days_in_month` | 31、28、29、28、29 |
| UTL-T04 | 加減日 | UTL-B05 | 2026-12-31、2027-01-01、2028-02-28、2026-02-28 | `add_days` ±1 | 2027-01-01、2026-12-31、2028-02-29、2026-03-01 |
| UTL-T05 | 時間字串 | UTL-B08 | 2026-12-19 17:05 | `hour_str`、`today_str` | `2026-12-19T17:00`、`2026-12-19` |
| UTL-T06 | Bold 字寬 | UTL-B10 | 「台北」「3」「☂ 台北」全形空白「6°」與一段 14 字的提醒文字 | `text_width` | 2、0.59、3.23、1、1.0、14.23 |
| UTL-T07 | 簡化計數 | UTL-B11 | 同一段提醒文字、「12/24」 | `spec_count` | 14、2.75 |
| UTL-T08 | 跨日整點 | UTL-B09 | 12/31 22 點 | `hour_str_plus` +3、+0 | `2027-01-01T01:00`、`2026-12-31T22:00` |

## 測試實作

| 案例 | 測試 |
|---|---|
| UTL-T01 | `spec/util_spec.lua` › `describe util` › `it round：四捨五入含負數與 null` |
| UTL-T02 | `spec/util_spec.lua` › `describe util` › `it weekday：已知日期` |
| UTL-T03 | `spec/util_spec.lua` › `describe util` › `it days_in_month 與閏年` |
| UTL-T04 | `spec/util_spec.lua` › `describe util` › `it add_days 跨月跨年` |
| UTL-T05 | `spec/util_spec.lua` › `describe util` › `it hour_str／today_str` |
| UTL-T06 | `spec/util_spec.lua` › `describe util` › `it text_width：依 Noto Sans TC Bold 實測（em）` |
| UTL-T07 | `spec/util_spec.lua` › `describe util` › `it spec_count：全形 1、半形 0.55、半形空白不計` |
| UTL-T08 | `spec/util_spec.lua` › `describe util` › `it hour_str_plus 跨日` |

Black 字寬（UTL-B10 的 `weight="black"`）在公開版沒有測試：**未測試**。拆分前的 UTL-T09 引用的日期標籤寬度測試已隨畫面程式移出公開版。

執行：`cd kindle/dashboard.koplugin && luajit spec/run.lua util`

## 實機驗證

| ID | 步驟 | 預期 |
|---|---|---|
| UTL-M01 | SSH 到 Kindle，執行 `date` 並在 KOReader 內看看板時鐘 | 看板時鐘與台北時間一致（確認 `os.date` 的本地時區是 UTC+8）。狀態：未執行 |
