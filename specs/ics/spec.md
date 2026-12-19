# 行事曆 ics 解析（`dashboard/ics.lua`）

## 摘要

解析發布的 `.ics` 行事曆（例如 Outlook／Exchange 的「發布行事曆」），把週期事件、例外與覆寫展開成指定日期範圍內的每日行程實例，輸出格式與 [agenda](../agenda/spec.md) 的行程實例相同。

## 職責與邊界

- 負責：
  - iCalendar（RFC 5545）文字的解析：行折疊、跳脫、參數、巢狀元件。
  - 時區換算成台北時間。
  - RRULE、EXDATE、RECURRENCE-ID 的展開。
  - 跨日與全天的拆分、取消標記。
  - 單日篩選。
- 不負責：
  - 下載 ics、判斷 HTTP 回應、快取 `events.json`（[panel_fetch](../panel_fetch/spec.md)）。
  - 行程在畫面上的排序與呈現，由使用這份資料的畫面自行決定。
  - ics 網址的保存：屬機敏資料，只存在 Kindle 的 `koreader/settings/dashboard/`，不得出現在 repo。

## 使用情境

[panel_fetch](../panel_fetch/spec.md) 每小時整點下載 ics 後呼叫（每小時一次已足夠，而且 PW3 每次連網會卡住畫面 1–3 秒）：

```lua
local events = ics.parse(body)
return ics.expand(events, today, util.add_days(today + 31, -1))
```

結果存成 `events.json`。畫面可直接使用整包實例（例如用 `agenda.for_date` 取某一天），不需要先呼叫 `ics.day`。

## 依賴與前置條件

- 外部契約：RFC 5545 iCalendar；實測來源為 Outlook／Exchange 發布的行事曆（見 [dependencies/README.md](../../dependencies/README.md)）。
- 依賴：[util](../util/spec.md)（日序運算）。
- 執行環境：純 Lua；不 require KOReader，不用 `os.time()`／`os.date()`，與執行機器時區無關。
- 範例：[examples.md](examples.md)。

## 公開介面

| 介面 | 輸入 | 輸出 | 失敗 |
|---|---|---|---|
| `M.parse(text)` | ics 全文字串 | `events, warnings` | 非字串回 `nil, "ics: input must be a string"`；壞屬性記警告後略過 |
| `M.expand(events, from_date, to_date)` | parse 的結果；`"YYYY-MM-DD"`（**含頭含尾**） | `instances, warnings` | `events` 非 table 回空陣列 |
| `M.day(instances, date)` | 實例陣列；日期 | 那天未取消的實例，全天在前、再依開始時間 | — |

常數：

| 常數 | 值 | 用途 |
|---|---|---|
| `M.MAX_PERIODS` | 20000 | 單一 RRULE 最多走的週期數，防呆 |
| `M.NO_TITLE` | `"（無標題）"` | 沒有 SUMMARY 時的標題 |

測試用的內部函式：`M._unescape`、`M._stamp`、`M._duration`、`M._split_prop`、`M._parse_rule`、`M._occurrences`。

## 資料契約

**event**（parse 輸出；時間為台北「本地分鐘數」＝日序 × 1440 ＋ 當天分鐘，秒捨去）：

```lua
{ uid, title, start, finish, all_day, rrule, exdates = { 分鐘… }, exdate_days = { [日序]=true },
  recurrence_id, recurrence_date_only, status, cancelled }
```

