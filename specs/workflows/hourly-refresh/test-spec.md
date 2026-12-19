# 每小時與手動背景抓取流程 測試規格

## 驗收原則

- 本流程橫跨 POSIX 子行程（`ffiutil.runInSubProcess`）、裝置網路狀態與外部服務，以 **Kindle 實機驗證** 為主。
- 背景抓取期間 UI 行程不得被網路請求卡住；子行程只寫入 Kindle 本機 `settings/dashboard/` 快取檔，不得彈出阻塞式錯誤對話框。
- 離線、單一來源失敗或逾時後，既有快取資料仍保留，且狀態可正常恢復。
- 檢查快取時只看檔案是否更新、狀態欄位與筆數，不得把快取內容（真實行程、待辦）帶離 Kindle。

## 測試範圍

- 涵蓋：子行程抓取與寫快取、忙碌時重複觸發去重、離線與單一來源失敗降級、逾時恢復。
- 不涵蓋：
  - 觸發時機與畫面上的顯示（由各畫面自行驗證）。
  - 各純邏輯模組的解析與排序細節（由對應模組單元測試驗證，見 `specs/index.md`）。

## 案例

| ID | 標題 | 行為 | Given | When | Then |
|---|---|---|---|---|---|
| WF-FETCH-T01 | 背景抓取並寫快取 | 子行程依序抓天氣、假日、Google、ics | Kindle 連網、已授權 Google、已設定 ics 網址 | 呼叫 `background.run` 執行抓取 | `weather.json`、`holidays.json`、`tasks.json`、`events.json`、`panel_status.json` 更新；`last_success` 與 `ok_at` 推進；`on_done(true)` |
| WF-FETCH-T02 | 忙碌中重複觸發去重 | 防重入 | 背景子行程仍在執行中 | 再次呼叫 `background.run` | 回傳 `false`，不重複 fork；既有子行程完成後正常呼叫 `on_done` |
| WF-FETCH-T03 | 離線保留快取 | 離線降級 | Kindle 關閉 Wi-Fi，已有前次快取 | 觸發抓取 | 不彈出錯誤對話框；既有快取檔不被清空；`last_success` 不推進；`panel_status.json` 記錄 errors 且保留前次 `ok_at` |
| WF-FETCH-T04 | 未授權 Google 時其他來源照常 | 部分來源可用 | 沒有 Google 授權檔，但已設定 ics 網址且連網 | 觸發抓取 | 天氣、假日與 `events.work` 正常更新；`panel_status` 的 google 狀態為 `not_authorized` |
| WF-FETCH-T05 | 逾時終止 | 逾時防護 | 外部回應卡住超過 180 秒 | 等待 | `background.lua` 記錄逾時警告、終止子行程並呼叫 `on_done(false)`；之後可以再次觸發 |

## 測試實作

本流程依賴 KOReader `UIManager`、`ffi/util` 子行程與裝置網路介面，目前沒有自動化整合測試；由下列實機驗證案例驗收，並搭配底層純邏輯模組的本機單元測試（`cd kindle/dashboard.koplugin && luajit spec/run.lua`）。

| 案例 | 測試 |
|---|---|
| WF-FETCH-T01 | 實機驗證 WF-FETCH-M01 |
| WF-FETCH-T02 | 實機驗證 WF-FETCH-M02 |
| WF-FETCH-T03 | 實機驗證 WF-FETCH-M03 |
| WF-FETCH-T04 | 實機驗證 WF-FETCH-M04 |
| WF-FETCH-T05 | 實機驗證 WF-FETCH-M05 |

## 實機驗證

| ID | 步驟 | 預期 |
|---|---|---|
| WF-FETCH-M01 | 1. 連網並完成 Google 授權、設定 ics 網址。<br>2. 在範例畫面點一下觸發抓取，等候完成。<br>3. 用 SSH 查看 `settings/dashboard/` 各快取檔的修改時間與 `panel_status.json` 的 `ok_at`。 | 各快取檔都在剛才更新；`ok_at` 為本次時間；`crash.log` 沒有 `dashboard` 開頭的錯誤。 |
| WF-FETCH-M02 | 1. 觸發抓取。<br>2. 1 秒內再連續觸發 2 次。 | 只有一個子行程；不報錯、不當機，原本那次抓取結束後正常完成。 |
| WF-FETCH-M03 | 1. 關閉 Kindle Wi-Fi（飛航模式）。<br>2. 觸發抓取並等候結束。<br>3. 重新開啟 Wi-Fi 後再觸發一次。 | 1. 離線時不跳出 KOReader 錯誤視窗，既有快取檔沒有被清空，`last_success` 不變。<br>2. 恢復連網後快取與時間正常更新。 |
| WF-FETCH-M04 | 1. 暫時移走 Google 授權檔（備份後再放回），保留 ics 網址。<br>2. 觸發抓取。 | 天氣、假日與 `events.work` 正常更新；`panel_status.json` 顯示 Google 未授權，其他來源不受影響。 |
| WF-FETCH-M05 | 1. 模擬極慢網路或阻斷外部回應，觀察 180 秒。<br>2. 檢查 `crash.log`。 | 180 秒後記錄逾時警告並終止子行程；之後可以再次觸發。 |
