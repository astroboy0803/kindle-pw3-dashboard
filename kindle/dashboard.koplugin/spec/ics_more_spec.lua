-- ics.lua 補充測試。全部是自己編的假會議；RRULE 部分用 RFC 5545 §3.8.5.3 的公開範例當標準答案。
local S = require("spec.framework")
local H = require("spec.helpers")
local util = require("dashboard/util")
local ics = require("dashboard/ics")
local agenda = require("dashboard/agenda")
local describe, it, eq, truthy, falsy = S.describe, S.it, S.eq, S.truthy, S.falsy

-- 組 ICS：每個事件是一串屬性行；用 CRLF（Outlook 輸出）
local function cal(...)
    local lines = { "BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//fake//test//ZH" }
    for _, ev in ipairs({ ... }) do
        lines[#lines + 1] = "BEGIN:VEVENT"
        for _, l in ipairs(ev) do lines[#lines + 1] = l end
        lines[#lines + 1] = "END:VEVENT"
    end
    lines[#lines + 1] = "END:VCALENDAR"
    return table.concat(lines, "\r\n") .. "\r\n"
end
local TZ = "TZID=Taipei Standard Time"
local function ev(uid, title, start, finish, extra)
    local t = { "UID:" .. uid, "SUMMARY:" .. title, "DTSTART;" .. TZ .. ":" .. start }
    if finish then t[#t + 1] = "DTEND;" .. TZ .. ":" .. finish end
    for _, l in ipairs(extra or {}) do t[#t + 1] = l end
    return t
end
local function run(text, from, to)
    local events, w = ics.parse(text)
    assert(events, w)
    local inst = ics.expand(events, from, to)
    return inst, w
end
local function show(inst, title)
    local out = {}
    for _, x in ipairs(inst) do
        if not title or x.title == title then
            out[#out + 1] = x.date .. (x.all_day and " 全天" or (" " .. x.start .. "-" .. x.finish)) .. (x.cancelled and " ×" or "")
        end
    end
    return out
end
local function dates(inst, title)
    local out = {}
    for _, x in ipairs(inst) do if not title or x.title == title then out[#out + 1] = x.date end end
    return out
end

describe("ics 解析細節", function()
    it("行折疊（空白與 Tab）、CRLF、跳脫字元一次處理", function()
        local text = cal({ "UID:fold", "SUMMARY:很長的會議標題第一段", " 第二段\\, 含逗號", "\t第三段\\;分號\\\\n不是換行\\n換行",
                           "DTSTART;" .. TZ .. ":20261221T093000", "DTEND;" .. TZ .. ":20261221T100000" })
        local e = ics.parse(text)
        eq(e[1].title, "很長的會議標題第一段第二段, 含逗號第三段;分號\\n不是換行\n換行")
    end)
    it("VALARM 裡的 SUMMARY／DESCRIPTION 不會蓋掉事件標題", function()
        local e = ics.parse(cal(ev("alarm", "真正的標題", "20261221T090000", "20261221T100000",
            { "BEGIN:VALARM", "ACTION:DISPLAY", "SUMMARY:提醒", "TRIGGER:-PT15M", "END:VALARM", "LOCATION:三樓" })))
        eq(#e, 1)
        eq(e[1].title, "真正的標題")
    end)
    it("VTIMEZONE 區塊（含 DTSTART）不會變成事件", function()
        local text = "BEGIN:VCALENDAR\r\nBEGIN:VTIMEZONE\r\nTZID:Taipei Standard Time\r\nBEGIN:STANDARD\r\nDTSTART:16010101T000000\r\n"
            .. "TZOFFSETFROM:+0800\r\nTZOFFSETTO:+0800\r\nEND:STANDARD\r\nEND:VTIMEZONE\r\n"
            .. "BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:A\r\nDTSTART;" .. TZ .. ":20261221T090000\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n"
        local e = ics.parse(text)
        eq(#e, 1)
        eq(e[1].uid, "a")
    end)
    it("只有 LF、最後沒有換行也行", function()
        local e = ics.parse("BEGIN:VEVENT\nUID:x\nSUMMARY:X\nDTSTART:20261221T090000\nEND:VEVENT")
        eq(#e, 1)
    end)
    it("非字串 → nil, err", function()
        local e, err = ics.parse(nil)
        eq(e, nil)
        S.matches(err, "string")
    end)
    it("沒有 DTEND：有 DURATION 用它，否則有時間 +1 小時、全天 +1 天", function()
        local inst = run(cal(
            ev("d1", "有DURATION", "20261221T090000", nil, { "DURATION:PT1H30M" }),
            ev("d2", "沒結束", "20261221T140000"),
            { "UID:d3", "SUMMARY:全天沒結束", "DTSTART;VALUE=DATE:20261222" }), "2026-12-21", "2026-12-23")
        eq(show(inst), { "2026-12-21 09:00-10:30", "2026-12-21 14:00-15:00", "2026-12-22 全天" })
    end)
end)

describe("ics 時區（Windows 時區名）", function()
    local text = cal(
        ev("tw", "台北時間", "20261221T090000", "20261221T100000"),
        { "UID:iana", "SUMMARY:IANA 台北", "DTSTART;TZID=Asia/Taipei:20261221T110000", "DTEND;TZID=Asia/Taipei:20261221T113000" },
        { "UID:quoted", "SUMMARY:引號參數", 'DTSTART;TZID="Taipei Standard Time":20261221T120000' },
        { "UID:utcz", "SUMMARY:UTC Z", "DTSTART:20261221T050000Z", "DTEND:20261221T060000Z" },
        { "UID:utcname", "SUMMARY:TZID=UTC", "DTSTART;TZID=UTC:20261221T070000" },
        { "UID:float", "SUMMARY:沒時區", "DTSTART:20261221T160000" },
        { "UID:tokyo", "SUMMARY:東京", "DTSTART;TZID=Tokyo Standard Time:20261221T170000" },
        { "UID:late", "SUMMARY:UTC 跨到隔天", "DTSTART:20261221T170000Z", "DTEND:20261221T180000Z" })
    local inst, w = run(text, "2026-12-21", "2026-12-22")
    it("各種寫法換成台北時間", function()
        eq(show(inst), { "2026-12-21 09:00-10:00", "2026-12-21 11:00-11:30", "2026-12-21 12:00-13:00",
                         "2026-12-21 13:00-14:00", "2026-12-21 15:00-16:00", "2026-12-21 16:00-17:00",
                         "2026-12-21 17:00-18:00", "2026-12-22 01:00-02:00" })
    end)
    it("不認得的 TZID 當 +8 並記警告（只記一次）", function()
        eq(w, { "ics: unknown TZID 'Tokyo Standard Time' treated as UTC+8" })
    end)
end)

describe("ics EXDATE", function()
    it("多行、逗號、UTC 與台北兩種寫法都對得上", function()
        local inst = run(cal(ev("ex", "每日站會", "20261221T093000", "20261221T094500", {
            "RRULE:FREQ=DAILY;COUNT=7",
            "EXDATE;" .. TZ .. ":20261222T093000,20261224T093000",
            "EXDATE:20261223T013000Z",
            "EXDATE;" .. TZ .. ":20261226T093000",
        })), "2026-12-01", "2026-12-31")
        eq(dates(inst), { "2026-12-21", "2026-12-25", "2026-12-27" })
    end)
    it("全天週期事件的 VALUE=DATE EXDATE", function()
        local inst = run(cal({ "UID:wfh", "SUMMARY:在家上班", "DTSTART;VALUE=DATE:20261204", "DTEND;VALUE=DATE:20261205",
                               "RRULE:FREQ=WEEKLY;BYDAY=FR;COUNT=4", "EXDATE;VALUE=DATE:20261218" }), "2026-12-01", "2026-12-31")
        eq(show(inst), { "2026-12-04 全天", "2026-12-11 全天", "2026-12-25 全天" })
    end)
    it("被 EXDATE 的那次仍算進 COUNT（RFC 5545）", function()
        local inst = run(cal(ev("cnt", "三次", "20261221T090000", "20261221T100000",
            { "RRULE:FREQ=DAILY;COUNT=3", "EXDATE;" .. TZ .. ":20261222T090000" })), "2026-12-01", "2026-12-31")
        eq(dates(inst), { "2026-12-21", "2026-12-23" })
    end)
end)

describe("ics RECURRENCE-ID 覆寫", function()
    local master = ev("weekly", "週會", "20261207T100000", "20261207T110000", { "RRULE:FREQ=WEEKLY;BYDAY=MO;COUNT=6" })
    local text = cal(
        -- 覆寫放在主事件前面也要能對上
        { "UID:weekly", "RECURRENCE-ID;" .. TZ .. ":20261214T100000", "SUMMARY:週會（改到下午）",
          "DTSTART;" .. TZ .. ":20261214T150000", "DTEND;" .. TZ .. ":20261214T160000" },
        master,
        { "UID:weekly", "RECURRENCE-ID;" .. TZ .. ":20261221T100000", "SUMMARY:週會",
          "DTSTART;" .. TZ .. ":20261223T100000", "DTEND;" .. TZ .. ":20261223T110000" },
        { "UID:weekly", "RECURRENCE-ID:20261228T020000Z", "SUMMARY:週會", "STATUS:CANCELLED",
          "DTSTART;" .. TZ .. ":20261228T100000", "DTEND;" .. TZ .. ":20261228T110000" },
        { "UID:weekly", "RECURRENCE-ID;" .. TZ .. ":20270111T100000", "SUMMARY:週會（提前到本月）",
          "DTSTART;" .. TZ .. ":20261230T090000", "DTEND;" .. TZ .. ":20261230T100000" })
    local inst = run(text, "2026-12-01", "2026-12-31")
    it("改時間、改標題、改到別天、取消、從範圍外改進來", function()
        eq(show(inst), { "2026-12-07 10:00-11:00", "2026-12-14 15:00-16:00", "2026-12-23 10:00-11:00",
                         "2026-12-28 10:00-11:00 ×", "2026-12-30 09:00-10:00" })
        eq(inst[2].title, "週會（改到下午）")
        eq(inst[5].title, "週會（提前到本月）")
    end)
    it("ics.day 去掉取消的；原本那天（12/21）沒有了", function()
        eq(ics.day(inst, "2026-12-28"), {})
        eq(ics.day(inst, "2026-12-21"), {})
        eq(#ics.day(inst, "2026-12-23"), 1)
    end)
    it("改到範圍外的那次不會出現", function()
        local x = run(cal(ev("m", "例會", "20261221T100000", "20261221T110000", { "RRULE:FREQ=DAILY;COUNT=3" }),
            { "UID:m", "RECURRENCE-ID;" .. TZ .. ":20261222T100000", "SUMMARY:例會",
              "DTSTART;" .. TZ .. ":20270115T100000", "DTEND;" .. TZ .. ":20270115T110000" }), "2026-12-21", "2026-12-31")
        eq(dates(x), { "2026-12-21", "2026-12-23" })
    end)
end)

describe("ics 取消", function()
    it("STATUS:CANCELLED 的週期主事件：每一次都標 cancelled；標題前綴也算", function()
        local inst = run(cal(
            ev("c1", "停辦讀書會", "20261221T190000", "20261221T200000", { "RRULE:FREQ=DAILY;COUNT=2", "STATUS:CANCELLED" }),
            ev("c2", "已取消: 午餐會", "20261221T120000", "20261221T130000"),
            ev("c3", "已取消：全形冒號", "20261221T130000", "20261221T140000"),
            ev("c4", "Cancelled: 英式拼法", "20261221T140000", "20261221T150000"),
            ev("c5", "正常會議", "20261221T150000", "20261221T160000")), "2026-12-21", "2026-12-22")
        local n = 0
        for _, x in ipairs(inst) do if x.cancelled then n = n + 1 end end
        eq(n, 5)
        eq(#ics.day(inst, "2026-12-21"), 1)
        eq(ics.day(inst, "2026-12-21")[1].title, "正常會議")
    end)
end)

describe("ics 跨日與全天", function()
    local inst = run(cal(
        ev("x1", "夜間上版", "20261221T230000", "20261222T010000"),
        ev("x2", "到午夜", "20261221T223000", "20261222T000000"),
        ev("x3", "三天研習", "20261223T090000", "20261225T120000"),
        ev("x4", "24 小時整", "20261226T100000", "20261227T100000"),
        { "UID:a1", "SUMMARY:一天", "DTSTART;VALUE=DATE:20261228", "DTEND;VALUE=DATE:20261229" },
        { "UID:a2", "SUMMARY:跨年連假", "DTSTART;VALUE=DATE:20261231", "DTEND;VALUE=DATE:20270104" }), "2026-12-21", "2027-01-05")
    it("第一天到 24:00，之後全天；剛好午夜結束不多一天", function()
        eq(show(inst, "夜間上版"), { "2026-12-21 23:00-24:00", "2026-12-22 全天" })
        eq(show(inst, "到午夜"), { "2026-12-21 22:30-24:00" })
        eq(show(inst, "三天研習"), { "2026-12-23 09:00-24:00", "2026-12-24 全天", "2026-12-25 全天" })
        eq(show(inst, "24 小時整"), { "2026-12-26 10:00-24:00", "2026-12-27 全天" })
    end)
    it("全天 DTEND 不含；跨年", function()
        eq(show(inst, "一天"), { "2026-12-28 全天" })
        eq(show(inst, "跨年連假"), { "2026-12-31 全天", "2027-01-01 全天", "2027-01-02 全天", "2027-01-03 全天" })
    end)
    it("展開範圍從事件中間開始也會出現", function()
        local x = run(cal(ev("x3", "三天研習", "20261223T090000", "20261225T120000")), "2026-12-24", "2026-12-24")
        eq(show(x), { "2026-12-24 全天" })
    end)
end)

describe("ics RRULE（RFC 5545 範例）", function()
    local function rr(start, rule, from, to, extra)
        local t = { "UID:r", "SUMMARY:R", "DTSTART;" .. TZ .. ":" .. start, "RRULE:" .. rule }
        for _, l in ipairs(extra or {}) do t[#t + 1] = l end
        return dates((run(cal(t), from, to)))
    end
    it("每兩週 TU,SU：WKST=MO 與 WKST=SU 結果不同", function()
        eq(rr("19970805T090000", "FREQ=WEEKLY;INTERVAL=2;COUNT=4;BYDAY=TU,SU;WKST=MO", "1997-08-01", "1997-12-31"),
           { "1997-08-05", "1997-08-10", "1997-08-19", "1997-08-24" })
        eq(rr("19970805T090000", "FREQ=WEEKLY;INTERVAL=2;COUNT=4;BYDAY=TU,SU;WKST=SU", "1997-08-01", "1997-12-31"),
           { "1997-08-05", "1997-08-17", "1997-08-19", "1997-08-31" })
    end)
    it("每兩週 MO,WE,FR 到 UNTIL（UTC）：共 25 次、最後 12/22", function()
        local d = rr("19970901T090000", "FREQ=WEEKLY;INTERVAL=2;UNTIL=19971224T000000Z;WKST=SU;BYDAY=MO,WE,FR",
            "1997-09-01", "1998-01-31")
        eq(#d, 25)
        eq(d[1], "1997-09-01")
        eq(d[4], "1997-09-15")
        eq(d[25], "1997-12-22")
    end)
    it("每月第一個週五 10 次（1FR）", function()
        eq(rr("19970905T090000", "FREQ=MONTHLY;COUNT=10;BYDAY=1FR", "1997-01-01", "1998-12-31"),
           { "1997-09-05", "1997-10-03", "1997-11-07", "1997-12-05", "1998-01-02",
             "1998-02-06", "1998-03-06", "1998-04-03", "1998-05-01", "1998-06-05" })
    end)
    it("每月第一個與最後一個週日（1SU,-1SU）", function()
        eq(rr("19970907T090000", "FREQ=MONTHLY;INTERVAL=2;COUNT=10;BYDAY=1SU,-1SU", "1997-01-01", "1998-12-31"),
           { "1997-09-07", "1997-09-28", "1997-11-02", "1997-11-30", "1998-01-04",
             "1998-01-25", "1998-03-01", "1998-03-29", "1998-05-03", "1998-05-31" })
    end)
    it("每月倒數第二個週一（-2MO）", function()
        eq(rr("19970922T090000", "FREQ=MONTHLY;COUNT=6;BYDAY=-2MO", "1997-01-01", "1998-12-31"),
           { "1997-09-22", "1997-10-20", "1997-11-17", "1997-12-22", "1998-01-19", "1998-02-16" })
    end)
    it("每月倒數第三天（BYMONTHDAY=-3）", function()
        eq(rr("19970928T090000", "FREQ=MONTHLY;BYMONTHDAY=-3", "1997-09-01", "1998-02-28"),
           { "1997-09-28", "1997-10-29", "1997-11-28", "1997-12-29", "1998-01-29", "1998-02-26" })
    end)
    it("每年 6、7 月 10 次（BYMONTH）", function()
        local d = rr("19970610T090000", "FREQ=YEARLY;COUNT=10;BYMONTH=6,7", "1997-01-01", "2003-12-31")
        eq(#d, 10)
        eq(d[2], "1997-07-10")
        eq(d[10], "2001-07-10")
    end)
    it("每個 13 號星期五（DTSTART 不符合規則時不算一次）", function()
        eq(rr("19970902T090000", "FREQ=MONTHLY;BYDAY=FR;BYMONTHDAY=13;COUNT=5", "1997-01-01", "2001-12-31"),
           { "1998-02-13", "1998-03-13", "1998-11-13", "1999-08-13", "2000-10-13" })
    end)
    it("美國大選日：每 4 年 11 月第一個週一之後的週二", function()
        eq(rr("19961105T090000", "FREQ=YEARLY;INTERVAL=4;COUNT=3;BYMONTH=11;BYDAY=TU;BYMONTHDAY=2,3,4,5,6,7,8",
              "1996-01-01", "2005-12-31"), { "1996-11-05", "2000-11-07", "2004-11-02" })
    end)
    it("BYSETPOS：每月第 3 個（二、三、四）", function()
        eq(rr("19970904T090000", "FREQ=MONTHLY;COUNT=3;BYDAY=TU,WE,TH;BYSETPOS=3", "1997-01-01", "1997-12-31"),
           { "1997-09-04", "1997-10-07", "1997-11-06" })
    end)
    it("BYSETPOS=-2：每月倒數第二個工作日", function()
        eq(rr("19970929T090000", "FREQ=MONTHLY;BYDAY=MO,TU,WE,TH,FR;BYSETPOS=-2", "1997-09-01", "1998-03-31"),
           { "1997-09-29", "1997-10-30", "1997-11-27", "1997-12-30", "1998-01-29", "1998-02-26", "1998-03-30" })
    end)
    it("每年 2/29（閏年才有）", function()
        eq(rr("20240229T090000", "FREQ=YEARLY;BYMONTH=2;BYMONTHDAY=29;COUNT=3", "2024-01-01", "2036-12-31"),
           { "2024-02-29", "2028-02-29", "2032-02-29" })
    end)
    it("每月 31 號（小月跳過、不往前挪）", function()
        eq(rr("20260131T090000", "FREQ=MONTHLY;COUNT=4", "2026-01-01", "2026-12-31"),
           { "2026-01-31", "2026-03-31", "2026-05-31", "2026-07-31" })
    end)
    it("UNTIL 比最後一次早一秒就不含（UTC 015959Z = 台北 09:59:59）", function()
        eq(rr("20261230T100000", "FREQ=DAILY;UNTIL=20270101T015959Z", "2026-12-01", "2027-01-31"),
           { "2026-12-30", "2026-12-31" })
    end)
    it("沒有 COUNT 的老週會（2015 起）直接跳到範圍，結果正確", function()
        eq(rr("20150105T093000", "FREQ=WEEKLY;INTERVAL=2;BYDAY=MO", "2026-12-14", "2027-01-17"),
           { "2026-12-21", "2027-01-04" })
        eq(rr("20150130T093000", "FREQ=MONTHLY;BYDAY=-1FR", "2026-12-01", "2027-01-31"), { "2026-12-25", "2027-01-29" })
        eq(rr("20101225T093000", "FREQ=YEARLY", "2026-12-01", "2026-12-31"), { "2026-12-25" })
    end)
    it("不支援的部分記警告、不當掉", function()
        local events = ics.parse(cal({ "UID:u", "SUMMARY:U", "DTSTART:20261221T090000", "RRULE:FREQ=WEEKLY;BYWEEKNO=1;COUNT=2" },
                                     { "UID:h", "SUMMARY:H", "DTSTART:20261221T090000", "RRULE:FREQ=HOURLY;COUNT=3" }))
        local inst, w = ics.expand(events, "2026-12-01", "2026-12-31")
        eq(#inst, 3)
        eq(#w, 2)
    end)
end)

describe("ics 效能（約 1 MB、600 筆，類 Outlook 匯出）", function()
    it("parse＋展開 31 天", function()
        local parts = { "BEGIN:VCALENDAR\r\nVERSION:2.0\r\n" }
        local desc = string.rep("會議說明文字假資料，", 60)
        for i = 1, 600 do
            local day = 1 + i % 28
            local p = {
                "BEGIN:VEVENT",
                "UID:perf-" .. i,
                "SUMMARY:假會議 " .. i,
                string.format("DTSTART;%s:2026%02d%02dT%02d0000", TZ, 1 + i % 12, day, 8 + i % 9),
                string.format("DTEND;%s:2026%02d%02dT%02d3000", TZ, 1 + i % 12, day, 8 + i % 9),
            }
            -- Outlook 每 75 bytes 折一行
            local d = "DESCRIPTION:" .. desc
            local first = true
            while #d > 0 do
                p[#p + 1] = (first and "" or " ") .. d:sub(1, 72)
                d = d:sub(73)
                first = false
            end
            if i % 20 == 0 then p[#p + 1] = "RRULE:FREQ=WEEKLY;BYDAY=MO,WE;WKST=SU" end
            if i % 50 == 0 then p[#p + 1] = "RRULE:FREQ=MONTHLY;BYDAY=-1FR" end
            p[#p + 1] = "BEGIN:VALARM\r\nACTION:DISPLAY\r\nTRIGGER:-PT15M\r\nEND:VALARM"
            p[#p + 1] = "END:VEVENT"
            parts[#parts + 1] = table.concat(p, "\r\n") .. "\r\n"
        end
        parts[#parts + 1] = "END:VCALENDAR\r\n"
        local text = table.concat(parts)
        truthy(#text > 900000, "size " .. #text)
        local t0 = os.clock()
        local events = ics.parse(text)
        local t1 = os.clock()
        local inst = ics.expand(events, "2026-12-19", "2027-01-18")
        local t2 = os.clock()
        eq(#events, 600)
        truthy(#inst > 0)
        _G.__ICS_PERF = string.format("%.0f KB: parse %.0f ms, expand %.0f ms", #text / 1024, (t1 - t0) * 1000, (t2 - t1) * 1000)
        truthy(t2 - t0 < 2, _G.__ICS_PERF)
    end)
end)
