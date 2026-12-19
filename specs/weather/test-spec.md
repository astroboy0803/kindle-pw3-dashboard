# 天氣資料測試規格

## 驗收原則

- 全部案例在本機 luajit 通過，不連網。

## 測試範圍

- 涵蓋：網址、解析與容錯、代碼描述與分類、依日期查詢。
- 不涵蓋：
  - 實際網路請求與快取（fetcher）。
  - 天氣在畫面上的呈現。

## 案例

| ID | 標題 | 行為 | Given | When | Then |
|---|---|---|---|---|---|
| WTH-T01 | 網址參數 | WTH-B01 | 台北座標 | `url` | 含所有參數 |
| WTH-T02 | 網址不含空白 | WTH-B01 | 同上 | `url` | 沒有空白字元 |
| WTH-T03 | 解析回應範例 | WTH-B02 | 自編的 Open-Meteo 回應（`openmeteo-sample.json`） | `parse` | temp=20、code=80、is_day=false、3 天、72 小時、第 1 天 `16/22/100` |
| WTH-T04 | 後續天數與逐時 | WTH-B02 | 同上 | `parse` | 第 2 天 `13/16/100`、第 3 天降雨 9%、第 72 小時為 12/21 23:00 |
| WTH-T05 | 非 table | WTH-B03 | `nil`、字串 | `parse` | `nil` 與含 `not a table` 的錯誤 |
| WTH-T06 | 缺 current | WTH-B03 | 沒有 `current` | `parse` | 錯誤含 `missing current` |
| WTH-T07 | 溫度為 null | WTH-B03 | `temperature_2m = null` | `parse` | 錯誤含 `temperature_2m` |
| WTH-T08 | 缺 daily 欄位 | WTH-B03 | 沒有 `temperature_2m_max` | `parse` | 錯誤含 `daily` |
| WTH-T09 | 缺 hourly | WTH-B03 | 沒有 `hourly` | `parse` | 錯誤含 `hourly` |
| WTH-T10 | 陣列內 null | WTH-B04、WTH-B07 | 第 2 天高溫、第 5 小時降雨機率為 null | `parse`、`find_day(p, "2026-12-20")` | 解析成功、兩個欄位為 nil；`find_day` 取到那一天，`hi` 為 nil |
| WTH-T11 | decode 後的 null | WTH-B03 | JSON 字串含 `weather_code:null` | decode 後 `parse` | 錯誤含 `weather_code` |
| WTH-T12 | 中文描述 | WTH-B05 | 80、95、2、nil | `desc` | 短暫陣雨、雷陣雨、多雲時晴、— |
| WTH-T13 | 天氣分類 | WTH-B06 | 63、81、51、73、95、3、80 | `is_rain`、`is_drizzle`、`is_snow`、`is_storm` | 63 與 81 是雨、51 是毛毛雨、73 是雪、95 是雷雨；3 不是雨、80 不是雷雨 |

`hours_between`（WTH-B08）目前沒有公開版的單元測試：**未測試**。描述長度 ≤ 4 字與 `find_day` 找不到的情況也沒有專門案例。

## 測試實作

| 案例 | 測試 |
|---|---|
| WTH-T01 | `spec/weather_spec.lua` › `describe weather.url` › `it 包含必要欄位` |
| WTH-T02 | `spec/weather_spec.lua` › `describe weather.url` › `it 不含空白` |
| WTH-T03 | `spec/weather_spec.lua` › `describe weather.parse（自編的 Open-Meteo 回應）` › `it 目前天氣、三天預報與 72 小時` |
| WTH-T04 | `spec/weather_spec.lua` › `describe weather.parse（自編的 Open-Meteo 回應）` › `it 第二、三天與逐時降雨` |
| WTH-T05 | `spec/weather_spec.lua` › `describe weather.parse 容錯` › `it 非 table` |
| WTH-T06 | `spec/weather_spec.lua` › `describe weather.parse 容錯` › `it 缺 current` |
| WTH-T07 | `spec/weather_spec.lua` › `describe weather.parse 容錯` › `it current 溫度為 null` |
| WTH-T08 | `spec/weather_spec.lua` › `describe weather.parse 容錯` › `it 缺 daily 欄位` |
| WTH-T09 | `spec/weather_spec.lua` › `describe weather.parse 容錯` › `it 缺 hourly` |
| WTH-T10 | `spec/weather_spec.lua` › `describe weather.parse 容錯` › `it 陣列內的 null 不當掉、變成 nil` |
| WTH-T11 | `spec/weather_spec.lua` › `describe weather.parse 容錯` › `it JSON 字串經過 decode 也能解析（含 null）` |
| WTH-T12 | `spec/weather_spec.lua` › `describe weather.desc 與天氣分類` › `it 天氣代碼的中文描述` |
| WTH-T13 | `spec/weather_spec.lua` › `describe weather.desc 與天氣分類` › `it 雨、雪、雷雨分類` |

執行：`cd kindle/dashboard.koplugin && luajit spec/run.lua weather`

## 實機驗證

| ID | 步驟 | 預期 |
|---|---|---|
| WTH-M01 | 部署後連網，觸發更新或等整點，檢查 Kindle 上的天氣快取 | 每個城市都有 3 天、72 小時的資料，最後成功時間更新。狀態：未執行 |
