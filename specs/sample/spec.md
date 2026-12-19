# 範例畫面（`sample/app.lua`、`sample/summary.lua`）

## 摘要

沒有自己的畫面（`custom/app.lua`）時使用的純文字範例畫面：一頁顯示時鐘、設定城市的天氣、今天的行程與第一個待辦清單，用來確認每個資料來源都抓得到，也是設計自己畫面的起點。

## 職責與邊界

- 負責：把快取資料整理成文字（`summary`）、畫成一頁、計時刷新、點一下更新、長按離開、不自動休眠。
- 不負責：抓資料（[fetcher](../fetcher/spec.md)、[panel_fetch](../panel_fetch/spec.md)）、選單與開啟（[plugin](../plugin/spec.md)）。

## 依賴與前置條件

- 字型：`tools/deploy.sh` 送到 Kindle 的 Noto Sans TC。
- 資料格式見 [docs/data-examples.md](../../docs/data-examples.md)。

## 公開介面

| 介面 | 說明 |
|---|---|
| `App:new{ on_exit_request }`、`start()`、`stop()` | 與自訂畫面相同的介面；`main.lua` 沒找到 `custom/app.lua` 時載入本畫面 |
| `summary.build(input)` | 快取 → `{ clock, date, weather, events, tasks, tasks_title, footer }` |
| `summary.weather_line(city, parsed, today)`、`event_lines(events, sources, today)`、`task_lines(cache)` | 各區塊的文字 |

## 行為規格

| ID | 行為 |
|---|---|
| SMP-B01 | 天氣每城一行：「城市　描述 溫度　今天 低／高　降雨 %」；沒有資料時「城市　尚未取得天氣」 |
| SMP-B02 | 今天的行程：ics 與 Google 日曆合併，略過取消，全天在前、其餘依開始時間；每行標出來源標題；最多 8 行，超過顯示「…還有 N 筆」；沒有時「今天沒有行程」 |
| SMP-B03 | 待辦：第一個清單，依 Google 的順序、子工作縮排，有到期日時附「（月/日）」；最多 8 行；沒有清單時提示需要 Google 授權 |
| SMP-B04 | 時鐘每分鐘重畫；整點抓資料並全頁刷新；點一下立即在背景抓資料；長按要求離開 |
| SMP-B05 | 開啟期間每分鐘重設休眠計時器，不會自動休眠；電源鍵仍可休眠，喚醒後全頁重畫 |

## 實作設計

- `summary` 是純函式，可在 Mac 測試；畫面與計時以實機驗證。
