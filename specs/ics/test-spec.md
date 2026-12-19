# 行事曆 ics 解析測試規格

## 驗收原則

- 全部案例在本機 luajit 通過，不連網。
- 測試用的 ics 一律自編（`spec/fixtures/sample.ics` 與 `spec/ics_more_spec.lua` 內組出的文字），不得取自真實行事曆。
- RRULE 以 RFC 5545 §3.8.5.3 的官方範例為標準答案。

## 測試範圍

- 涵蓋：
  - 解析：折疊、跳脫、巢狀元件、DURATION。
  - 時區：Windows 時區名、IANA、UTC、floating、未知 TZID。
  - EXDATE、RECURRENCE-ID、取消、跨日與全天。
  - RRULE 各部分、不支援時的警告。
  - 效能。
- 不涵蓋：
  - ICS-B22、ICS-B23 沒有自動測試。
  - ICS-B20（實例欄位只有字串與布林）在公開版沒有自動測試：**未測試**。拆分前另有 4 個「ics 接到畫面」的案例，已隨畫面程式移出公開版；原本的效能案例 ICS-T53 改編為 ICS-T49。
  - 真實 ics 的相容性，改由實機驗證（ICS-M01）。
  - Kindle 上的實際耗時（ICS-M02）。

## 案例

| ID | 標題 | 行為 | Given | When | Then |
|---|---|---|---|---|---|
| ICS-T01 | 折行與跳脫（sample） | ICS-B02、ICS-B03 | sample.ics「折行會議\,假資料」 | 展開 12/19 | 標題含逗號、10:00 開始 |
| ICS-T02 | UTC 換算（sample） | ICS-B06 | sample.ics「UTC截止」 | 展開 12/30 | 10:00 |
| ICS-T03 | COUNT 與 EXDATE（sample） | ICS-B13、ICS-B16 | 每日 COUNT，EXDATE 逗號與重複 | 展開 12/19–23 | 12/19 有、12/20、12/21 沒有 |
| ICS-T04 | BYMONTHDAY=31（sample） | ICS-B12 | 「月底」 | 展開 1–4 月 | 1/31、3/31 有，2/28 沒有 |
| ICS-T05 | 負序數（sample） | ICS-B11 | 「最後週五」`-1FR` | 展開 1–3 月 | 2/27 |
| ICS-T06 | 正序數（sample） | ICS-B11 | 「首個星期一」`1MO` | 展開 1–3 月 | 2/2 |
| ICS-T07 | BYMONTH（sample） | ICS-B11 | 「指定月份」 | 展開 2026–2027 | 3/1 有、2/1 沒有 |
| ICS-T08 | BYSETPOS（sample） | ICS-B11 | 「每月第三個工作日」 | 展開 1–3 月 | 1/5 |
| ICS-T09 | UNTIL 日期與 UTC（sample） | ICS-B14 | 「日期截止」、「UTC截止」（UNTIL＝台北 1/1 10:00） | 展開 12/30–1/3 | 兩者都含 1/1、不含 1/2 |
| ICS-T10 | 覆寫改到別天（sample） | ICS-B17 | 「原會議」12/20 改到 12/21 15:00 | 展開 12/19–23 | 12/20 沒有原會議；12/21「改期會議」15:00 |
| ICS-T11 | 取消的覆寫（sample） | ICS-B17、ICS-B19 | 12/21 的那次被取消 | 展開、`day` | 原會議不在 12/21；`day` 沒有「取消」 |
| ICS-T12 | 跨日（sample） | ICS-B10 | 「跨日」12/19 23:00 起 | 展開 12/19–21 | 第一天 23:00；12/20 全天 |
| ICS-T13 | 全天 DTEND 不含（sample） | ICS-B10 | 「全天;假期」12/31–1/2（不含） | 展開 12/31–1/3 | 12/31、1/1 全天；1/2 沒有 |
| ICS-T14 | 取消前綴（sample） | ICS-B08、ICS-B19 | 「Canceled: 原標題」 | 展開、`day` | cancelled；`day` 不含 |
| ICS-T15 | 折疊與跳脫細節 | ICS-B02、ICS-B03 | 空白與 Tab 續行、`\,` `\;` `\\n` `\n` | `parse` | 「…第二段, 含逗號第三段;分號\n不是換行」＋換行＋「換行」 |
| ICS-T16 | VALARM | ICS-B05 | VALARM 內有 SUMMARY | `parse` | 1 筆、標題不變 |
| ICS-T17 | VTIMEZONE | ICS-B05 | VTIMEZONE 含 DTSTART | `parse` | 只有 1 筆事件 |
| ICS-T18 | 只有 LF | ICS-B02 | LF、最後沒換行 | `parse` | 1 筆 |
| ICS-T19 | 非字串 | ICS-B01 | `nil` | `parse` | `nil` 與含 string 的錯誤 |
| ICS-T20 | 沒有 DTEND | ICS-B07 | DURATION PT1H30M、沒結束、全天沒結束 | 展開 | 09:00–10:30、14:00–15:00、12/22 全天 |
| ICS-T21 | 時區寫法 | ICS-B04、ICS-B06 | Taipei Standard Time、Asia/Taipei、加引號、Z、TZID=UTC、floating、未知 TZID、UTC 17:00 | 展開 12/21–22 | 09、11、12、13、15、16、17 點；最後一筆 12/22 01:00 |
| ICS-T22 | 未知 TZID 警告 | ICS-B06 | 同上 | 看 warnings | 只有一筆「Tokyo Standard Time … UTC+8」 |
| ICS-T23 | EXDATE 寫法 | ICS-B16 | DAILY COUNT=7；EXDATE 多行、逗號、UTC | 展開 12 月 | 12/21、12/25、12/27 |
| ICS-T24 | 全天 EXDATE | ICS-B16 | 每週五在家上班；`EXDATE;VALUE=DATE:20261218` | 展開 12 月 | 12/4、12/11、12/25 |
| ICS-T25 | EXDATE 仍算 COUNT | ICS-B13 | COUNT=3、排除第 2 次 | 展開 | 12/21、12/23 |
| ICS-T26 | 覆寫綜合 | ICS-B17 | 週會 COUNT=6；改時間＋標題、改到別天、取消、從 1/11 提前到 12/30；覆寫寫在主事件前 | 展開 12 月 | 12/7、12/14 15:00、12/23、12/28（取消）、12/30 09:00 |
| ICS-T27 | 覆寫與 day | ICS-B17、ICS-B19 | 同上 | `day` 12/28、12/21、12/23 | 空、空、1 筆 |
| ICS-T28 | 改到範圍外 | ICS-B17 | 12/22 那次改到 1/15 | 展開 12/21–31 | 12/21、12/23 |
| ICS-T29 | 取消 | ICS-B08、ICS-B19 | 取消的週期主事件（2 次）＋三種標題前綴＋正常會議 | 展開、`day` | 5 筆 cancelled；`day` 只剩正常會議 |
| ICS-T30 | 跨日拆分 | ICS-B10 | 23:00→01:00、22:30→00:00、三天研習、24 小時整 | 展開 | 第一天到 24:00、之後全天；到午夜不多一天 |
| ICS-T31 | 全天與跨年 | ICS-B10 | 一天、12/31–1/4（不含） | 展開 | 12/28；12/31–1/3 四天 |
| ICS-T32 | 從事件中間展開 | ICS-B10 | 12/23–25 研習 | 展開 12/24 | 12/24 全天 |
| ICS-T33 | WKST | ICS-B11 | RFC：每兩週 TU,SU COUNT=4 | WKST=MO／SU | 8/5、8/10、8/19、8/24；8/5、8/17、8/19、8/31 |
| ICS-T34 | UNTIL（UTC）25 次 | ICS-B11、ICS-B14 | RFC：每兩週 MO,WE,FR 到 1997-12-24Z | 展開 | 25 次，最後 12/22 |
| ICS-T35 | 1FR | ICS-B11 | RFC：每月第一個週五 10 次 | 展開 | 1997-09-05 … 1998-06-05 |
| ICS-T36 | 1SU,-1SU | ICS-B11 | RFC：每兩月第一與最後週日 10 次 | 展開 | 1997-09-07 … 1998-05-31 |
| ICS-T37 | -2MO | ICS-B11 | RFC：每月倒數第二個週一 6 次 | 展開 | 1997-09-22 … 1998-02-16 |
| ICS-T38 | BYMONTHDAY=-3 | ICS-B11 | RFC：每月倒數第三天 | 展開 1997-09～1998-02 | 9/28、10/29、11/28、12/29、1/29、2/26 |
| ICS-T39 | BYMONTH | ICS-B11 | RFC：每年 6、7 月 10 次 | 展開 | 10 次，第 2 次 1997-07-10，最後 2001-07-10 |
| ICS-T40 | 13 號星期五 | ICS-B11、ICS-B13 | RFC：DTSTART 1997-09-02（不符規則） | COUNT=5 | 1998-02-13 起 5 次，不含 DTSTART |
| ICS-T41 | 美國大選日 | ICS-B11 | RFC：每 4 年 11 月 TU＋BYMONTHDAY 2–8 | 展開 | 1996-11-05、2000-11-07、2004-11-02 |
| ICS-T42 | BYSETPOS=3 | ICS-B11 | RFC：每月第 3 個（二、三、四） | 展開 | 9/4、10/7、11/6 |
| ICS-T43 | BYSETPOS=-2 | ICS-B11 | RFC：每月倒數第二個工作日 | 展開 1997-09～1998-03 | 9/29 … 3/30 共 7 次 |
| ICS-T44 | 2/29 | ICS-B12 | 每年 2/29 COUNT=3 | 展開 | 2024、2028、2032 |
| ICS-T45 | 31 號 | ICS-B12 | 每月 31 號 COUNT=4 | 展開 | 1/31、3/31、5/31、7/31 |
| ICS-T46 | UNTIL 差一秒 | ICS-B14 | UNTIL=20270101T015959Z（台北 09:59:59），每日 10:00 | 展開 | 12/30、12/31 |
| ICS-T47 | 老週會跳到範圍 | ICS-B15 | 2015 起每兩週、-1FR、2010 起每年 | 展開 2026-12 前後 | 12/21、1/4；12/25、1/29；12/25 |
| ICS-T48 | 不支援的部分 | ICS-B18 | `BYWEEKNO`；`FREQ=HOURLY` | 展開 | 共 3 筆、2 則警告 |
| ICS-T49 | 效能 | ICS-B21 | 約 1 MB、600 筆，長 DESCRIPTION 每 72 bytes 折行、VALARM、週期事件 | parse＋展開 31 天 | 600 筆；< 2 秒 |

