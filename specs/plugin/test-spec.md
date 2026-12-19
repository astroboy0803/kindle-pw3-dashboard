# KOReader 外掛入口 測試規格

## 驗收原則

- 實機驗證。

## 測試範圍

- 涵蓋：PLG-B01–B08。

## 案例

| ID | 標題 | 行為 | Given | When | Then |
|---|---|---|---|---|---|
| PLG-T01 | 開啟與離開 | PLG-B01–B03 | KOReader 直式 | 開啟看板、長按、確定 | 看板橫式顯示；離開後回到原本的直式 |

## 測試實作

| 案例 | 測試 |
|---|---|
| PLG-T01 | 實機驗證 PLG-M01 |

## 實機驗證

| ID | 步驟 | 預期 |
|---|---|---|
| PLG-M01 | 同 PLG-T01 | 同 PLG-T01（2026-12-19 已驗證） |
| PLG-M02 | 勾「畫面轉 180 度」後重新開啟 | 畫面上下顛倒，觸控仍對應正確 |
| PLG-M03 | 勾自動開啟後重啟 KOReader | 直接進入看板 |
| PLG-M04 | 開啟看板後 `lipc-get-prop com.lab126.powerd preventScreenSaver` | 0 |
| PLG-M06 | 打開 KOReader 選單「工具」 | 「看板」是第一項（PLG-B07）（2026-12-20 已驗證） |
| PLG-M07 | Drive「Kindle 書庫」放一本新書，按「看板 → 同步書庫」 | 先提示開始同步；完成後列出新書書名，檔案瀏覽器「Kindle 書庫」出現該書（PLG-B08）（2026-12-20 已驗證） |
| PLG-M08 | 沒有新書時再按一次 | 顯示「書庫已是最新，沒有新書」（2026-12-20 已驗證） |
| PLG-M09 | 關閉 Wi-Fi 後按同步 | KOReader 先詢問或自動開 Wi-Fi；連上後照常同步並顯示結果（2026-12-20 已驗證） |
| PLG-M10 | Wi-Fi 開著但無法上網（例如路由器斷開對外網路）時按同步 | 顯示同步失敗的提示，不當機。狀態：未執行 |
| PLG-M05 | 勾選自動開啟後，在 Kindle 執行 `grep dashboard_autostart /mnt/us/koreader/settings.reader.lua` | 立即找到 `= true`（PLG-B06） |
