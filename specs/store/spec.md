# JSON 快取（`dashboard/store.lua`）

## 摘要

把 table 以 JSON 存到 Kindle 的 `koreader/settings/dashboard/<name>.json`，寫入不怕斷電。

## 職責與邊界

- 負責：建立資料夾、讀檔解析、先寫 `.tmp` 再改名的原子寫入。
- 不負責：決定存什麼（各呼叫端）、權限（Kindle 使用者分割區是 FAT，`chmod` 無效；USB 接電腦時可讀到快取與授權檔，撤銷方式見 [docs/google-auth.md](../../docs/google-auth.md)）。

## 依賴與前置條件

- KOReader `datastorage`、`libs/libkoreader-lfs`、`rapidjson`（退回 `json`）、`dashboard/http.json_decode`。
- 執行環境：只在 Kindle 上。

## 公開介面

| 介面 | 輸出 | 失敗 |
|---|---|---|
| `M.load(name)` | table | 檔案不存在或內容不是 JSON 物件時回傳 `nil` |
| `M.save(name, t)` | `true` | `false, err`（編碼或寫檔失敗） |

## 資料契約

| 檔名 | 寫入者 | 內容 |
|---|---|---|
| `weather.json` | [fetcher](../fetcher/spec.md) | `{ wx = { c1, c2 }, last_success }` |
| `holidays.json` | fetcher | `{ years = { ["2026"] = { ["2026-12-25"] = {...} } } }` |
| `tasks.json`、`events.json`、`panel_status.json` | [panel_fetch](../panel_fetch/spec.md) | 見該規格 |
| `sources.json` | 使用者在 Kindle 上手動建立 | `{ ics_url, ics_title, google_calendars = { 名稱… }, google_title }`（機敏，不得進 repo；見 [settings](../settings/spec.md)） |
| `cities.json` | 使用者在 Kindle 上手動建立（選用） | `[ { name, lat, lon }, { name, lat, lon } ]`（見 [settings](../settings/spec.md)） |

## 行為規格

| ID | 行為 |
|---|---|
| STO-B01 | 第一次使用時自動建立 `settings/dashboard/` |
| STO-B02 | 寫入先寫 `<name>.json.tmp` 再 `os.rename`，斷電時舊檔不會被寫壞 |
| STO-B03 | 讀到損壞或非物件的內容回傳 `nil`，呼叫端視為沒有快取 |

## 實作設計

- 測試接點：無；Mac 測試環境沒有 rapidjson 與 lfs，改由實機驗證。