## 測試實作

| 案例 | 測試 |
|---|---|
| ICS-T01 | `spec/ics_spec.lua` › `describe ICS parse and expansion` › `it unfolds lines and decodes escaped punctuation` |
| ICS-T02 | `spec/ics_spec.lua` › `describe ICS parse and expansion` › `it converts UTC timestamps to Taipei minutes` |
| ICS-T03 | `spec/ics_spec.lua` › `describe ICS parse and expansion` › `it expands daily COUNT and excludes comma separated and repeated EXDATE` |
| ICS-T04 | `spec/ics_spec.lua` › `describe ICS parse and expansion` › `it handles BYMONTHDAY=31 without drifting` |
| ICS-T05 | `spec/ics_spec.lua` › `describe ICS parse and expansion` › `it supports negative ordinal BYDAY` |
| ICS-T06 | `spec/ics_spec.lua` › `describe ICS parse and expansion` › `it supports positive ordinal BYDAY` |
| ICS-T07 | `spec/ics_spec.lua` › `describe ICS parse and expansion` › `it filters BYMONTH` |
| ICS-T08 | `spec/ics_spec.lua` › `describe ICS parse and expansion` › `it applies BYSETPOS` |
| ICS-T09 | `spec/ics_spec.lua` › `describe ICS parse and expansion` › `it supports date and UTC date-time UNTIL inclusively` |
| ICS-T10 | `spec/ics_spec.lua` › `describe ICS parse and expansion` › `it moves recurrence override to a different day` |
| ICS-T11 | `spec/ics_spec.lua` › `describe ICS parse and expansion` › `it keeps cancelled overrides out of day results` |
| ICS-T12 | `spec/ics_spec.lua` › `describe ICS parse and expansion` › `it splits multiday timed events with later days all-day` |
| ICS-T13 | `spec/ics_spec.lua` › `describe ICS parse and expansion` › `it handles exclusive all-day DTEND` |
| ICS-T14 | `spec/ics_spec.lua` › `describe ICS parse and expansion` › `it marks STATUS and cancelled title events and filters day` |
| ICS-T15 | `spec/ics_more_spec.lua` › `describe ics 解析細節` › `it 行折疊（空白與 Tab）、CRLF、跳脫字元一次處理` |
| ICS-T16 | `spec/ics_more_spec.lua` › `describe ics 解析細節` › `it VALARM 裡的 SUMMARY／DESCRIPTION 不會蓋掉事件標題` |
| ICS-T17 | `spec/ics_more_spec.lua` › `describe ics 解析細節` › `it VTIMEZONE 區塊（含 DTSTART）不會變成事件` |
| ICS-T18 | `spec/ics_more_spec.lua` › `describe ics 解析細節` › `it 只有 LF、最後沒有換行也行` |
| ICS-T19 | `spec/ics_more_spec.lua` › `describe ics 解析細節` › `it 非字串 → nil, err` |
| ICS-T20 | `spec/ics_more_spec.lua` › `describe ics 解析細節` › `it 沒有 DTEND：有 DURATION 用它，否則有時間 +1 小時、全天 +1 天` |
| ICS-T21 | `spec/ics_more_spec.lua` › `describe ics 時區（Windows 時區名）` › `it 各種寫法換成台北時間` |
| ICS-T22 | `spec/ics_more_spec.lua` › `describe ics 時區（Windows 時區名）` › `it 不認得的 TZID 當 +8 並記警告（只記一次）` |
| ICS-T23 | `spec/ics_more_spec.lua` › `describe ics EXDATE` › `it 多行、逗號、UTC 與台北兩種寫法都對得上` |
| ICS-T24 | `spec/ics_more_spec.lua` › `describe ics EXDATE` › `it 全天週期事件的 VALUE=DATE EXDATE` |
| ICS-T25 | `spec/ics_more_spec.lua` › `describe ics EXDATE` › `it 被 EXDATE 的那次仍算進 COUNT（RFC 5545）` |
| ICS-T26 | `spec/ics_more_spec.lua` › `describe ics RECURRENCE-ID 覆寫` › `it 改時間、改標題、改到別天、取消、從範圍外改進來` |
| ICS-T27 | `spec/ics_more_spec.lua` › `describe ics RECURRENCE-ID 覆寫` › `it ics.day 去掉取消的；原本那天（12/21）沒有了` |
| ICS-T28 | `spec/ics_more_spec.lua` › `describe ics RECURRENCE-ID 覆寫` › `it 改到範圍外的那次不會出現` |
| ICS-T29 | `spec/ics_more_spec.lua` › `describe ics 取消` › `it STATUS:CANCELLED 的週期主事件：每一次都標 cancelled；標題前綴也算` |
| ICS-T30 | `spec/ics_more_spec.lua` › `describe ics 跨日與全天` › `it 第一天到 24:00，之後全天；剛好午夜結束不多一天` |
| ICS-T31 | `spec/ics_more_spec.lua` › `describe ics 跨日與全天` › `it 全天 DTEND 不含；跨年` |
| ICS-T32 | `spec/ics_more_spec.lua` › `describe ics 跨日與全天` › `it 展開範圍從事件中間開始也會出現` |
| ICS-T33 | `spec/ics_more_spec.lua` › `describe ics RRULE（RFC 5545 範例）` › `it 每兩週 TU,SU：WKST=MO 與 WKST=SU 結果不同` |
| ICS-T34 | `spec/ics_more_spec.lua` › `describe ics RRULE（RFC 5545 範例）` › `it 每兩週 MO,WE,FR 到 UNTIL（UTC）：共 25 次、最後 12/22` |
| ICS-T35 | `spec/ics_more_spec.lua` › `describe ics RRULE（RFC 5545 範例）` › `it 每月第一個週五 10 次（1FR）` |
| ICS-T36 | `spec/ics_more_spec.lua` › `describe ics RRULE（RFC 5545 範例）` › `it 每月第一個與最後一個週日（1SU,-1SU）` |
| ICS-T37 | `spec/ics_more_spec.lua` › `describe ics RRULE（RFC 5545 範例）` › `it 每月倒數第二個週一（-2MO）` |
| ICS-T38 | `spec/ics_more_spec.lua` › `describe ics RRULE（RFC 5545 範例）` › `it 每月倒數第三天（BYMONTHDAY=-3）` |
| ICS-T39 | `spec/ics_more_spec.lua` › `describe ics RRULE（RFC 5545 範例）` › `it 每年 6、7 月 10 次（BYMONTH）` |
| ICS-T40 | `spec/ics_more_spec.lua` › `describe ics RRULE（RFC 5545 範例）` › `it 每個 13 號星期五（DTSTART 不符合規則時不算一次）` |
| ICS-T41 | `spec/ics_more_spec.lua` › `describe ics RRULE（RFC 5545 範例）` › `it 美國大選日：每 4 年 11 月第一個週一之後的週二` |
| ICS-T42 | `spec/ics_more_spec.lua` › `describe ics RRULE（RFC 5545 範例）` › `it BYSETPOS：每月第 3 個（二、三、四）` |
| ICS-T43 | `spec/ics_more_spec.lua` › `describe ics RRULE（RFC 5545 範例）` › `it BYSETPOS=-2：每月倒數第二個工作日` |
| ICS-T44 | `spec/ics_more_spec.lua` › `describe ics RRULE（RFC 5545 範例）` › `it 每年 2/29（閏年才有）` |
| ICS-T45 | `spec/ics_more_spec.lua` › `describe ics RRULE（RFC 5545 範例）` › `it 每月 31 號（小月跳過、不往前挪）` |
| ICS-T46 | `spec/ics_more_spec.lua` › `describe ics RRULE（RFC 5545 範例）` › `it UNTIL 比最後一次早一秒就不含（UTC 015959Z = 台北 09:59:59）` |
| ICS-T47 | `spec/ics_more_spec.lua` › `describe ics RRULE（RFC 5545 範例）` › `it 沒有 COUNT 的老週會（2015 起）直接跳到範圍，結果正確` |
| ICS-T48 | `spec/ics_more_spec.lua` › `describe ics RRULE（RFC 5545 範例）` › `it 不支援的部分記警告、不當掉` |
| ICS-T49 | `spec/ics_more_spec.lua` › `describe ics 效能（約 1 MB、600 筆，類 Outlook 匯出）` › `it parse＋展開 31 天` |

執行：`cd kindle/dashboard.koplugin && luajit spec/run.lua ics`（同時跑 `ics_spec` 與 `ics_more_spec`）

## 實機驗證

| ID | 步驟 | 預期 |
|---|---|---|
| ICS-M01 | 在 Kindle 上以自己實際使用的 ics 抓取一次，查看 log 中 `ics.parse`／`ics.expand` 的 warnings 數量（不得把 ics 內容或網址帶離 Kindle） | 沒有 `unknown TZID` 或 `RRULE part … ignored`；範例畫面今天的行程與 Outlook 當天行程一致。狀態：未執行 |
| ICS-M02 | 同上，記錄 `fetch_work` 的 parse＋展開耗時 | < 0.5 秒。狀態：未執行 |
