# 書庫同步 測試規格

## 驗收原則

- 純邏輯以 luajit 測試；實際下載由 [plugin](../plugin/test-spec.md) PLG-M07–M10 實機驗證。

## 測試範圍

- 涵蓋：LIB-B01–B06。

## 案例

| ID | 標題 | 行為 | Given | When | Then |
|---|---|---|---|---|---|
| LIB-T01 | 預設設定 | LIB-B01 | 沒有 library.json | 取設定 | 等於預設值 |
| LIB-T02 | 覆寫過濾 | LIB-B01 | 含空字串、未知欄位、非字串 | 取設定 | 只採用非空的已知字串 |
| LIB-T03 | 引號 | LIB-B04 | 含空白與單引號的路徑 | quote | 正確跳脫 |
| LIB-T04 | 指令 | LIB-B02、B04 | 預設設定 | command | 用 copy、背景執行、寫入結束碼 |
| LIB-T05 | 數出新書 | LIB-B05 | 含 new 與 replaced 的紀錄 | parse | 兩個檔名、成功 |
| LIB-T06 | 失敗 | LIB-B05 | 結束碼 1 或沒有 | parse | 失敗 |
| LIB-T07 | 沒有新書 | LIB-B06 | 成功、0 本 | message | 「書庫已是最新，沒有新書」 |
| LIB-T08 | 多本 | LIB-B06 | 7 本 | message | 列前 5 本與總數 |
| LIB-T09 | 失敗訊息 | LIB-B06 | 失敗 | message | 提示 Wi-Fi |

## 測試實作

| 案例 | 測試 |
|---|---|
| LIB-T01 | `spec/library_spec.lua` › `library.config` › `沒有覆寫時用預設路徑` |
| LIB-T02 | `spec/library_spec.lua` › `library.config` › `只採用已知欄位的非空字串` |
| LIB-T03 | `spec/library_spec.lua` › `library.command` › `路徑加單引號，含單引號的路徑也安全` |
| LIB-T04 | `spec/library_spec.lua` › `library.command` › `用 copy（不刪檔）、背景執行並寫入結束碼` |
| LIB-T05 | `spec/library_spec.lua` › `library.parse` › `數出新下載的書並去掉資料夾` |
| LIB-T06 | `spec/library_spec.lua` › `library.parse` › `結束碼非 0 判定失敗` |
| LIB-T07 | `spec/library_spec.lua` › `library.message` › `沒有新書` |
| LIB-T08 | `spec/library_spec.lua` › `library.message` › `列出書名，超過 5 本只列前 5 本` |
| LIB-T09 | `spec/library_spec.lua` › `library.message` › `失敗時提示 Wi-Fi` |
