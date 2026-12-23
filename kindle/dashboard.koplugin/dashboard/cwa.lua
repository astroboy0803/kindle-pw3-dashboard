-- dashboard/cwa.lua
-- 中央氣象署（CWA）開放資料平台：台灣鄉鎮市區 3 天逐 3 小時＋7 天預報（含體感溫度）。
-- 純邏輯，不做網路 I/O；回傳結構與 dashboard/weather.lua 一致，方便共用顯示與警示模組。
local util = require("dashboard/util")

local M = {}

-- 22 縣市對應 F-D0047 資料集代碼：{ 3 天逐 3 小時, 7 天逐 12 小時 }
local COUNTY_IDS = {
    ["宜蘭縣"] = { "F-D0047-001", "F-D0047-003" },
    ["桃園市"] = { "F-D0047-005", "F-D0047-007" },
    ["新竹縣"] = { "F-D0047-009", "F-D0047-011" },
    ["苗栗縣"] = { "F-D0047-013", "F-D0047-015" },
    ["彰化縣"] = { "F-D0047-017", "F-D0047-019" },
    ["南投縣"] = { "F-D0047-021", "F-D0047-023" },
    ["雲林縣"] = { "F-D0047-025", "F-D0047-027" },
    ["嘉義縣"] = { "F-D0047-029", "F-D0047-031" },
    ["屏東縣"] = { "F-D0047-033", "F-D0047-035" },
    ["臺東縣"] = { "F-D0047-037", "F-D0047-039" },
    ["花蓮縣"] = { "F-D0047-041", "F-D0047-043" },
    ["澎湖縣"] = { "F-D0047-045", "F-D0047-047" },
    ["基隆市"] = { "F-D0047-049", "F-D0047-051" },
    ["新竹市"] = { "F-D0047-053", "F-D0047-055" },
    ["嘉義市"] = { "F-D0047-057", "F-D0047-059" },
    ["臺北市"] = { "F-D0047-061", "F-D0047-063" },
    ["高雄市"] = { "F-D0047-065", "F-D0047-067" },
    ["新北市"] = { "F-D0047-069", "F-D0047-071" },
    ["臺中市"] = { "F-D0047-073", "F-D0047-075" },
    ["臺南市"] = { "F-D0047-077", "F-D0047-079" },
    ["連江縣"] = { "F-D0047-081", "F-D0047-083" },
    ["金門縣"] = { "F-D0047-085", "F-D0047-087" },
}

local SHORT_TO_COUNTY = {
    ["台北"] = "臺北市", ["臺北"] = "臺北市", ["台北市"] = "臺北市",
    ["新北"] = "新北市",
    ["桃園"] = "桃園市",
    ["台中"] = "臺中市", ["臺中"] = "臺中市", ["台中市"] = "臺中市",
    ["台南"] = "臺南市", ["臺南"] = "臺南市", ["台南市"] = "臺南市",
    ["高雄"] = "高雄市",
    ["基隆"] = "基隆市",
    ["新竹市"] = "新竹市", ["新竹縣"] = "新竹縣", ["新竹"] = "新竹市",
    ["苗栗"] = "苗栗縣", ["彰化"] = "彰化縣", ["南投"] = "南投縣",
    ["雲林"] = "雲林縣", ["嘉義市"] = "嘉義市", ["嘉義縣"] = "嘉義縣", ["嘉義"] = "嘉義市",
    ["屏東"] = "屏東縣", ["宜蘭"] = "宜蘭縣", ["花蓮"] = "花蓮縣",
    ["台東"] = "臺東縣", ["臺東"] = "臺東縣", ["台東縣"] = "臺東縣",
    ["澎湖"] = "澎湖縣", ["金門"] = "金門縣", ["連江"] = "連江縣", ["馬祖"] = "連江縣",
}

function M.normalize_county(name)
    if type(name) ~= "string" then return nil end
    local s = name:gsub("^%s+", ""):gsub("%s+$", "")
    if COUNTY_IDS[s] then return s end
    local mapped = SHORT_TO_COUNTY[s]
    if mapped and COUNTY_IDS[mapped] then return mapped end
    local alt = s:gsub("^台", "臺")
    if COUNTY_IDS[alt] then return alt end
    return nil
