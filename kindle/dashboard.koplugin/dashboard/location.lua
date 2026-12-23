-- dashboard/location.lua
-- 目前位置解析：優先比對 Wi-Fi SSID 記憶表（精準到區），未知 Wi-Fi 退回免費 IP 定位（ipwho.is）。
-- 解析邏輯皆為純函式，只有 current_ssid() 讀系統狀態。
local M = {}

M.IP_URL = "https://ipwho.is/"

local TW_CITY_MAP = {
    ["Taipei"] = "台北", ["Taipei City"] = "台北",
    ["New Taipei"] = "新北", ["New Taipei City"] = "新北",
    ["Taoyuan"] = "桃園", ["Taoyuan City"] = "桃園",
    ["Taichung"] = "台中", ["Taichung City"] = "台中",
    ["Tainan"] = "台南", ["Tainan City"] = "台南",
    ["Kaohsiung"] = "高雄", ["Kaohsiung City"] = "高雄",
    ["Keelung"] = "基隆", ["Hsinchu"] = "新竹", ["Miaoli"] = "苗栗",
    ["Changhua"] = "彰化", ["Nantou"] = "南投", ["Yunlin"] = "雲林",
    ["Chiayi"] = "嘉義", ["Pingtung"] = "屏東", ["Yilan"] = "宜蘭",
    ["Hualien"] = "花蓮", ["Taitung"] = "台東",
    ["Penghu"] = "澎湖", ["Kinmen"] = "金門",
}

--- 從 `wpa_cli -i wlan0 status` 輸出取出 ssid（不含換行）
function M.parse_wpa_ssid(text)
    if type(text) ~= "string" then return nil end
    for line in text:gmatch("[^\r\n]+") do
        local s = line:match("^ssid=(.+)$")
        if s and s ~= "" then return s end
    end
    return nil
end

--- 讀取目前連上的 Wi-Fi SSID（僅在 Kindle Linux 有效；失敗回傳 nil）
function M.current_ssid()
    local ok, out = pcall(function()
        local p = io.popen("/usr/bin/wpa_cli -i wlan0 status 2>/dev/null")
        if not p then return nil end
        local s = p:read("*a")
        p:close()
        return s
    end)
    if not ok then return nil end
    return M.parse_wpa_ssid(out)
end

--- 解析 ipwho.is JSON → { city, district=nil, lat, lon, country_code } 或 nil
function M.parse_ipwho(j)
    if type(j) ~= "table" or j.success == false then return nil end
    local lat, lon = tonumber(j.latitude), tonumber(j.longitude)
    if not (lat and lon) then return nil end
    local raw_city = type(j.city) == "string" and j.city ~= "" and j.city or nil
    local raw_region = type(j.region) == "string" and j.region ~= "" and j.region or nil
    local cc = type(j.country_code) == "string" and j.country_code or nil
    local city = (cc == "TW" and (TW_CITY_MAP[raw_city] or TW_CITY_MAP[raw_region]))
        or raw_city or raw_region or "目前位置"
    return {
        city = city,
        district = nil,
        name = city,
        lat = lat,
        lon = lon,
        country_code = cc,
    }
end

local function clone_loc(loc, source)
    return {
        city = loc.city or loc.name,
        district = loc.district,
        name = loc.name or (loc.district and (loc.city .. "・" .. loc.district) or loc.city),
        lat = loc.lat,
        lon = loc.lon,
        loc_source = source,
    }
end

--- 決定目前位置：
--- 1) ssid 命中 wifi_map → loc_source = "wifi"
--- 2) 否則若 ip_parsed 有效 → loc_source = "ip"
--- 3) 否則使用 fallback → loc_source = "default"
function M.resolve(ssid, wifi_map, ip_parsed, fallback)
    if type(ssid) == "string" and ssid ~= "" and type(wifi_map) == "table" then
        local hit = wifi_map[ssid]
        if type(hit) == "table" and (hit.city or hit.name) then
            return clone_loc(hit, "wifi")
        end
    end
    if type(ip_parsed) == "table" and ip_parsed.lat and ip_parsed.lon then
        return clone_loc(ip_parsed, "ip")
    end
    if type(fallback) == "table" then
        return clone_loc(fallback, "default")
    end
    return nil
end

return M
