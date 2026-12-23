-- dashboard/weather.lua
-- Open-Meteo：URL、天氣代碼描述與分類、解析、逐日與逐時查詢。純邏輯，不做網路 I/O。
--
-- 時間約定：now 為台北當地時間（os.date("*t") 格式 table 或 epoch 秒）。
-- Open-Meteo 以 timezone=Asia/Taipei 回傳當地時間字串，因此比較時一律用字串 "YYYY-MM-DD"／"YYYY-MM-DDTHH:00"。
local util = require("dashboard/util")

local M = {}

--------------------------------------------------------------------------
-- URL
--------------------------------------------------------------------------
local function fmt_coord(x)
    -- 固定 4 位小數，避免 tostring 產生 1e-05 之類的格式
    return string.format("%.4f", x)
end

--- Open-Meteo forecast URL（單一城市，7 天預報＋體感溫度）
function M.url(lat, lon)
    return "https://api.open-meteo.com/v1/forecast"
        .. "?latitude=" .. fmt_coord(lat)
        .. "&longitude=" .. fmt_coord(lon)
        .. "&current=temperature_2m,apparent_temperature,weather_code,is_day"
        .. "&hourly=precipitation_probability,weather_code"
        .. "&daily=weather_code,temperature_2m_max,temperature_2m_min,apparent_temperature_max,apparent_temperature_min,precipitation_probability_max"
        .. "&timezone=Asia%2FTaipei"
        .. "&forecast_days=7"
end

--------------------------------------------------------------------------
-- 天氣代碼 → 描述與分類（WMO weather code）
--------------------------------------------------------------------------
local DESC = {
    [0] = "晴", [1] = "晴", [2] = "多雲時晴", [3] = "陰",
    [45] = "有霧", [48] = "有霧",
    [51] = "毛毛雨", [53] = "毛毛雨", [55] = "毛毛雨", [56] = "毛毛雨", [57] = "毛毛雨",
    [61] = "小雨", [63] = "雨", [65] = "大雨", [66] = "凍雨", [67] = "凍雨",
    [71] = "小雪", [73] = "雪", [75] = "大雪", [77] = "雪",
    [80] = "短暫陣雨", [81] = "陣雨", [82] = "強陣雨",
    [85] = "陣雪", [86] = "陣雪",
    [95] = "雷陣雨", [96] = "雷雨冰雹", [99] = "雷雨冰雹",
}

function M.desc(code)
    code = util.num(code)
    return (code and DESC[code]) or "—"
end

local function is_drizzle(c) return c >= 51 and c <= 57 end
local function is_rain(c) return (c >= 51 and c <= 67) or (c >= 80 and c <= 82) end
local function is_snow(c) return (c >= 71 and c <= 77) or c == 85 or c == 86 end
local function is_storm(c) return c >= 95 and c <= 99 end
M.is_rain, M.is_snow, M.is_storm, M.is_drizzle = is_rain, is_snow, is_storm, is_drizzle

--------------------------------------------------------------------------
-- 解析
--------------------------------------------------------------------------
local function arr(t, k)
    local v = type(t) == "table" and t[k] or nil
    if type(v) == "table" then return v end
    return nil
end

--- 解析 Open-Meteo JSON（已 decode 成 table）。
--- 成功：{ temp, code, is_day, time, days = {{date,hi,lo,pop,code}...}, hourly = {{time,pop,code}...} }
--- 失敗：nil, 錯誤字串（永不 throw）
function M.parse(j)
    if type(j) ~= "table" then return nil, "weather: response is not a table" end
    local cur = j.current
    if type(cur) ~= "table" then return nil, "weather: missing current" end
    local temp = util.round(cur.temperature_2m)
    local feels = util.round(cur.apparent_temperature)
    local code = util.num(cur.weather_code)
    if temp == nil then return nil, "weather: missing current.temperature_2m" end
    if code == nil then return nil, "weather: missing current.weather_code" end
    local is_day_n = util.num(cur.is_day)

    local daily = j.daily
    local dtime = arr(daily, "time")
    if not dtime or #dtime == 0 then return nil, "weather: missing daily.time" end
    local dcode, dmax = arr(daily, "weather_code"), arr(daily, "temperature_2m_max")
    local dmin, dpop = arr(daily, "temperature_2m_min"), arr(daily, "precipitation_probability_max")
    if not (dcode and dmax and dmin and dpop) then return nil, "weather: missing daily fields" end
    local dfmax, dfmin = arr(daily, "apparent_temperature_max"), arr(daily, "apparent_temperature_min")

    local days = {}
    for i, date in ipairs(dtime) do
        if type(date) == "string" then
            days[#days + 1] = {
                date = date,
                hi = util.round(dmax[i]),
                lo = util.round(dmin[i]),
                feels_hi = dfmax and util.round(dfmax[i]) or nil,
                feels_lo = dfmin and util.round(dfmin[i]) or nil,
                pop = util.round(dpop[i]),
                code = util.num(dcode[i]),
            }
        end
    end

    local hourly = j.hourly
    local htime = arr(hourly, "time")
    local hpop, hcode = arr(hourly, "precipitation_probability"), arr(hourly, "weather_code")
    if not (htime and hpop and hcode) then return nil, "weather: missing hourly fields" end
    local hours = {}
    for i, t in ipairs(htime) do
        if type(t) == "string" then
            hours[#hours + 1] = { time = t, pop = util.round(hpop[i]), code = util.num(hcode[i]) }
        end
    end

    return {
        temp = temp,
        feels = feels,
        code = code,
        is_day = is_day_n ~= 0, -- 缺值時當白天
        time = type(cur.time) == "string" and cur.time or nil,
        days = days,
        hourly = hours,
    }
end

--------------------------------------------------------------------------
-- 查詢輔助
--------------------------------------------------------------------------
function M.find_day(parsed, date)
    if not parsed or not parsed.days then return nil end
    for _, d in ipairs(parsed.days) do
        if d.date == date then return d end
    end
    return nil
end

--- 取出 [from_str, to_str) 的逐時資料（字串比較，格式 "YYYY-MM-DDTHH:00"）
function M.hours_between(parsed, from_str, to_str)
    local out = {}
    if not parsed or not parsed.hourly then return out end
    for _, h in ipairs(parsed.hourly) do
        if h.time >= from_str and h.time < to_str then out[#out + 1] = h end
    end
    return out
end

return M
