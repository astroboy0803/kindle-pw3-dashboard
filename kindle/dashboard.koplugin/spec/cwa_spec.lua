local S = require("spec.framework")
local cwa = require("dashboard/cwa")
local describe, it, eq, truthy = S.describe, S.it, S.eq, S.truthy

describe("cwa.dataset_ids 與 URL", function()
    it("支援簡稱與台／臺字形", function()
        local a3, a7 = cwa.dataset_ids("台北")
        eq(a3, "F-D0047-061"); eq(a7, "F-D0047-063")
        local b3, b7 = cwa.dataset_ids("台中市")
        eq(b3, "F-D0047-073"); eq(b7, "F-D0047-075")
        eq(cwa.dataset_ids("Tokyo"), nil)
    end)
    it("產生含編碼鄉鎮名與授權碼的 URL", function()
        local u3 = cwa.url_3d("台北", "內湖區", "TEST-KEY")
        local u7 = cwa.url_7d("台中", "西屯區", "TEST-KEY")
        S.matches(u3, "^https://opendata%.cwa%.gov%.tw/api/v1/rest/datastore/F%-D0047%-061%?")
        S.matches(u3, "Authorization=TEST%-KEY")
        S.matches(u3, "LocationName=%%E5%%85%%A7%%E6%%B9%%96%%E5%%8D%%80")
        S.matches(u7, "F%-D0047%-075")
    end)
end)

describe("cwa.wx_to_wmo", function()
    it("常見天氣代碼對應正確", function()
        eq(cwa.wx_to_wmo("01"), 0)
        eq(cwa.wx_to_wmo("02"), 2)
        eq(cwa.wx_to_wmo("04"), 3)
        eq(cwa.wx_to_wmo("08"), 80)
        eq(cwa.wx_to_wmo("15"), 95)
        eq(cwa.wx_to_wmo("24"), 45)
    end)
end)

describe("cwa.parse（v2 PascalCase＋中文要素名）", function()
    local j3 = {
        records = {
            Locations = { {
                Location = { {
                    LocationName = "內湖區",
                    WeatherElement = {
                        { ElementName = "溫度", Time = {
                            { DataTime = "2026-12-23T18:00:00+08:00", ElementValue = { { Temperature = "21" } } },
                            { DataTime = "2026-12-23T21:00:00+08:00", ElementValue = { { Temperature = "19" } } },
                        } },
                        { ElementName = "體感溫度", Time = {
                            { DataTime = "2026-12-23T18:00:00+08:00", ElementValue = { { ApparentTemperature = "20" } } },
                            { DataTime = "2026-12-23T21:00:00+08:00", ElementValue = { { ApparentTemperature = "18" } } },
                        } },
                        { ElementName = "天氣現象", Time = {
                            { StartTime = "2026-12-23T18:00:00+08:00", EndTime = "2026-12-23T21:00:00+08:00",
                              ElementValue = { { Weather = "多雲時晴", WeatherCode = "03" } } },
                            { StartTime = "2026-12-23T21:00:00+08:00", EndTime = "2026-12-24T00:00:00+08:00",
                              ElementValue = { { Weather = "短暫陣雨", WeatherCode = "08" } } },
                        } },
                        { ElementName = "3小時降雨機率", Time = {
                            { StartTime = "2026-12-23T18:00:00+08:00", EndTime = "2026-12-23T21:00:00+08:00",
                              ElementValue = { { ProbabilityOfPrecipitation = "30" } } },
                            { StartTime = "2026-12-23T21:00:00+08:00", EndTime = "2026-12-24T00:00:00+08:00",
                              ElementValue = { { ProbabilityOfPrecipitation = "70" } } },
                        } },
                    },
                } },
            } },
        },
    }
    local j7 = {
        records = {
            Locations = { {
                Location = { {
                    LocationName = "內湖區",
                    WeatherElement = {
                        { ElementName = "最高溫度", Time = {
                            { StartTime = "2026-12-23T06:00:00+08:00", ElementValue = { { MaxTemperature = "23" } } },
                            { StartTime = "2026-12-23T18:00:00+08:00", ElementValue = { { MaxTemperature = "19" } } },
                            { StartTime = "2026-12-24T06:00:00+08:00", ElementValue = { { MaxTemperature = "19" } } },
                        } },
                        { ElementName = "最低溫度", Time = {
                            { StartTime = "2026-12-23T06:00:00+08:00", ElementValue = { { MinTemperature = "19" } } },
                            { StartTime = "2026-12-23T18:00:00+08:00", ElementValue = { { MinTemperature = "17" } } },
                            { StartTime = "2026-12-24T06:00:00+08:00", ElementValue = { { MinTemperature = "15" } } },
                        } },
                        { ElementName = "最高體感溫度", Time = {
                            { StartTime = "2026-12-23T06:00:00+08:00", ElementValue = { { MaxApparentTemperature = "22" } } },
                            { StartTime = "2026-12-24T06:00:00+08:00", ElementValue = { { MaxApparentTemperature = "18" } } },
                        } },
                        { ElementName = "最低體感溫度", Time = {
                            { StartTime = "2026-12-23T18:00:00+08:00", ElementValue = { { MinApparentTemperature = "16" } } },
                            { StartTime = "2026-12-24T18:00:00+08:00", ElementValue = { { MinApparentTemperature = "13" } } },
                        } },
                        { ElementName = "12小時降雨機率", Time = {
                            { StartTime = "2026-12-23T06:00:00+08:00", ElementValue = { { ProbabilityOfPrecipitation = "20" } } },
                            { StartTime = "2026-12-23T18:00:00+08:00", ElementValue = { { ProbabilityOfPrecipitation = "30" } } },
                            { StartTime = "2026-12-24T06:00:00+08:00", ElementValue = { { ProbabilityOfPrecipitation = "70" } } },
                        } },
                        { ElementName = "天氣現象", Time = {
                            { StartTime = "2026-12-23T06:00:00+08:00", ElementValue = { { Weather = "多雲時晴", WeatherCode = "03" } } },
                            { StartTime = "2026-12-24T06:00:00+08:00", ElementValue = { { Weather = "短暫陣雨", WeatherCode = "08" } } },
                        } },
                    },
                } },
            } },
        },
    }

    it("合併 3 天逐 3 小時與 7 天每日（含體感）", function()
        local now = { year = 2026, month = 12, day = 23, hour = 19, min = 30 }
        local p, err = cwa.parse(j3, j7, now, "內湖區")
        truthy(p, err)
        eq(p.temp, 21)
        eq(p.feels, 20)
        eq(p.code, 2)
        eq(p.is_day, false)
        eq(p.source, "cwa")
        eq(#p.days, 2)
        eq(p.days[1], { date = "2026-12-23", hi = 23, lo = 17, feels_hi = 22, feels_lo = 16, pop = 30, code = 2 })
        eq(p.days[2], { date = "2026-12-24", hi = 19, lo = 15, feels_hi = 18, feels_lo = 13, pop = 70, code = 80 })
        eq(#p.hourly, 2)
        eq(p.hourly[2].pop, 70)
    end)

    it("缺 3 天資料時仍可由 7 天退回推算", function()
        local now = { year = 2026, month = 12, day = 23, hour = 10, min = 0 }
        local p, err = cwa.parse(nil, j7, now, "內湖區")
        truthy(p, err)
        eq(p.temp, 20)
        eq(p.feels, 19)
        eq(p.is_day, true)
    end)
end)