**instance**（expand 輸出，與 [agenda](../agenda/spec.md#資料契約) 的行程實例相同，只含字串與布林，可直接存成 JSON）：

```lua
{ date = "2026-12-21", start = "23:00"|nil, finish = "24:00"|"10:00"|nil,
  all_day = false, title = "夜間上版", cancelled = false, uid = "night" }
```

**warnings**（字串陣列，同一訊息只記一次）：

```
ics: unknown TZID '<名稱>' treated as UTC+8
ics: bad <屬性> '<值>'
ics: RRULE part <名稱> ignored
ics: unsupported FREQ '<值>', only DTSTART used
```

## 行為規格

| ID | 行為 |
|---|---|
| ICS-B01 | `parse` 輸入不是字串時回 `nil, err`；其他任何內容都不 throw。 |
| ICS-B02 | 行折疊：接受 CRLF 或只有 LF、最後沒有換行；以空白或 Tab 開頭的行接到上一行（去掉該字元）。 |
| ICS-B03 | 文字值的跳脫 `\,` `\;` `\n` `\N` `\\` 一次處理（`\\n` 是反斜線加 n，不是換行）。 |
| ICS-B04 | 參數值可以加雙引號（`TZID="Taipei Standard Time"`）。 |
| ICS-B05 | 只解析 VEVENT。VEVENT 內的巢狀元件（VALARM 等）整段略過，不會覆蓋事件標題；VTIMEZONE 不會變成事件；沒有 DTSTART 的 VEVENT 丟棄。 |
| ICS-B06 | 時區：<br>· `TZID=Taipei Standard Time`、`Asia/Taipei`，以及沒有時區（floating）→ 台北時間。<br>· 結尾 `Z`，或 UTC／GMT 類 TZID（`UTC`、`GMT`、`Etc/UTC`、`Coordinated Universal Time`、`Greenwich Standard Time`）→ UTC 再 +8，可能換到隔天。<br>· 其他 TZID → 當 UTC+8，並記一次警告。 |
| ICS-B07 | 沒有 DTEND 時：有 DURATION 用它，否則有時間的事件 +1 小時、全天事件 +1 天。DTEND 早於 DTSTART 時視為零長度。 |
| ICS-B08 | 取消：`STATUS:CANCELLED`，或標題以 `已取消:`、`已取消：`、`Canceled:`、`Cancelled:` 開頭 → `cancelled=true`。週期主事件取消時，每一次都標取消。 |
| ICS-B09 | `expand` 輸出 `[from_date, to_date]`（含頭含尾）每一天的實例，依日期、全天在前、開始時間、標題排序。 |
| ICS-B10 | 跨日有時間事件：第一天 `start–"24:00"`，之後每天全天；剛好在午夜結束的不多一天（第一天 `finish="24:00"`）。全天事件 DTEND 不含。事件在範圍開始前就開始時，範圍內的那幾天照常輸出。 |
| ICS-B11 | RRULE 支援 `FREQ=DAILY/WEEKLY/MONTHLY/YEARLY`、`INTERVAL`、`BYDAY`（含月內序數 `1MO`、`-1FR`、`-2MO`）、`BYMONTHDAY`（含負數）、`BYMONTH`、`BYSETPOS`（含負數）、`WKST`。每個週期先算候選日（BYMONTHDAY ∩ BYDAY → BYMONTH → BYSETPOS），結果與 RFC 5545 §3.8.5.3 範例一致。 |
| ICS-B12 | 不存在的日期直接跳過、不往前挪（2/29 只在閏年、31 號只在大月）。 |
| ICS-B13 | `COUNT` 從 DTSTART 起算，被 EXDATE 排除的那次也算一次（RFC 5545）。DTSTART 本身不符合規則時不算一次（與 python-dateutil 相同；RFC 未定義，Outlook 匯出的 DTSTART 都符合規則）。 |
| ICS-B14 | `UNTIL` 含當下（UTC 寫法先換成台北時間再比）；只有日期的 UNTIL、或全天事件，含 UNTIL 當天整天。 |
| ICS-B15 | 沒有 COUNT 時直接跳到展開範圍前約 2 個週期再開始走，多年前開始的週會不用從頭算，結果相同；單一規則最多走 `MAX_PERIODS` 個週期。 |
| ICS-B16 | EXDATE：多行、逗號分隔、UTC 與台北寫法都依「該次的實際時間」比對；`VALUE=DATE` 依日期比對。 |
| ICS-B17 | RECURRENCE-ID 覆寫：<br>· 依原本那一次的時間對上主事件的該次（UTC 或台北寫法都可；只有日期的依日期），用覆寫的時間、標題、取消狀態取代。<br>· 覆寫可寫在主事件之前、可改到別天；被取消的覆寫輸出 `cancelled=true`。<br>· 改到範圍外的那次不出現；原本在範圍外、被改進範圍內的會出現；沒對上主事件的覆寫照自己的時間輸出。 |
| ICS-B18 | 不支援的 RRULE 部分（`BYWEEKNO`、`BYYEARDAY`、`BYHOUR` 等，凡不在支援清單內的）記警告後忽略；不支援的 FREQ（如 `HOURLY`）記警告，只輸出 DTSTART 那一次。 |
| ICS-B19 | `day(instances, date)`：只留該日期、去掉 cancelled，全天在前再依開始時間。 |
| ICS-B20 | 實例欄位只有字串與布林；有時間的實例一定有 `start`、`finish`，全天實例沒有 `start`。整包可直接 JSON 存檔，並可直接交給 `agenda.for_date`、`agenda.span`。 |
| ICS-B21 | 效能：約 1 MB、600 筆的類 Outlook 檔，parse 加展開 31 天在 Mac LuaJIT 上 < 2 秒（實測 2026-12-19：解析 6 ms、展開 1 ms；Kindle PW3 預估慢 20–50 倍仍在 0.5 秒內，未實測）。 |
| ICS-B22 | YEARLY 沒有 BYMONTH 時，BYDAY 序數以 DTSTART 那個月計算；不支援「一年中第 N 個週 X」。**未測試** |
| ICS-B23 | `RDATE`、`EXRULE` 屬性不支援，直接略過、不記警告。**未測試** |

## 錯誤與失敗行為

- 壞的 DTSTART／DTEND／RECURRENCE-ID 值記 `ics: bad …` 警告；沒有有效 DTSTART 的事件丟棄。
- `parse` 對 HTML 錯誤頁等非 ics 內容不會失敗，而是回 0 筆事件。判斷下載內容是否為 ics（例如開頭是否為 `BEGIN:VCALENDAR`）屬於 `panel_fetch.lua` 的責任，見待釐清。
- warnings 是第二個回傳值；呼叫端可忽略或寫入 log，不影響實例。

## 待釐清

- **UTC 類 TZID 的處理**：未知的 TZID 一律當台灣時間（+8），但 `TZID=UTC` 照字面 +8 會錯 8 小時，所以 UTC 類的 TZID 改照 UTC 處理。
- **HTML 錯誤頁**：目前 0 筆事件會蓋掉快取，畫面變成「這天沒有行程」。建議 `fetch_work` 先檢查開頭是否為 `BEGIN:VCALENDAR`，屬於 panel_fetch 的變更。
- **舊快取格式**：舊版 `events.json`（ics 重寫前）跨日第一天的 `finish` 可能不是 `"24:00"`，下一次整點抓取後才會更新。
- **真實 ics 的相容性**：真實檔案只在 Kindle 上，屬機敏資料，不得取回 repo 測試。是否有未支援的寫法，只能由實機的 warnings 判斷（ICS-M01）。

## 實作設計

- 實作位置：[kindle/dashboard.koplugin/dashboard/ics.lua](../../kindle/dashboard.koplugin/dashboard/ics.lua)
- 執行環境：純 Lua。
- **展開方式**：依週期（日／週／月／年）走訪，每個週期先產生候選日再篩選。不逐日檢查，所以 COUNT 與 BYSETPOS 的計算位置正確。
- **時間表示**：台北本地分鐘數，與 util 的日序運算共用，不經過 `os.time`。
- **測試接點**：
  - 內部函式以底線名稱公開。
  - `spec/fixtures/sample.ics` 是自編假會議（`UID:until-utc` 的 UNTIL 為 `20270101T020000Z`＝台北 1/1 10:00，用來驗證「UNTIL 含當下」）。
  - `spec/ics_more_spec.lua` 以字串組出各案例的 ics。
