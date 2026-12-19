# HTTP 請求 測試規格

## 驗收原則

- 依賴 KOReader 網路堆疊與實際網路，不寫自動化測試；由上層模組的實機驗證涵蓋。

## 測試範圍

- 涵蓋：HTTPS GET（Open-Meteo、jsDelivr、Outlook ics）、POST（token 端點）、PATCH（Tasks）。
- 不涵蓋：代理伺服器、憑證錯誤的細部處理。

## 案例

| ID | 標題 | 行為 | Given | When | Then |
|---|---|---|---|---|---|
| HTTP-T01 | 斷網不當機 | HTTP-B03 | Kindle Wi-Fi 關閉 | 觸發一次更新 | 看板不當機、保留舊資料，`panel_status.json` 記錄錯誤 |

## 測試實作

| 案例 | 測試 |
|---|---|
| HTTP-T01 | 實機驗證 HTTP-M01 |

## 實機驗證

| ID | 步驟 | 預期 |
|---|---|---|
| HTTP-M01 | 關閉 Wi-Fi 後觸發更新 | 不當機；`crash.log` 只有 `dashboard` 的警告，沒有 Lua 錯誤堆疊（2026-12-20 已驗證） |
| HTTP-M02 | 正常網路下整點更新 | 天氣、假日、Google、工作 都更新（見 [hourly-refresh](../workflows/hourly-refresh/test-spec.md)） |
