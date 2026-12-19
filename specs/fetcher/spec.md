# 天氣與假日抓取（`dashboard/fetcher.lua`）

## 摘要

抓設定城市（1～2 個）的天氣與台灣放假日，成功才覆寫快取；離線時保留舊資料。

## 職責與邊界

- 負責：判斷是否在線、Open-Meteo 天氣、TaiwanCalendar 假日（每年一次，切月時補抓）、合併成畫面讀取的快取格式。
- 不負責：Google 與「工作」（[panel_fetch](../panel_fetch/spec.md)）、解析細節（[weather](../weather/spec.md)、[calendar](../calendar/spec.md)）。

## 依賴與前置條件

- 城市清單由呼叫端傳入（[settings](../settings/spec.md) 的 `cities.json`）。
- `dashboard/http`、`store`、`weather`、`calendar`；KOReader `ui/network/manager`（`NetworkMgr:isOnline()`）。
- 外部服務見 [dependencies/README.md](../../dependencies/README.md)。
- 執行環境：只在 Kindle 上；整點更新時在背景子行程執行，切月補抓假日在 UI 行程執行。

## 公開介面

| 介面 | 輸出 |
|---|---|
| `M.load_cache()` | `{ wx = { c1, c2 }, last_success, holidays = { 合併後的日期表 }, holiday_years = { ["2026"] = true } }` |
| `M.refresh_weather(cities)` | 更新後的天氣快取 |
| `M.ensure_holidays(years)` | 假日快取（只抓還沒有的年份） |
| `M.fetch_year(year)` | 合併後的快取；離線時 `nil` |
| `M.refresh_all(cities, now)` | 合併後的快取 |

## 行為規格

| ID | 行為 |
|---|---|
| FET-B01 | 離線時不連網、不跳出開 Wi-Fi 對話框，直接回傳舊快取 |
| FET-B02 | 每個城市個別解析；任一城市失敗就不更新 `last_success`（畫面可據此判斷資料過期） |
| FET-B03 | 某城市失敗時保留該城市的舊資料 |
| FET-B06 | 天氣快取只保留目前設定的城市；城市改了以後，舊城市的資料在下次抓取時移除 |
| FET-B04 | 假日 JSON 已有的年份不再抓；回傳空或 404（政府尚未公布）時下次再試 |
| FET-B05 | `refresh_all` 依 `calendar.years_needed(now)` 抓需要的年份（12 月會抓下一年） |

## 實作設計

- 天氣與假日網址都是公開網址，使用 `http.get_json`（見 [http](../http/spec.md) HTTP-B05）。
- 測試接點：無；解析邏輯由 weather、calendar 的單元測試涵蓋。
