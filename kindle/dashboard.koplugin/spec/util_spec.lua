local S = require("spec.framework")
local util = require("dashboard/util")
local describe, it, eq = S.describe, S.it, S.eq

describe("util", function()
    it("round：四捨五入含負數與 null", function()
        eq(util.round(20.1), 20)
        eq(util.round(22.5), 23)
        eq(util.round(-2.4), -2)
        eq(util.round(-2.6), -3)
        eq(util.round(nil), nil)
        eq(util.round(function() end), nil, "JSON null sentinel")
        eq(util.round(0 / 0), nil, "NaN")
    end)

    it("weekday：已知日期", function()
        eq(util.weekday(2026, 12, 1), 2, "2026-12-01 週二")
        eq(util.weekday(2026, 12, 19), 6, "週六")
        eq(util.weekday(2026, 12, 31), 4, "週四")
        eq(util.weekday(2027, 1, 1), 5, "週五")
        eq(util.weekday(2024, 2, 29), 4, "閏日")
        eq(util.weekday(1970, 1, 1), 4)
    end)

    it("days_in_month 與閏年", function()
        eq(util.days_in_month(2026, 12), 31)
        eq(util.days_in_month(2026, 2), 28)
        eq(util.days_in_month(2028, 2), 29)
        eq(util.days_in_month(2100, 2), 28)
        eq(util.days_in_month(2000, 2), 29)
    end)

    it("add_days 跨月跨年", function()
        eq(util.add_days("2026-12-31", 1), "2027-01-01")
        eq(util.add_days("2027-01-01", -1), "2026-12-31")
        eq(util.add_days("2028-02-28", 1), "2028-02-29")
        eq(util.add_days("2026-02-28", 1), "2026-03-01")
    end)

    it("hour_str／today_str", function()
        local t = { year = 2026, month = 12, day = 19, hour = 17, min = 5 }
        eq(util.hour_str(t), "2026-12-19T17:00")
        eq(util.today_str(t), "2026-12-19")
    end)

    it("text_width：依 Noto Sans TC Bold 實測（em）", function()
        local function near(a, b, label) S.truthy(math.abs(a - b) < 1e-9, (label or "") .. " " .. a .. " vs " .. b) end
        near(util.text_width("台北"), 2)
        near(util.text_width("3"), 0.59)
        near(util.text_width("☂ 台北"), 3.23)
        near(util.text_width("　"), 1, "全形空白")
        near(util.text_width("6°"), 1.0)
        -- 長字串：實測 683px / 48 = 14.23 em
        near(util.text_width("☂ 台北高雄今晚有雨　記得帶傘"), 14.23)
    end)

    it("spec_count：全形 1、半形 0.55、半形空白不計", function()
        eq(util.spec_count("☂ 台北高雄今晚有雨　記得帶傘"), 14)
        eq(util.spec_count("12/24"), 0.55 * 5)
    end)

    it("hour_str_plus 跨日", function()
        local t = { year = 2026, month = 12, day = 31, hour = 22 }
        eq(util.hour_str_plus(t, 3), "2027-01-01T01:00")
        eq(util.hour_str_plus(t, 0), "2026-12-31T22:00")
    end)
end)
