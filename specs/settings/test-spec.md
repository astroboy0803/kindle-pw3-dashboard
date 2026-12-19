# 裝置設定 測試規格

## 驗收原則

- 純邏輯以 luajit 測試；設定檔改動後的畫面以實機驗證。

## 測試範圍

- 涵蓋：SET-B01–B05。

## 案例

| ID | 標題 | 行為 | Given | When | Then |
|---|---|---|---|---|---|
| SET-T01 | 預設城市 | SET-B01 | 沒有設定 | `cities` | 只有台北 `c1`、`solid` |
| SET-T02 | 自訂城市 | SET-B02 | 高雄、花蓮 | `cities` | 採用設定 |
| SET-T03 | 無效城市 | SET-B02 | 空清單、三個、空名稱、緯度超範圍、緯度是字串 | `cities` | 整組用預設 |
| SET-T04 | 城市名稱長度 | SET-B03 | 6 字名稱 | `cities` | 截成 4 字 |
| SET-T05 | 預設來源 | SET-B04 | 沒有設定 | `sources` | 「工作」「個人」、沒有網址 |
| SET-T06 | 自訂來源 | SET-B04、B05 | 自訂標題、日曆含空白與非字串 | `sources` | 採用標題，只留有效日曆 |
| SET-T07 | 一個城市 | SET-B02 | 只有高雄 | `cities` | 一個城市，`key` 為 `c1` |
| SET-T08 | 標題長度與空白 | SET-B04 | 9 字標題、空白標題 | `sources` | 截成 8 字；空白用預設 |
| SET-T09 | 呼叫端的預設 | SET-B02 | 傳入兩個城市的預設清單 | `cities(nil, 預設)`、`cities(一個城市, 預設)` | 沒有設定時用傳入的兩個；有效設定時仍用設定 |

## 測試實作

| 案例 | 測試 |
|---|---|
| SET-T01 | `spec/settings_spec.lua` › `settings.cities` › `沒有設定時只有台北（101 座標）` |
| SET-T02 | `spec/settings_spec.lua` › `settings.cities` › `兩個有效城市時採用設定` |
| SET-T03 | `spec/settings_spec.lua` › `settings.cities` › `數量不是 1～2 或有無效欄位時整組用預設` |
| SET-T04 | `spec/settings_spec.lua` › `settings.cities` › `城市名稱最多 4 個字` |
| SET-T05 | `spec/settings_spec.lua` › `settings.sources` › `沒有設定時預設標題「工作」「個人」、沒有 ics 網址` |
| SET-T06 | `spec/settings_spec.lua` › `settings.sources` › `採用自訂標題與日曆，略過空白名稱` |
| SET-T07 | `spec/settings_spec.lua` › `settings.cities` › `一個有效城市時採用設定` |
| SET-T08 | `spec/settings_spec.lua` › `settings.sources` › `標題超過 8 個字時截斷，空白標題用預設` |
| SET-T09 | `spec/settings_spec.lua` › `settings.cities` › `設定無效時改用呼叫端給的預設` |

## 實機驗證

| ID | 步驟 | 預期 |
|---|---|---|
| SET-M01 | 在 Kindle 的 `sources.json` 設定兩個標題後重新開啟看板 | 範例畫面的行程後面標出設定的來源名稱 |
| SET-M02 | 沒有 `cities.json` 時開啟範例畫面 | 天氣只顯示台北，資料正常 |
