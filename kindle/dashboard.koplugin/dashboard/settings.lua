--[[ Per-device settings kept only on the Kindle (koreader/settings/dashboard/).

cities.json  — one or two weather cities, in display order:
  [ { "name": "台北", "lat": 25.0330, "lon": 121.5654 } ]
sources.json — the two event sources (private, never in the repo):
  { "ics_url": "<published .ics URL>", "ics_title": "工作",
    "google_calendars": ["<calendar name>", ...], "google_title": "個人" }
Anything missing or invalid falls back to the defaults below.
]]
local M = {}

M.DEFAULT_CITIES = {
    { name = "台北", lat = 25.0330, lon = 121.5654 }, -- Taipei 101
}
M.MAX_CITIES = 2
M.DEFAULT_ICS_TITLE = "工作"
M.DEFAULT_GOOGLE_TITLE = "個人"
M.MAX_TITLE_CHARS = 8 -- the panel header has room for about 8 wide characters

local PILLS = { "solid", "outline" }

local function nonempty(s) return type(s) == "string" and s:match("%S") ~= nil end

local function valid_city(c)
    return type(c) == "table" and nonempty(c.name)
        and type(c.lat) == "number" and c.lat >= -90 and c.lat <= 90
        and type(c.lon) == "number" and c.lon >= -180 and c.lon <= 180
end

-- characters, not bytes (UTF-8)
local function clip(s, n)
    local out, count = {}, 0
    for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        count = count + 1
        if count > n then break end
        out[#out + 1] = ch
    end
    return table.concat(out)
end

local function valid_list(raw)
    if type(raw) ~= "table" or #raw < 1 or #raw > M.MAX_CITIES then return false end
    for i = 1, #raw do
        if not valid_city(raw[i]) then return false end
    end
    return true
end

--- raw cities.json → 1–2 cities { key="c1"|"c2", name, pill, lat, lon }.
-- Anything invalid uses `defaults` (a list in the same format; DEFAULT_CITIES when omitted).
function M.cities(raw, defaults)
    local list = valid_list(raw) and raw or defaults or M.DEFAULT_CITIES
    local out = {}
    for i = 1, #list do
        local c = list[i]
        out[i] = { key = "c" .. i, name = clip(c.name, 4), pill = PILLS[i], lat = c.lat, lon = c.lon }
    end
    return out
end

--- raw sources.json → { ics_url?, ics_title, google_calendars, google_title }.
function M.sources(raw)
    raw = type(raw) == "table" and raw or {}
    local url = raw.ics_url
    local cals = {}
    if type(raw.google_calendars) == "table" then
        for _, name in ipairs(raw.google_calendars) do
            if nonempty(name) then cals[#cals + 1] = name end
        end
    end
    return {
        ics_url = nonempty(url) and url or nil,
        ics_title = clip(nonempty(raw.ics_title) and raw.ics_title or M.DEFAULT_ICS_TITLE, M.MAX_TITLE_CHARS),
        google_calendars = cals,
        google_title = clip(nonempty(raw.google_title) and raw.google_title or M.DEFAULT_GOOGLE_TITLE,
                            M.MAX_TITLE_CHARS),
    }
end

local function load(name)
    local ok, store = pcall(require, "dashboard/store")
    return ok and store.load(name) or nil
end

function M.load_cities(defaults) return M.cities(load("cities"), defaults) end
function M.load_sources() return M.sources(load("sources")) end

local function clean_loc(raw)
    if type(raw) ~= "table" then return nil end
    local city = nonempty(raw.city) and clip(raw.city, 6) or (nonempty(raw.name) and clip(raw.name, 6) or nil)
    if not city then return nil end
    local district = nonempty(raw.district) and clip(raw.district, 6) or nil
    local lat = type(raw.lat) == "number" and raw.lat >= -90 and raw.lat <= 90 and raw.lat or nil
    local lon = type(raw.lon) == "number" and raw.lon >= -180 and raw.lon <= 180 and raw.lon or nil
    if not (district or (lat and lon)) then return nil end
    return {
        city = city,
        district = district,
        name = district and (city .. "・" .. district) or city,
        lat = lat,
        lon = lon,
    }
end

--- raw weather_config.json → { cwa_api_key?, wifi_locations, favorites, default_location }.
function M.weather_config(raw, defaults)
    raw = type(raw) == "table" and raw or {}
    defaults = type(defaults) == "table" and defaults or {}
    local key = nonempty(raw.cwa_api_key) and raw.cwa_api_key:gsub("^%s+", ""):gsub("%s+$", "") or nil
    local wifi = {}
    if type(raw.wifi_locations) == "table" then
        for ssid, loc in pairs(raw.wifi_locations) do
            if nonempty(ssid) then
                local c = clean_loc(loc)
                if c then wifi[ssid] = c end
            end
        end
    end
    local favs = {}
    local src_favs = type(raw.favorites) == "table" and #raw.favorites > 0 and raw.favorites or defaults.favorites or {}
    for _, loc in ipairs(src_favs) do
        if #favs >= M.MAX_CITIES then break end
        local c = clean_loc(loc)
        if c then
            c.key = "fav" .. (#favs + 1)
            favs[#favs + 1] = c
        end
    end
    local def_loc = clean_loc(raw.default_location) or clean_loc(defaults.default_location)
        or favs[1] or { city = "台北", district = nil, name = "台北", lat = 25.0330, lon = 121.5654 }
    return {
        cwa_api_key = key,
        wifi_locations = wifi,
        favorites = favs,
        default_location = def_loc,
    }
end

function M.load_weather_config(defaults) return M.weather_config(load("weather_config"), defaults) end

return M
