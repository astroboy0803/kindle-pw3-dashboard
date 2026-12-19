-- spec/sample_spec.lua — 範例畫面的文字內容（sample/summary.lua）。測試資料自編。
local S = require("spec.framework")
local H = require("spec.helpers")
local describe, it, eq, truthy = S.describe, S.it, S.eq, S.truthy
local summary = require("sample/summary")
local settings = require("dashboard/settings")
local util = require("dashboard/util")

local NOW = util.to_epoch(H.tm(2026, 12, 21, 9, 5))
local SOURCES = settings.sources(nil)

local function wx(temp, code, lo, hi, pop)
    return { temp = temp, code = code, days = { { date = "2026-12-21", lo = lo, hi = hi, pop = pop } }, hourly = {} }
end

describe("sample.summary", function()
    it("時鐘、日期與兩城天氣", function()
        local d = summary.build{ now = NOW, sources = SOURCES,
                                 cities = settings.cities{ { name = "台北", lat = 25.03, lon = 121.56 }, { name = "高雄", lat = 22.63, lon = 120.30 } },
                                 wx = { c1 = wx(16, 63, 13, 17, 80) } }
        eq(d.clock, "09:05")
        eq(d.date, "12月21日 週一")
        eq(d.weather[1], "台北　雨 16°　今天 13°／17°　降雨 80%")
        eq(d.weather[2], "高雄　尚未取得天氣")
        eq(d.footer:sub(1, 12), "尚未更新")
    end)
    it("今天的行程：兩個來源合併，全天在前、依時間排序，略過取消", function()
        local events = {
            work = { { date = "2026-12-21", start = "10:00", finish = "11:00", all_day = false, title = "週會" },
                     { date = "2026-12-22", start = "09:00", finish = "10:00", all_day = false, title = "明天的會" },
                     { date = "2026-12-21", start = "08:00", finish = "09:00", all_day = false, title = "取消", cancelled = true } },
            personal = { { summary = "牙醫", start = { dateTime = "2026-12-21T14:00:00+08:00" }, ["end"] = { dateTime = "2026-12-21T15:00:00+08:00" } },
                         { summary = "冬至", start = { date = "2026-12-21" }, ["end"] = { date = "2026-12-22" } } },
        }
        eq(summary.event_lines(events, SOURCES, "2026-12-21"),
           { "全天　冬至（個人）", "10:00–11:00　週會（工作）", "14:00–15:00　牙醫（個人）" })
        eq(summary.event_lines(nil, SOURCES, "2026-12-21"), { "今天沒有行程" })
    end)
    it("待辦：第一個清單、子工作縮排、到期日", function()
        local cache = { lists = { { id = "L1", title = "工作" } }, items = { L1 = {
            { id = "a", title = "寫週報", position = "001", due = "2026-12-24T00:00:00.000Z" },
            { id = "a1", title = "整理數字", position = "001", parent = "a" },
            { id = "b", title = "買牛奶", position = "002" } } } }
        local rows, title = summary.task_lines(cache)
        eq(title, "工作")
        eq(rows, { { text = "寫週報（12/24）", child = false }, { text = "整理數字", child = true },
                   { text = "買牛奶", child = false } })
        truthy(summary.task_lines(nil)[1].text:find("授權", 1, true))
    end)
end)
