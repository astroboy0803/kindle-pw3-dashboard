--[[ Fetch weather and Taiwan holidays, keep the last good copy on disk.
Offline or failing requests keep the cache; nothing here shows dialogs.

Cache shape (what Model:apply_cache expects):
  { wx = { c1 = parsed, c2 = parsed }, last_success = epoch,
    holidays = { ["2026-12-25"] = {...} }, holiday_years = { ["2026"] = true } }
]]
local logger = require("logger")
local http = require("dashboard/http")
local store = require("dashboard/store")
local weather = require("dashboard/weather")
local cwa = require("dashboard/cwa")
local location = require("dashboard/location")
local calendar = require("dashboard/calendar")

local HOLIDAY_URL = "https://cdn.jsdelivr.net/gh/ruyut/TaiwanCalendar/data/%d.json"

local M = {}

local function online()
    local ok, NetworkMgr = pcall(require, "ui/network/manager")
    if not ok then return true end
    local ok2, res = pcall(function() return NetworkMgr:isOnline() end)
    return (not ok2) or res
end

local function holidays_cache()
    return store.load("holidays") or { years = {} }
end

local function build(wx_cache, hol)
    local merged, years = {}, {}
    for y, map in pairs(hol.years or {}) do
        years[tostring(y)] = true
        for k, v in pairs(map) do merged[k] = v end
    end
    return {
        wx = wx_cache and wx_cache.wx or {},
        current_loc = wx_cache and wx_cache.current_loc or nil,
        last_success = wx_cache and wx_cache.last_success or nil,
        holidays = merged,
        holiday_years = years,
    }
end

function M.load_cache()
    return build(store.load("weather"), holidays_cache())
end

--- Fetch one location: prefers CWA when api_key + Taiwan county + district are available;
--- otherwise falls back to Open-Meteo (requires lat/lon).
function M.fetch_one(loc, api_key, now)
    if api_key and loc.city and loc.district and cwa.dataset_ids(loc.city) then
        local u7 = cwa.url_7d(loc.city, loc.district, api_key)
        local u3 = cwa.url_3d(loc.city, loc.district, api_key)
        local j7, e7 = u7 and http.get_json(u7, 25) or nil, "invalid cwa url"
        local j3 = u3 and http.get_json(u3, 25) or nil
        if j7 then
            local parsed, perr = cwa.parse(j3, j7, now, loc.district)
            if parsed then return parsed end
            logger.warn("dashboard: cwa parse failed, falling back:", loc.name, perr)
        else
            logger.warn("dashboard: cwa fetch failed, falling back:", loc.name, e7)
        end
    end
    if loc.lat and loc.lon then
        local data, err = http.get_json(weather.url(loc.lat, loc.lon), 20)
        if not data then return nil, err end
        return weather.parse(data)
    end
    return nil, "weather: no coordinates or CWA data for " .. tostring(loc.name)
end

function M.refresh_weather(cities)
    local cache = store.load("weather") or { wx = {} }
    cache.wx = cache.wx or {}
    local wanted = {}
    for _, c in ipairs(cities) do wanted[c.key] = true end
    for k in pairs(cache.wx) do if not wanted[k] then cache.wx[k] = nil end end -- cities removed or renamed
    local all_ok = true
    for _, c in ipairs(cities) do
        local parsed, err = M.fetch_one(c, nil, os.date("*t"))
        if parsed then
            cache.wx[c.key] = parsed
        else
            all_ok = false
            logger.warn("dashboard: weather", c.key, err)
        end
    end
    if all_ok then cache.last_success = os.time() end
    store.save("weather", cache)
    return cache
end

--- Refresh current location (Wi-Fi SSID -> IP fallback -> default) + favorites.
function M.refresh_locations(wcfg, now)
    local cache = store.load("weather") or { wx = {} }
    cache.wx = cache.wx or {}
    local ssid = location.current_ssid()
    local ip_parsed = nil
    if not (ssid and wcfg.wifi_locations and wcfg.wifi_locations[ssid]) then
        local ip_raw = http.get_json(location.IP_URL, 10)
        ip_parsed = location.parse_ipwho(ip_raw)
    end
    local cur_loc = location.resolve(ssid, wcfg.wifi_locations, ip_parsed, wcfg.default_location)
    cache.current_loc = cur_loc

    local jobs = {}
    if cur_loc then jobs[#jobs + 1] = { key = "cur", loc = cur_loc } end
    for _, f in ipairs(wcfg.favorites or {}) do
        jobs[#jobs + 1] = { key = f.key, loc = f }
    end

    local wanted = {}
    for _, j in ipairs(jobs) do wanted[j.key] = true end
    for k in pairs(cache.wx) do if not wanted[k] then cache.wx[k] = nil end end

    local all_ok = true
    local memo = {}
    for _, j in ipairs(jobs) do
        local sig = (j.loc.city or "") .. "|" .. (j.loc.district or "") .. "|" .. tostring(j.loc.lat) .. "|" .. tostring(j.loc.lon)
        local parsed, err
        if memo[sig] then
            parsed = memo[sig]
        else
            parsed, err = M.fetch_one(j.loc, wcfg.cwa_api_key, now)
            if parsed then memo[sig] = parsed end
        end
        if parsed then
            cache.wx[j.key] = parsed
        else
            all_ok = false
            logger.warn("dashboard: weather", j.key, err)
        end
    end
    if all_ok then cache.last_success = os.time() end
    store.save("weather", cache)
    return cache
end

function M.refresh_all_locations(wcfg, now)
    if not online() then
        logger.info("dashboard: offline, keeping cache")
        return M.load_cache()
    end
    local healed = location.ensure_default_route()
    if healed then logger.info("dashboard: restored default route via", healed) end
    local wx = M.refresh_locations(wcfg, now)
    local hol = M.ensure_holidays(calendar.years_needed(now))
    return build(wx, hol)
end

function M.ensure_holidays(years)
    local hol = holidays_cache()
    hol.years = hol.years or {}
    local changed = false
    for _, y in ipairs(years) do
        if not hol.years[tostring(y)] then
            local data, err = http.get_json(string.format(HOLIDAY_URL, y), 20)
            if type(data) == "table" and #data > 0 then
                hol.years[tostring(y)] = calendar.parse_tw(data)
                changed = true
            else
                -- 404 until the government publishes next year's calendar: try again next refresh
                logger.info("dashboard: holidays", y, "not available:", err)
            end
        end
    end
    if changed then store.save("holidays", hol) end
    return hol
end

--- Load one year's holidays on demand (calendar browsing). Returns merged cache or nil offline.
function M.fetch_year(year)
    if not online() then return nil end
    local hol = M.ensure_holidays({ year })
    return build(store.load("weather"), hol)
end

--- One refresh cycle. Returns the merged cache.
function M.refresh_all(cities, now)
    if not online() then
        logger.info("dashboard: offline, keeping cache")
        return M.load_cache()
    end
    local healed = location.ensure_default_route()
    if healed then logger.info("dashboard: restored default route via", healed) end
    local wx = M.refresh_weather(cities)
    local hol = M.ensure_holidays(calendar.years_needed(now))
    return build(wx, hol)
end

return M
