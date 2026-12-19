# 裝置設定（`dashboard/settings.lua`）

## 摘要

讀取只存在 Kindle 上的 `cities.json`（兩個天氣城市）與 `sources.json`（行程的兩個來源與顯示名稱），驗證後補上預設值。

## 職責與邊界

- 負責：兩個設定檔的格式、驗證、預設值、名稱長度限制。
- 不負責：讀檔（[store](../store/spec.md)）、抓天氣（[fetcher](../fetcher/spec.md)）、抓行程（[panel_fetch](../panel_fetch/spec.md)）。

## 依賴與前置條件

- 檔案位置：Kindle 的 `koreader/settings/dashboard/`。`sources.json` 含行事曆網址與日曆名稱，屬機敏資料，不得進 repo。

## 公開介面

| 介面 | 說明 |
|---|---|
| `cities(raw)` | → 兩個 `{ key = "c1"\|"c2", name, pill = "solid"\|"outline", lat, lon }` |
| `sources(raw)` | → `{ ics_url?, ics_title, google_calendars, google_title }` |
| `load_cities()`／`load_sources()` | 讀檔後套用上面兩個函式 |

設定檔範例：

```json
[ { "name": "台北", "lat": 25.0330, "lon": 121.5654 } ]
```

```json
{ "ics_url": "<發布的 .ics 網址>", "ics_title": "工作", "google_calendars": ["<日曆名稱>"], "google_title": "個人" }
```

## 行為規格

| ID | 行為 |
|---|---|
| SET-B01 | 沒有 `cities.json` 時只有台北（台北 101 座標）；`key` 依序為 `c1`、`c2`，`pill`（給畫面的樣式提示）依序為 `solid`、`outline` |
| SET-B02 | 1～2 個城市：全部是有效城市（名稱非空、緯度 −90～90、經度 −180～180 的數字）才採用，否則整組用預設；呼叫端可傳入自己的預設清單（例如固定兩張天氣卡的畫面） |
| SET-B03 | 城市名稱最多 4 個字（讓畫面能用固定寬度的標籤顯示） |
| SET-B04 | 行程來源標題預設「工作」（ics）與「個人」（Google 日曆）；空白標題用預設；最多 8 個字 |
| SET-B05 | `google_calendars` 只留非空字串 |

## 實作設計

- 純函式；在 Mac 以 luajit 測試。實機上改設定檔後需重新開啟看板才會生效。
