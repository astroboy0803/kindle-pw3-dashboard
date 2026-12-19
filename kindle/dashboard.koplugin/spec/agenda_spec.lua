-- agenda.lua 測試。資料全部是自己編的假行程，不含任何真實行程。
local S = require("spec.framework")
local H = require("spec.helpers")
local util = require("dashboard/util")
local agenda = require("dashboard/agenda")
local describe, it, eq, truthy, falsy = S.describe, S.it, S.eq, S.truthy, S.falsy

-- 自編假資料，轉成 ics.expand 的實例格式
local function inst(date, list)
    local out = {}
    for _, e in ipairs(list) do
        out[#out + 1] = { date = date, all_day = e[1] == "全天", start = e[1] ~= "全天" and e[1] or nil,
                          finish = e[2], title = e[3] }
    end
    return out
end
local function concat(...)
    local out = {}
    for _, l in ipairs({ ... }) do for _, x in ipairs(l) do out[#out + 1] = x end end
    return out
end

local MINE = concat(
    inst("2026-12-19", { { "全天", nil, "特休" }, { "14:00", "15:00", "牙醫回診" }, { "19:00", "20:30", "家庭聚餐" } }),
    inst("2026-12-24", { { "全天", nil, "特休" }, { "18:30", "21:00", "平安夜交換禮物聚餐" } }),
    inst("2026-12-25", { { "全天", nil, "行憲紀念日" }, { "14:00", "16:30", "咖啡廳閱讀與整理筆記" } }),
    inst("2026-12-28", { { "全天", nil, "特休" } }))
local WORK = concat(
    inst("2026-12-19", { { "10:00", "11:00", "週會" }, { "15:30", "16:30", "客戶簡報" } }),
    inst("2026-12-21", { { "10:00", "11:00", "週會" }, { "15:30", "16:30", "客戶簡報" } }),
    inst("2026-12-23", { { "14:00", "15:30", "部門專案進度對齊" } }))

-- worst：長標題，順序故意打亂
local WORST_MINE = inst("2026-12-31", {
    { "全天", nil, "年度特休與家庭整理日" },
    { "23:30", "00:00", "第四季跨部門專案進度檢討與明年度預算規劃會議" },
    { "10:30", "11:30", "牙醫年度洗牙與追蹤回診" },
    { "13:30", "14:30", "辦理證件更新與郵局領件" },
    { "15:00", "16:00", "領取年末團購禮盒與包裹" },
    { "16:30", "17:30", "採買跨年火鍋食材與飲料" },
    { "18:30", "20:30", "跨年晚餐聚會（信義區餐廳已訂位）" },
    { "21:00", "22:00", "整理明年度家庭行程與連假規劃" },
    { "22:30", "23:20", "台北 101 跨年煙火暖身直播" },
})
local WORST_WORK = inst("2026-12-31", {
    { "23:30", "00:00", "ABC 專案第四季成果檢討與跨部門年度預算對齊會議" },
    { "10:00", "11:00", "週會" },
    { "11:30", "12:30", "會員系統改版需求規格審查會議" },
    { "14:00", "15:00", "雲端架構效能壓測結果與異常追蹤檢討" },
    { "15:30", "16:30", "客戶簡報" },
    { "17:00", "18:00", "跨年度上版排程與值班人員交接確認" },
})

local function labels(v)
    local out = {}
    for _, r in ipairs(v.rows) do out[#out + 1] = r.time_label .. " " .. r.title end
    return out
end
local function at(hh, mm) return H.tm(2026, 12, 19, hh, mm) end

describe("agenda.normalize（Google Calendar events.list）", function()
    -- 自己編的 events.list 項目（欄位名稱同 Google API）
    local API = {
        { id = "e1", iCalUID = "u1@x", status = "confirmed", summary = "牙醫回診",
          start = { dateTime = "2026-12-19T14:00:00+08:00" }, ["end"] = { dateTime = "2026-12-19T15:00:00+08:00" }, _calendar = "家庭" },
        { id = "e2", status = "confirmed", summary = "特休",
          start = { date = "2026-12-19" }, ["end"] = { date = "2026-12-20" } },
        { id = "e3", status = "cancelled", summary = "取消的聚餐",
          start = { dateTime = "2026-12-19T19:00:00+08:00" }, ["end"] = { dateTime = "2026-12-19T20:00:00+08:00" } },
        { id = "e4", status = "confirmed", summary = "UTC 表示的會議",
          start = { dateTime = "2026-12-19T01:30:00Z" }, ["end"] = { dateTime = "2026-12-19T02:00:00.000Z" } },
        { id = "e5", status = "confirmed", summary = "跨日露營",
          start = { dateTime = "2026-12-24T15:00:00+08:00" }, ["end"] = { dateTime = "2026-12-26T10:00:00+08:00" } },
        { id = "e6", status = "confirmed", summary = "三天連假",
          start = { date = "2026-12-31" }, ["end"] = { date = "2027-01-03" } },
        { id = "e7", status = "confirmed",
          start = { dateTime = "2026-12-20T23:00:00+08:00" }, ["end"] = { dateTime = "2026-12-21T00:00:00+08:00" } },
        { id = "e8", status = "confirmed", summary = "紐約時間",
          start = { dateTime = "2026-12-19T20:00:00-05:00" }, ["end"] = { dateTime = "2026-12-19T21:00:00-05:00" } },
        { id = "e1-dup", iCalUID = "u1@x", status = "confirmed", summary = "牙醫回診",
          start = { dateTime = "2026-12-19T14:00:00+08:00" }, ["end"] = { dateTime = "2026-12-19T15:00:00+08:00" }, _calendar = "工作" },
    }
    local N = agenda.normalize(API)
    local function on(date)
        local out = {}
        for _, x in ipairs(N) do
            if x.date == date then
                out[#out + 1] = (x.all_day and "全天" or (x.start .. "-" .. x.finish)) .. " " .. x.title .. (x.cancelled and " ×" or "")
            end
        end
        return out
    end
    it("有時間、全天、取消、UTC 轉台北、同一場會議去重", function()
        eq(on("2026-12-19"), { "全天 特休", "09:30-10:00 UTC 表示的會議", "14:00-15:00 牙醫回診", "19:00-20:00 取消的聚餐 ×" })
        eq(N[3].calendar, "家庭")
    end)
    it("-05:00 換到台北隔天 09:00", function()
        eq(on("2026-12-20"), { "09:00-10:00 紐約時間", "23:00-24:00 （無標題）" })
    end)
    it("跨日有時間：第一天到 24:00、之後全天；午夜結束不多一天", function()
        eq(on("2026-12-24"), { "15:00-24:00 跨日露營" })
        eq(on("2026-12-25"), { "全天 跨日露營" })
        eq(on("2026-12-26"), { "全天 跨日露營" })
        eq(on("2026-12-21"), {}, "e7 在 00:00 結束")
    end)
    it("全天跨年（end.date 不含）", function()
        eq(on("2026-12-31"), { "全天 三天連假" })
        eq(on("2027-01-01"), { "全天 三天連假" })
        eq(on("2027-01-02"), { "全天 三天連假" })
        eq(on("2027-01-03"), {})
    end)
    it("from／to 範圍", function()
        local r = agenda.normalize(API, "2026-12-25", "2026-12-31")
        for _, x in ipairs(r) do truthy(x.date >= "2026-12-25" and x.date <= "2026-12-31", x.date) end
        eq(#r, 3)
    end)
    it("取消的事件標成 cancelled", function()
        local n = 0
        for _, x in ipairs(N) do if x.cancelled then n = n + 1 end end
        truthy(n > 0, "有取消的事件")
    end)
    it("壞資料不當掉", function()
        eq(agenda.normalize(nil), {})
        eq(agenda.normalize({ 1, {}, { start = {} }, { start = { dateTime = "bad" } } }), {})
    end)
end)
