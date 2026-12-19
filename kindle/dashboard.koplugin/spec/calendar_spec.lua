local S = require("spec.framework")
local H = require("spec.helpers")
local util = require("dashboard/util")
local calendar = require("dashboard/calendar")
local describe, it, eq, truthy, falsy = S.describe, S.it, S.eq, S.truthy, S.falsy

local H2026 = calendar.parse_tw(H.fixture("tw-calendar-2026.json"))

local function cell(grid, day)
    for r = 1, 6 do
        for c = 1, 7 do
            if grid[r][c].day == day then return grid[r][c], r, c end
        end
    end
end

describe("calendar.parse_tw", function()
    it("實際 2026 年資料 365 天", function()
        local n = 0
        for _ in pairs(H2026) do n = n + 1 end
        eq(n, 365)
        eq(H2026["2026-12-25"], { holiday = true, name = "行憲紀念日" })
        eq(H2026["2026-12-24"], { holiday = false })
        eq(H2026["2026-12-19"], { holiday = true })
    end)
    it("壞資料不當掉", function()
        local t, err = calendar.parse_tw(nil)
        eq(t, {})
        S.matches(err, "not an array")
        eq(calendar.parse_tw({ 1, "x", { date = "bad" }, { date = "20270101", isHoliday = true, description = "開國紀念日" } }),
           { ["2027-01-01"] = { holiday = true, name = "開國紀念日" } })
    end)
    it("也接受 YYYY-MM-DD", function()
        eq(calendar.parse_tw({ { date = "2027-01-01", isHoliday = true, description = "" } }),
           { ["2027-01-01"] = { holiday = true } })
    end)
end)

describe("calendar.month_grid", function()
    local g = calendar.month_grid(2026, 12, H.tm(2026, 12, 19, 10), H2026, { ["2026-12-24"] = "特休" })
    it("6×7，週日起算，12/1 在週二", function()
        eq(#g, 6)
        for r = 1, 6 do eq(#g[r], 7) end
        eq(g[1][1].day, nil)
        eq(g[1][2].day, nil)
        eq(g[1][3].day, 1)
        eq(g[5][5].day, 31)
        eq(g[5][6].day, nil)
        for c = 1, 7 do eq(g[6][c].day, nil) end
    end)
    it("今天", function()
        local c, r, col = cell(g, 19)
        eq({ r, col }, { 3, 7 })
        eq(c.today, true)
        eq(c.kind, "weekend")
        eq(cell(g, 18).today, false)
    end)
    it("國定假日、週末、個人休假、上班日", function()
        eq(cell(g, 25).kind, "national")
        eq(cell(g, 25).name, "行憲紀念日")
        eq(cell(g, 20).kind, "weekend")
        eq(cell(g, 24).kind, "leave")
        eq(cell(g, 24).leave, "特休")
        eq(cell(g, 23).kind, "workday")
        eq(cell(g, 23).makeup, false)
        eq(cell(g, 25).date, "2026-12-25")
    end)
    it("週末但有名稱 → national（2/28 和平紀念日週六、10/25 光復節週日）", function()
        eq(cell(calendar.month_grid(2026, 2, nil, H2026), 28).kind, "national")
        eq(cell(calendar.month_grid(2026, 10, nil, H2026), 25).kind, "national")
        eq(cell(calendar.month_grid(2026, 2, nil, H2026), 15).kind, "national", "小年夜週日")
    end)
    it("補班：週末但 isHoliday=false", function()
        local hol = { ["2027-02-20"] = { holiday = false } } -- 假設的補班週六
        local c = cell(calendar.month_grid(2027, 2, nil, hol), 20)
        eq(c.kind, "workday")
        eq(c.makeup, true)
        local c2 = cell(calendar.month_grid(2027, 2, nil, hol, { ["2027-02-20"] = "特休" }), 20)
        eq(c2.kind, "leave")
        eq(c2.makeup, true)
    end)
    it("週末請假不改變 kind", function()
        eq(cell(calendar.month_grid(2026, 12, nil, H2026, { ["2026-12-19"] = "特休" }), 19).kind, "weekend")
    end)
    it("需要 6 列的月份（2026-08：1 日週六）", function()
        local g8 = calendar.month_grid(2026, 8, nil, H2026)
        eq(g8[1][7].day, 1)
        eq(g8[6][2].day, 31)
    end)
    it("2027 沒有資料 → 只依星期判斷週末", function()
        local g1 = calendar.month_grid(2027, 1, H.tm(2026, 12, 31, 23, 59), H2026)
        eq(g1[1][6].day, 1, "2027-01-01 週五")
        eq(g1[1][6].kind, "workday")
        eq(g1[1][7].kind, "weekend")
        eq(g1[1][6].today, false)
    end)
    it("跨年 today：1/1 是今天", function()
        local g1 = calendar.month_grid(2027, 1, H.tm(2027, 1, 1, 0, 0), H2026)
        eq(g1[1][6].today, true)
    end)
    it("today 可以是字串或 epoch；nil 時沒有今天", function()
        eq(cell(calendar.month_grid(2026, 12, "2026-12-19", H2026), 19).today, true)
        local e = util.to_epoch(H.tm(2026, 12, 19, 12))
        eq(cell(calendar.month_grid(2026, 12, e, H2026), 19).today, true)
        eq(cell(calendar.month_grid(2026, 12, nil, H2026), 19).today, false)
    end)
    it("leaves 的陣列寫法", function()
        local g2 = calendar.month_grid(2026, 12, nil, H2026, { { date = "20261224", label = "特休" } })
        eq(cell(g2, 24).kind, "leave")
    end)
    it("所有 2026 月份：週末 kind 正確、天數正確", function()
        for m = 1, 12 do
            local gm = calendar.month_grid(2026, m, nil, H2026)
            local n = 0
            for r = 1, 6 do
                for c = 1, 7 do
                    local x = gm[r][c]
                    if x.day then
                        n = n + 1
                        if (c == 1 or c == 7) and not x.makeup then
                            truthy(x.kind == "weekend" or x.kind == "national", m .. "/" .. x.day)
                        end
                    end
                end
            end
            eq(n, util.days_in_month(2026, m))
        end
    end)
end)

describe("calendar.years_needed", function()
    it("一般月份", function() eq(calendar.years_needed(H.tm(2026, 6, 1)), { 2026 }) end)
    it("12 月", function() eq(calendar.years_needed(H.tm(2026, 12, 19)), { 2026, 2027 }) end)
    it("1 月", function() eq(calendar.years_needed(H.tm(2027, 1, 1)), { 2027 }) end)
    it("epoch 秒", function()
        eq(calendar.years_needed(util.to_epoch(H.tm(2026, 12, 31, 23, 59))), { 2026, 2027 })
    end)
end)

describe("calendar.merge／has_year", function()
    it("合併兩年", function()
        local y27 = calendar.parse_tw({ { date = "20270101", isHoliday = true, description = "開國紀念日" } })
        local all = calendar.merge(H2026, y27)
        truthy(calendar.has_year(all, 2027))
        truthy(calendar.has_year(all, 2026))
        falsy(calendar.has_year(all, 2028))
        eq(all["2027-01-01"].name, "開國紀念日")
    end)
end)