end

function M.dataset_ids(county)
    local c = M.normalize_county(county)
    if not c then return nil end
    return COUNTY_IDS[c][1], COUNTY_IDS[c][2]
end

local function url_encode(s)
    return (tostring(s):gsub("([^%w%-_%.~])", function(ch)
        return string.format("%%%02X", string.byte(ch))
    end))
end

--- 產生 CWA 3 天逐 3 小時預報 URL（指定單一鄉鎮市區）
function M.url_3d(county, district, api_key)
    local id3 = M.dataset_ids(county)
    if not (id3 and type(district) == "string" and district ~= "" and type(api_key) == "string" and api_key ~= "") then
        return nil
    end
    return "https://opendata.cwa.gov.tw/api/v1/rest/datastore/" .. id3
        .. "?Authorization=" .. url_encode(api_key)
        .. "&LocationName=" .. url_encode(district)
end

--- 產生 CWA 7 天逐 12 小時預報 URL（指定單一鄉鎮市區）
function M.url_7d(county, district, api_key)
    local _, id7 = M.dataset_ids(county)
    if not (id7 and type(district) == "string" and district ~= "" and type(api_key) == "string" and api_key ~= "") then
        return nil
    end
    return "https://opendata.cwa.gov.tw/api/v1/rest/datastore/" .. id7
        .. "?Authorization=" .. url_encode(api_key)
        .. "&LocationName=" .. url_encode(district)
end

--------------------------------------------------------------------------
-- CWA 天氣現象代碼（01–42）→ WMO weather_code
--------------------------------------------------------------------------
function M.wx_to_wmo(cwa_code)
    local n = tonumber(cwa_code)
    if not n then return 3 end
    if n == 1 then return 0 end                                  -- 晴
    if n == 2 or n == 3 then return 2 end                        -- 晴時多雲／多雲時晴
    if n >= 4 and n <= 7 then return 3 end                       -- 多雲／陰
    if n == 8 or n == 9 or n == 10 then return 80 end            -- 短暫陣雨
    if n == 11 then return 61 end                                -- 陣雨／短暫雨
    if n >= 12 and n <= 14 then return 63 end                    -- 雨
    if n >= 15 and n <= 18 then return 95 end                    -- 雷陣雨
    if n >= 19 and n <= 22 then return 80 end                    -- 晴／多雲午後短暫雷陣雨
    if n == 23 then return 71 end                                -- 雨夾雪
    if n >= 24 and n <= 28 then return 45 end                    -- 霧
    if n >= 29 and n <= 32 then return 61 end                    -- 局部短暫雨
    if n >= 33 and n <= 36 then return 95 end                    -- 局部雷陣雨
    if n >= 37 and n <= 41 then return 81 end                    -- 霧雨／陣雨
    if n == 42 then return 73 end                                -- 下雪
    return 3
end

--------------------------------------------------------------------------
-- 解析輔助（同時相容 CWA v2 PascalCase 與舊版 camelCase）
--------------------------------------------------------------------------
local function field(t, ...)
    if type(t) ~= "table" then return nil end
    for i = 1, select("#", ...) do
        local v = t[select(i, ...)]
        if v ~= nil then return v end
    end
    return nil
end

local function first_location(j, district)
    local rec = field(j, "records", "Records")
    local locs = field(rec, "Locations", "locations")
    if type(locs) ~= "table" or not locs[1] then return nil end
    local list = field(locs[1], "Location", "location")
    if type(list) ~= "table" or #list == 0 then return nil end
    if district then
        for _, loc in ipairs(list) do
            if field(loc, "LocationName", "locationName") == district then return loc end
        end
    end
    return list[1]
end

local function elements_map(loc)
    local out = {}
    local list = field(loc, "WeatherElement", "weatherElement")
    if type(list) ~= "table" then return out end
    for _, el in ipairs(list) do
        local name = field(el, "ElementName", "elementName")
        local times = field(el, "Time", "time")
        if type(name) == "string" and type(times) == "table" then
            out[name] = times
        end
    end
    return out
end

