-- spec/settings_spec.lua — Kindle 上的 cities.json 與 sources.json：驗證與預設值。
local S = require("spec.framework")
local describe, it, eq, truthy, falsy = S.describe, S.it, S.eq, S.truthy, S.falsy
local settings = require("dashboard/settings")

describe("settings.cities", function()
    it("沒有設定時只有台北（101 座標）", function()
        local c = settings.cities(nil)
        eq(#c, 1)
        eq(c[1], { key = "c1", name = "台北", pill = "solid", lat = 25.0330, lon = 121.5654 })
    end)
    it("一個有效城市時採用設定", function()
        local c = settings.cities{ { name = "高雄", lat = 22.63, lon = 120.30 } }
        eq(#c, 1); eq(c[1].name, "高雄"); eq(c[1].key, "c1")
    end)
    it("兩個有效城市時採用設定", function()
        local c = settings.cities{ { name = "高雄", lat = 22.63, lon = 120.30 }, { name = "花蓮", lat = 23.99, lon = 121.60 } }
        eq(c[1].name, "高雄"); eq(c[1].lat, 22.63); eq(c[2].name, "花蓮"); eq(c[2].lon, 121.60)
        eq(c[2].key, "c2"); eq(c[2].pill, "outline")
    end)
    it("數量不是 1～2 或有無效欄位時整組用預設", function()
        eq(#settings.cities{}, 1)
        local three = { { name = "a", lat = 1, lon = 1 }, { name = "b", lat = 1, lon = 1 }, { name = "c", lat = 1, lon = 1 } }
        eq(settings.cities(three)[1].name, "台北")
        eq(settings.cities{ { name = "高雄", lat = 22.63, lon = 120.30 }, { name = "", lat = 1, lon = 1 } }[1].name, "台北")
        eq(settings.cities{ { name = "高雄", lat = 95, lon = 120.30 }, { name = "花蓮", lat = 23.99, lon = 121.60 } }[1].name, "台北")
        eq(settings.cities{ { name = "高雄", lat = "22", lon = 120.30 }, { name = "花蓮", lat = 23.99, lon = 121.60 } }[1].name, "台北")
    end)
    it("城市名稱最多 4 個字", function()
        local c = settings.cities{ { name = "宜蘭縣礁溪鄉", lat = 24.8, lon = 121.8 }, { name = "花蓮", lat = 23.99, lon = 121.60 } }
        eq(c[1].name, "宜蘭縣礁")
    end)
    it("設定無效時改用呼叫端給的預設", function()
        local mine = { { name = "甲", lat = 1, lon = 2 }, { name = "乙", lat = 3, lon = 4 } }
        local c = settings.cities(nil, mine)
        eq(#c, 2); eq(c[2].name, "乙"); eq(c[2].pill, "outline")
        eq(settings.cities({ { name = "丙", lat = 5, lon = 6 } }, mine)[1].name, "丙")
    end)
end)

describe("settings.sources", function()
    it("沒有設定時預設標題「工作」「個人」、沒有 ics 網址", function()
        local s = settings.sources(nil)
        eq(s.ics_url, nil); eq(s.ics_title, "工作"); eq(s.google_title, "個人"); eq(s.google_calendars, {})
    end)
    it("採用自訂標題與日曆，略過空白名稱", function()
        local s = settings.sources{ ics_url = "https://example.com/a.ics", ics_title = "專案", google_title = "家庭",
                                    google_calendars = { "家庭", "", 3 } }
        eq(s.ics_url, "https://example.com/a.ics"); eq(s.ics_title, "專案"); eq(s.google_title, "家庭")
        eq(s.google_calendars, { "家庭" })
    end)
    it("標題超過 8 個字時截斷，空白標題用預設", function()
        local s = settings.sources{ ics_title = "一二三四五六七八九", google_title = "  " }
        eq(s.ics_title, "一二三四五六七八"); eq(s.google_title, "個人")
    end)
end)
