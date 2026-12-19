# 行事曆 ics 解析範例

以下 ics 全部自編，寫法模仿 Outlook／Exchange 匯出（Windows 時區名、CRLF、75 bytes 折行）。為了好讀省略 `BEGIN:VCALENDAR`、`DTSTAMP` 等與結果無關的行。展開結果以 `日期 開始–結束` 或 `日期 全天` 表示，`×` 表示 `cancelled=true`。

## 範例 1：每週例會，含例外與覆寫

```
BEGIN:VEVENT
UID:weekly-demo
SUMMARY:部門週會
DTSTART;TZID=Taipei Standard Time:20261207T100000
DTEND;TZID=Taipei Standard Time:20261207T110000
RRULE:FREQ=WEEKLY;BYDAY=MO;COUNT=6
EXDATE;TZID=Taipei Standard Time:20261228T100000
END:VEVENT
BEGIN:VEVENT
UID:weekly-demo
RECURRENCE-ID;TZID=Taipei Standard Time:20261214T100000
SUMMARY:部門週會（改到下午）
DTSTART;TZID=Taipei Standard Time:20261214T150000
DTEND;TZID=Taipei Standard Time:20261214T160000
END:VEVENT
BEGIN:VEVENT
UID:weekly-demo
RECURRENCE-ID:20261221T020000Z
SUMMARY:部門週會
STATUS:CANCELLED
DTSTART;TZID=Taipei Standard Time:20261221T100000
DTEND;TZID=Taipei Standard Time:20261221T110000
END:VEVENT
```

`ics.expand(events, "2026-12-01", "2027-01-31")`：

| 日期 | 時間 | 標題 | 說明 |
|---|---|---|---|
| 2026-12-07 | 10:00–11:00 | 部門週會 | 第 1 次 |
| 2026-12-14 | 15:00–16:00 | 部門週會（改到下午） | 覆寫（ICS-B17） |
| 2026-12-21 | 10:00–11:00 × | 部門週會 | 被取消的覆寫；RECURRENCE-ID 用 UTC 寫也對得上 |
| 2027-01-04 | 10:00–11:00 | 部門週會 | 第 5 次 |
| 2027-01-11 | 10:00–11:00 | 部門週會 | 第 6 次（COUNT 用完） |

12/28 被 EXDATE 排除，但仍算進 COUNT=6（ICS-B13），所以最後一次是 1/11 而不是 1/18。`ics.day(inst, "2026-12-21")` 為空（ICS-B19）。

## 範例 2：跨日與全天

```
BEGIN:VEVENT
UID:night-demo
SUMMARY:夜間系統上版
DTSTART;TZID=Taipei Standard Time:20261221T230000
DTEND;TZID=Taipei Standard Time:20261222T010000
END:VEVENT
BEGIN:VEVENT
UID:holiday-demo
SUMMARY:跨年連假
DTSTART;VALUE=DATE:20261231
DTEND;VALUE=DATE:20270104
END:VEVENT
```

| 日期 | 結果 |
|---|---|
| 2026-12-21 | 夜間系統上版 23:00–24:00 |
| 2026-12-22 | 夜間系統上版 全天 |
| 2026-12-31、2027-01-01、01-02、01-03 | 跨年連假 全天（DTEND 1/4 不含） |

`agenda.span` 把 12/21 這筆視為 23:00 到當天 24:00，所以 12/21 23:59 時它仍在進行中。

## 範例 3：時區寫法

| DTSTART 寫法 | 台北時間 |
|---|---|
| `DTSTART;TZID=Taipei Standard Time:20261221T090000` | 12/21 09:00 |
| `DTSTART;TZID="Taipei Standard Time":20261221T090000` | 12/21 09:00 |
| `DTSTART;TZID=Asia/Taipei:20261221T090000` | 12/21 09:00 |
| `DTSTART:20261221T090000`（floating） | 12/21 09:00 |
| `DTSTART:20261221T010000Z` | 12/21 09:00 |
| `DTSTART;TZID=UTC:20261221T010000` | 12/21 09:00 |
| `DTSTART:20261221T170000Z` | 12/22 01:00 |
| `DTSTART;TZID=Tokyo Standard Time:20261221T090000` | 12/21 09:00，並記警告 `ics: unknown TZID 'Tokyo Standard Time' treated as UTC+8` |

## 範例 4：取消的寫法

以下三筆都會得到 `cancelled=true`，`ics.day` 與 `agenda.for_date` 都會略過：

```
SUMMARY:已取消: 專案午餐會
SUMMARY:Canceled: Vendor sync
STATUS:CANCELLED
```

## 範例 5：每月第 N 個

| RRULE | 2027 年 1–3 月的結果 |
|---|---|
| `FREQ=MONTHLY;BYDAY=1MO` | 1/4、2/1、3/1 |
| `FREQ=MONTHLY;BYDAY=-1FR` | 1/29、2/26、3/26 |
| `FREQ=MONTHLY;BYDAY=MO,TU,WE,TH,FR;BYSETPOS=-1` | 1/29、2/26、3/31（每月最後一個工作日） |
| `FREQ=MONTHLY;BYMONTHDAY=31` | 1/31、3/31（2 月沒有 31 號，直接跳過） |

DTSTART（台北 09:00）依序為 2026-12-07、2026-12-25、2026-12-31、2026-12-31，都符合規則，沒有 COUNT／UNTIL；展開範圍 `2027-01-01`～`2027-03-31`。