local function extract_num(ev_list, keys)
    if type(ev_list) ~= "table" or not ev_list[1] then return nil end
    local v = ev_list[1]
    if type(v) ~= "table" then return util.round(tonumber(v)) end
    for _, k in ipairs(keys) do
        if v[k] ~= nil then
            local n = tonumber(v[k])
            if n ~= nil then return util.round(n) end
        end
    end
    if v.value ~= nil then
        local n = tonumber(v.value)
        if n ~= nil then return util.round(n) end
    end
    return nil
end

local function extract_wx(ev_list)
    if type(ev_list) ~= "table" or not ev_list[1] then return nil end
    -- v2: { Weather = "多雲", WeatherCode = "04" }
    local v1 = ev_list[1]
    if type(v1) == "table" then
        local code = field(v1, "WeatherCode", "weatherCode")
        if code ~= nil then return M.wx_to_wmo(code) end
    end
    -- v1: [ { value = "多雲" }, { value = "04" } ]
    local v2 = ev_list[2]
    if type(v2) == "table" and v2.value ~= nil then
        return M.wx_to_wmo(v2.value)
    end
    return nil
end

local function time_key(slot)
    local s = field(slot, "DataTime", "dataTime", "StartTime", "startTime")
    if type(s) ~= "string" then return nil end
    return s:sub(1, 16) -- "YYYY-MM-DDTHH:MM"
end

local function date_of(slot)
    local s = field(slot, "StartTime", "startTime", "DataTime", "dataTime")
    if type(s) ~= "string" or #s < 10 then return nil end
    return s:sub(1, 10)
end

local function hour_of(slot)
    local s = field(slot, "StartTime", "startTime", "DataTime", "dataTime")
    if type(s) ~= "string" or #s < 13 then return nil end
    return tonumber(s:sub(12, 13))
end

local function pick_slot(slots, now_str)
    if type(slots) ~= "table" or #slots == 0 then return nil end
    local best = slots[1]
    if not now_str then return best end
    for _, s in ipairs(slots) do
        local st = field(s, "StartTime", "startTime", "DataTime", "dataTime")
        local et = field(s, "EndTime", "endTime")
        if type(st) == "string" then
            local st16 = st:sub(1, 16)
            if type(et) == "string" and now_str >= st16 and now_str < et:sub(1, 16) then
                return s
            end
            if st16 <= now_str then best = s end
        end
    end
    return best
end

local function severity(wmo)
    if not wmo then return 0 end
    if wmo >= 95 then return 5 end
    if wmo >= 80 then return 4 end
    if wmo >= 61 then return 3 end
    if wmo == 45 then return 2 end
    return 1
end

