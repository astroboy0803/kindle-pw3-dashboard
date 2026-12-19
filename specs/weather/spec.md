# 天氣資料（`dashboard/weather.lua`）

## 摘要

產生 Open-Meteo 查詢網址，把回應解析成可存進快取的結構，並提供天氣代碼的中文描述、天氣分類，以及逐日、逐時查詢。本模組不含任何顯示邏輯。

## 職責與邊界

- 負責：
  - 查詢網址。
  - 解析與容錯（缺欄位、JSON null）。
  - 天氣代碼的中文描述與分類（雨、毛毛雨、雪、雷雨）。
  - 依日期找某一天的預報、取出一段時間的逐時資料。
- 不負責：
  - 網路請求與快取（[fetcher](../fetcher/spec.md)、[http](../http/spec.md)、[store](../store/spec.md)）。
  - 畫面上怎麼呈現天氣（圖示、溫度字串、何時改顯示明天、降溫或帶傘提醒），由使用這份資料的畫面自行決定。

## 使用情境

- [fetcher](../fetcher/spec.md) 每小時整點對每個城市（Kindle 上 `cities.json` 設定，見 [settings](../settings/spec.md)）各呼叫 `M.url` 與 `M.parse`，把解析結果存進快取。每小時抓一次的原因：天氣變化慢，而且 PW3 每次連網會卡住畫面 1–3 秒，更頻繁的更新不划算。
- 畫面讀快取中的解析結果，用 `M.find_day` 取某一天的高低溫與降雨機率，用 `M.hours_between` 取一段時間的逐時預報，用 `M.desc` 與分類函式判斷天氣。

## 依賴與前置條件

- 外部服務：Open-Meteo Forecast API（免金鑰，見 [dependencies/README.md](../../dependencies/README.md)）。
- 依賴：[util](../util/spec.md)。
- 執行環境：純 Lua。
- 前提：回應以 `timezone=Asia/Taipei` 取得，日期與時間都是台北當地時間字串，直接用字串比對。

## 公開介面

| 介面 | 輸入 | 輸出 | 失敗 |
|---|---|---|---|
| `M.url(lat, lon)` | 緯度、經度（數字） | 查詢網址字串 | — |
| `M.parse(json)` | decode 後的回應 table | parsed（見資料契約） | `nil, "weather: response is not a table"` 或 `nil, "weather: missing …"`，不 throw |
| `M.desc(code)` | WMO 天氣代碼 | 中文描述（≤ 4 字） | 未知回 `"—"` |
| `M.is_rain(code)`、`M.is_drizzle(code)`、`M.is_snow(code)`、`M.is_storm(code)` | WMO 天氣代碼（數字） | 布林 | — |
| `M.find_day(parsed, date)` | parsed、`"YYYY-MM-DD"` | 該日的 day 或 `nil` | parsed 為 `nil` 時回 `nil` |
| `M.hours_between(parsed, from, to)` | parsed、`"YYYY-MM-DDTHH:00"` 字串 | `[from, to)` 的逐時資料陣列 | parsed 為 `nil` 時回空陣列 |

## 資料契約

**查詢參數**：

```
current=temperature_2m,weather_code,is_day
hourly=precipitation_probability,weather_code
daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max
timezone=Asia%2FTaipei
forecast_days=3
```

座標固定 4 位小數。

**parsed**（存進快取，可 JSON 序列化）：

```lua
{ temp = 20, code = 80, is_day = false, time = "2026-12-19T18:15",
  days   = { { date = "2026-12-19", hi = 22, lo = 16, pop = 100, code = 80 }, ... },
  hourly = { { time = "2026-12-19T17:00", pop = 100, code = 80 }, ... } }
```

**代碼描述與分類**：

| 代碼 | 描述 | 分類 |
|---|---|---|
| 0、1 | 晴 | — |
| 2 | 多雲時晴 | — |
| 3 | 陰 | — |
| 45、48 | 有霧 | — |
| 51–57 | 毛毛雨 | 雨、毛毛雨 |
| 61、63、65 | 小雨、雨、大雨 | 雨 |
| 66、67 | 凍雨 | 雨 |
| 71–77 | 小雪、雪、大雪 | 雪 |
| 80、81、82 | 短暫陣雨、陣雨、強陣雨 | 雨 |
| 85、86 | 陣雪 | 雪 |
| 95；96、99 | 雷陣雨；雷雨冰雹 | 雷雨 |

## 行為規格

| ID | 行為 |
|---|---|
| WTH-B01 | `url` 包含資料契約的全部參數，不含空白。 |
| WTH-B02 | `parse` 成功時溫度、高低溫、降雨機率四捨五入成整數；`is_day` 轉成布林，缺值當白天。 |
| WTH-B03 | `parse` 遇到下列情況回 `nil, err`，永不 throw：非 table、缺 `current`、`current.temperature_2m` 或 `weather_code` 為 null、缺 daily 任一欄、缺 hourly 任一欄。 |
| WTH-B04 | 陣列中個別的 null 只讓該欄位成為 `nil`，解析仍成功；`find_day` 取到的那一天照常回傳，缺值欄位為 `nil`。 |
| WTH-B05 | `desc` 依代碼對照表，每個描述 ≤ 4 個全形字；未知代碼或 `nil` 回 `"—"`。 |
| WTH-B06 | 分類：`is_rain` 為 51–67、80–82；`is_drizzle` 為 51–57；`is_snow` 為 71–77、85、86；`is_storm` 為 95–99。其他代碼都回 `false`。 |
| WTH-B07 | `find_day` 回傳日期完全相同的那一天；找不到或 parsed 為 `nil` 時回 `nil`。 |
| WTH-B08 | `hours_between` 回傳 `time` 落在 `[from, to)` 的逐時資料（字串比較）；parsed 為 `nil` 時回空陣列。 |

## 錯誤與失敗行為

- `parse` 失敗時呼叫端（fetcher）保留上一份快取，並且不更新最後成功時間，畫面可以據此判斷資料是否過期。

## 待釐清


## 實作設計

- 實作位置：[kindle/dashboard.koplugin/dashboard/weather.lua](../../kindle/dashboard.koplugin/dashboard/weather.lua)
- 執行環境：純 Lua。
- 測試接點：`parse` 吃 decode 後的 table，測試以 `spec/json.lua`（null 解成 sentinel function，模擬 KOReader 的 LuaJSON）或 `spec/helpers.lua` 的 `H.om()` 產生資料。
