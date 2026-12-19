-- spec/helpers.lua — 測試用假資料產生器
local util = require("dashboard/util")
local json = require("spec.json")

local H = {}

H.ROOT = _G.__SPEC_ROOT or "."

function H.fixture(name)
    return json.read_file(H.ROOT .. "/spec/fixtures/" .. name)
end

--- os.date("*t") 格式的 table
function H.tm(y, m, d, hh, mm)
    return { year = y, month = m, day = d, hour = hh or 0, min = mm or 0, sec = 0, isdst = false }
end

--- 產生 Open-Meteo 原始回應（decode 後的 table），3 天 × 24 小時，從 date 00:00 開始。
--- o = { date="2026-12-19", temp=20.4, code=80, is_day=1,
---       days = { {hi=,lo=,pop=,code=}, {…}, {…} },
---       pop = number 或 function(day_index 1..3, hour 0..23) → pop,
---       hcode = number 或 function(day_index, hour) → code }
function H.om(o)
    local dates = { o.date, util.add_days(o.date, 1), util.add_days(o.date, 2) }
    local daily = { time = {}, weather_code = {}, temperature_2m_max = {}, temperature_2m_min = {},
                    precipitation_probability_max = {} }
    for i = 1, 3 do
        local d = (o.days and o.days[i]) or { hi = 25, lo = 18, pop = 0, code = 1 }
        daily.time[i] = dates[i]
        daily.weather_code[i] = d.code
        daily.temperature_2m_max[i] = d.hi
        daily.temperature_2m_min[i] = d.lo
        daily.precipitation_probability_max[i] = d.pop
    end
    local hourly = { time = {}, precipitation_probability = {}, weather_code = {} }
    local n = 0
    for i = 1, 3 do
        for hh = 0, 23 do
            n = n + 1
            hourly.time[n] = string.format("%sT%02d:00", dates[i], hh)
            local p = o.pop or 0
            if type(p) == "function" then p = p(i, hh) end
            local c = o.hcode or 1
            if type(c) == "function" then c = c(i, hh) end
            hourly.precipitation_probability[n] = p
            hourly.weather_code[n] = c
        end
    end
    return {
        timezone = "Asia/Taipei",
        current = { time = o.date .. "T12:00", temperature_2m = o.temp, weather_code = o.code,
                    is_day = o.is_day == nil and 1 or o.is_day },
        hourly = hourly,
        daily = daily,
    }
end

--- 直接拿到 parse 後的資料
function H.parsed(o)
    local weather = require("dashboard/weather")
    local p, err = weather.parse(H.om(o))
    assert(p, err)
    return p
end

return H