--- 合併解析 CWA 3 天逐 3 小時（j3）與 7 天逐 12 小時（j7）JSON。
--- 回傳與 weather.parse 相同結構：{ temp, feels, code, is_day, time, source="cwa", days, hourly }
function M.parse(j3, j7, now, district)
    if type(j7) ~= "table" then return nil, "cwa: missing 7-day response" end
    local loc7 = first_location(j7, district)
    if not loc7 then return nil, "cwa: missing location in 7-day response" end
    local el7 = elements_map(loc7)

    local t = now and util.to_tm(now) or nil
    local now_str = t and string.format("%04d-%02d-%02dT%02d:%02d", t.year, t.month, t.day, t.hour, t.min) or nil

    -- 1. 整理 7 天每日資料（合併同日期的白天／晚上兩段）
    local by_date, order = {}, {}
    local function ensure_day(d)
        if not by_date[d] then
            by_date[d] = { date = d }
            order[#order + 1] = d
        end
        return by_date[d]
    end

    local function fold_max(slots, key, vkeys)
        for _, s in ipairs(slots or {}) do
            local d = date_of(s)
            local val = extract_num(field(s, "ElementValue", "elementValue"), vkeys)
            if d and val ~= nil then
                local row = ensure_day(d)
                if row[key] == nil or val > row[key] then row[key] = val end
            end
        end
    end
    local function fold_min(slots, key, vkeys)
        for _, s in ipairs(slots or {}) do
            local d = date_of(s)
            local val = extract_num(field(s, "ElementValue", "elementValue"), vkeys)
            if d and val ~= nil then
                local row = ensure_day(d)
                if row[key] == nil or val < row[key] then row[key] = val end
            end
        end
    end

    fold_max(el7["最高溫度"] or el7["MaxT"], "hi", { "MaxTemperature", "Temperature" })
    fold_min(el7["最低溫度"] or el7["MinT"], "lo", { "MinTemperature", "Temperature" })
    fold_max(el7["最高體感溫度"] or el7["MaxAT"], "feels_hi", { "MaxApparentTemperature", "ApparentTemperature" })
    fold_min(el7["最低體感溫度"] or el7["MinAT"], "feels_lo", { "MinApparentTemperature", "ApparentTemperature" })
    fold_max(el7["12小時降雨機率"] or el7["PoP12h"], "pop", { "ProbabilityOfPrecipitation" })

    for _, s in ipairs(el7["天氣現象"] or el7["Wx"] or {}) do
        local d = date_of(s)
        local wmo = extract_wx(field(s, "ElementValue", "elementValue"))
        if d and wmo ~= nil then
            local row = ensure_day(d)
            -- 優先取白天（06:00），或較嚴重的天氣代碼
            local hr = hour_of(s) or 0
            if row.code == nil or hr == 6 or severity(wmo) > severity(row.code) then
                row.code = wmo
            end
        end
    end

    table.sort(order)
    local days = {}
    for _, d in ipairs(order) do
        days[#days + 1] = by_date[d]
    end
    if #days == 0 then return nil, "cwa: empty 7-day forecast" end

    -- 2. 從 3 天逐 3 小時（j3）取目前溫度、目前體感、目前天氣代碼與逐時列表
    local temp, feels, code, cur_time
    local hourly = {}
    local loc3 = type(j3) == "table" and first_location(j3, district) or nil
    if loc3 then
        local el3 = elements_map(loc3)
        local t_slots = el3["溫度"] or el3["T"]
        local at_slots = el3["體感溫度"] or el3["AT"]
        local wx_slots = el3["天氣現象"] or el3["Wx"]
        local pop_slots = el3["3小時降雨機率"] or el3["PoP3h"]

        local ts = pick_slot(t_slots, now_str)
        if ts then
            temp = extract_num(field(ts, "ElementValue", "elementValue"), { "Temperature" })
            cur_time = time_key(ts)
        end
        local ats = pick_slot(at_slots, now_str)
        if ats then
            feels = extract_num(field(ats, "ElementValue", "elementValue"), { "ApparentTemperature" })
        end
        local wxs = pick_slot(wx_slots, now_str)
        if wxs then
            code = extract_wx(field(wxs, "ElementValue", "elementValue"))
        end

        -- 組合逐時（每 3 小時一筆，供降雨警示與白糰使用）
        local wx_by_t = {}
        for _, s in ipairs(wx_slots or {}) do
            local k = time_key(s)
            if k then wx_by_t[k] = extract_wx(field(s, "ElementValue", "elementValue")) end
        end
        for _, s in ipairs(pop_slots or {}) do
            local k = time_key(s)
            if k then
                local pop = extract_num(field(s, "ElementValue", "elementValue"), { "ProbabilityOfPrecipitation" })
                hourly[#hourly + 1] = { time = k, pop = pop, code = wx_by_t[k] or code or 3 }
            end
        end
    end

    -- 若缺 3 天資料，退回使用 7 天第一天的平均溫度與天氣
    if temp == nil then
        local d1 = days[1]
        if d1.hi and d1.lo then temp = util.round((d1.hi + d1.lo) / 2)
        else temp = d1.hi or d1.lo end
    end
    if feels == nil then
        local d1 = days[1]
        if d1.feels_hi and d1.feels_lo then feels = util.round((d1.feels_hi + d1.feels_lo) / 2)
        else feels = d1.feels_hi or d1.feels_lo or temp end
    end
    if code == nil then code = days[1].code or 3 end
    if temp == nil then return nil, "cwa: missing temperature" end

    local hr = t and t.hour or 12
    local is_day = hr >= 6 and hr < 18

    return {
        temp = temp,
        feels = feels,
        code = code,
        is_day = is_day,
        time = cur_time,
        source = "cwa",
        days = days,
        hourly = hourly,
    }
end

return M
