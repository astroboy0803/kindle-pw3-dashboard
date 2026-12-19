# 共用工具（`dashboard/util.lua`）

## 摘要

純邏輯模組共用的日期運算、數值容錯、時間轉換與中文字寬估算。

## 職責與邊界

- 負責：
  - 與時區無關的公曆日期運算（日序、星期、月份天數、加減日）。
  - 把 JSON null 等非數字值變成 `nil`；四捨五入。
  - 把呼叫端給的 `now`（table 或 epoch 秒）轉成台北本地日期字串。
  - 依外掛字型實測的字寬估算顯示寬度。
- 不負責：
  - 取得「現在」時間（由呼叫端傳入）。
  - 實際繪字與截斷（`ui_draw.lua`）。

## 使用情境

- weather、calendar、agenda、tasks、ics 與各畫面都用它做日期與字串運算。
- 畫面用 `text_width` 判斷字串放不放得下。

## 依賴與前置條件

- 只用 Lua 標準函式庫（`os.date`、`os.time` 只用來做 table 與 epoch 互轉）。
- 執行環境：純 Lua（本機 luajit 可測）。
- **前提**：Kindle 本地時區為台北（UTC+8）。`to_tm`、`to_epoch` 依裝置本地時區換算；若 Kindle 時區是 UTC，所有「今天／幾點」會差 8 小時（見 UTL-M01）。

## 公開介面

| 介面 | 輸入 | 輸出 | 失敗 |
|---|---|---|---|
| `M.num(v)` | 任意值 | 數字（非 NaN）或 `nil` | — |
| `M.round(x)` | 任意值 | 整數或 `nil` | 非數字回 `nil` |
| `M.days_from_civil(y, m, d)` | 公曆年月日 | 日序（1970-01-01 = 0） | — |
| `M.civil_from_days(z)` | 日序 | `y, m, d` | — |
| `M.weekday(y, m, d)` | 公曆年月日 | 0（週日）～6（週六） | — |
| `M.days_in_month(y, m)` | 年、月 | 天數 | — |
| `M.ymd(y, m, d)` | 年月日 | `"2026-12-19"` | — |
| `M.add_days(ymd, n)` | `"YYYY-MM-DD"`、天數 | `"YYYY-MM-DD"` | — |
| `M.to_tm(now)` | tm table 或 epoch 秒 | `os.date("*t")` 格式 table | 其他型別 `error()` |
| `M.to_epoch(now)` | tm table 或 epoch 秒 | epoch 秒 | 其他型別 `error()` |
| `M.today_str(now)` | 同上 | `"2026-12-19"` | 同上 |
| `M.hour_str(now)` | 同上 | `"2026-12-19T17:00"`（整點） | 同上 |
| `M.hour_str_plus(now, n)` | 同上、小時數 | n 小時後的整點字串 | 同上 |
| `M.utf8_chars(s)` | UTF-8 字串 | 字元陣列 | — |
| `M.text_width(s, weight)` | 字串、`nil`／`"bold"`／`"black"` | 寬度（em） | — |
| `M.spec_count(s)` | 字串 | 簡化計數 | — |

## 資料契約

字寬表（em），以外掛字型實測（Pillow `ImageFont.getlength`，2026-12-19）：

| 字元 | Bold（NotoSansTC-Bold） | Black（NotoSansTC-Black） |
|---|---|---|
| 中文、全形標點、☂ ⚠ ↓ · … 及未列出的非 ASCII | 1.0 | 1.0 |
| 數字 | 0.59 | 0.61 |
| 半形空白 | 0.23 | 0.23 |
| `/` | 0.39 | 0.39 |
| `:` | 0.33 | 0.36 |
| `°` | 0.41 | 0.41 |
| `%` `-` `.` `,` `(` `)` | 0.97、0.37、0.33、0.33、0.38、0.38 | 未量，用預設 0.7 |
| `–`（en dash）、`✓` | 0.55、0.73 | 同左 |
| 其他 ASCII | 0.65（保守值） | 0.7（保守值） |

換字型時必須重量。

## 行為規格

| ID | 行為 |
|---|---|
| UTL-B01 | `num` 只接受真正的數字（排除 NaN）。LuaJSON 的 null（function sentinel）、rapidjson 的 null（lightuserdata）、字串、`nil` 都回 `nil`。 |
| UTL-B02 | `round` 四捨五入到整數，.5 往正無限大（22.5→23、-2.5→-2、-2.6→-3）；非數字回 `nil`。 |
| UTL-B03 | `weekday` 以日序計算，與時區無關（2026-12-01 週二、2027-01-01 週五、1970-01-01 週四）。 |
| UTL-B04 | `days_in_month` 依公曆閏年規則（2028-02 有 29 天、2100-02 有 28 天、2000-02 有 29 天）。 |
| UTL-B05 | `add_days` 正確跨月、跨年、跨閏日，可加負數。 |
| UTL-B06 | `to_tm`：table 原樣回傳；epoch 用 `os.date("*t")` 依裝置本地時區換算；其他型別 `error()`。**未測試** |
| UTL-B07 | `to_epoch`：數字原樣回傳；table 用 `os.time(table)` 換算（沒有 hour 時當 12 點），這是換算而不是取得現在時間；其他型別 `error()`。**未測試** |
| UTL-B08 | `today_str`、`hour_str` 產生與 Open-Meteo `timezone=Asia/Taipei` 相同格式的字串。 |
| UTL-B09 | `hour_str_plus` 跨日正確（12/31 22 點 +3 小時 → `2027-01-01T01:00`）。 |
| UTL-B10 | `text_width` 依資料契約的字寬表加總；`weight="black"` 用 Black 字寬。 |
| UTL-B11 | `spec_count` 是早期需求的簡化計數：全形 1、半形 0.55、半形空白不計；畫面可以要求它和 `text_width` 同時符合上限。 |
| UTL-B12 | 模組不 require KOReader，不寫全域變數，不以 `os.time()`（無參數）取得現在時間。**未測試**（靜態檢查：`luajit -bl` 無 GSET） |

## 錯誤與失敗行為

- 日期函式假設輸入合法（例如 `add_days` 收到格式錯的字串會出錯）；呼叫端只傳模組自己產生的字串。
- `to_tm`、`to_epoch` 收到非 table／非數字時 `error()`，屬於程式錯誤，不做容錯。

## 實作設計

- 實作位置：[kindle/dashboard.koplugin/dashboard/util.lua](../../kindle/dashboard.koplugin/dashboard/util.lua)
- 執行環境：純 Lua。
- 日期運算用 Howard Hinnant 的 days_from_civil／civil_from_days 演算法，完全不經過 `os.time`，所以結果與執行機器的時區無關。
- 測試接點：所有函式都公開；`now` 由呼叫端注入。
