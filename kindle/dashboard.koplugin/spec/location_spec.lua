local S = require("spec.framework")
local loc = require("dashboard/location")
local describe, it, eq, truthy = S.describe, S.it, S.eq, S.truthy

describe("location.parse_wpa_ssid", function()
    it("從 wpa_cli status 取出 ssid", function()
        local out = "bssid=aa:bb:cc:dd:ee:ff\nfreq=2412\nssid=HomeNet_2.4G\nid=0\nwpa_state=COMPLETED\n"
        eq(loc.parse_wpa_ssid(out), "HomeNet_2.4G")
        eq(loc.parse_wpa_ssid("wpa_state=DISCONNECTED\n"), nil)
        eq(loc.parse_wpa_ssid(nil), nil)
    end)
end)

describe("location.parse_ipwho", function()
    it("轉換台灣英文城市為繁中名稱", function()
        local p = loc.parse_ipwho({
            success = true, latitude = 25.033, longitude = 121.565,
            city = "Taipei", region = "Taipei City", country_code = "TW",
        })
        truthy(p)
        eq(p.city, "台北")
        eq(p.district, nil)
        eq(p.lat, 25.033)
    end)
    it("海外城市保留原名、失敗回傳 nil", function()
        local p = loc.parse_ipwho({
            success = true, latitude = 35.68, longitude = 139.76,
            city = "Tokyo", region = "Tokyo", country_code = "JP",
        })
        eq(p.city, "Tokyo")
        eq(loc.parse_ipwho({ success = false }), nil)
    end)
end)

describe("location.resolve", function()
    local wifi_map = {
        ["HomeWiFi"] = { city = "台北", district = "內湖區", lat = 25.0697, lon = 121.5889 },
    }
    local ip_loc = { city = "台中", district = nil, lat = 24.1477, lon = 120.6736 }
    local fallback = { city = "台北", district = "內湖區", lat = 25.0697, lon = 121.5889 }

    it("Wi-Fi SSID 命中優先（精準到區）", function()
        local r = loc.resolve("HomeWiFi", wifi_map, ip_loc, fallback)
        eq(r.loc_source, "wifi")
        eq(r.city, "台北")
        eq(r.district, "內湖區")
    end)
    it("未知 Wi-Fi 退回 IP 定位", function()
        local r = loc.resolve("HotelGuest", wifi_map, ip_loc, fallback)
        eq(r.loc_source, "ip")
        eq(r.city, "台中")
    end)
    it("IP 失敗退回預設地點", function()
        local r = loc.resolve("HotelGuest", wifi_map, nil, fallback)
        eq(r.loc_source, "default")
        eq(r.district, "內湖區")
    end)
end)

describe("location.needs_default_route", function()
    local resolv = "nameserver 198.51.100.1\n"
    it("缺少 0.0.0.0 預設路由但有 wlan0 時回傳閘道 IP", function()
        local stuck = table.concat({
            "Kernel IP routing table",
            "Destination     Gateway         Genmask         Flags Metric Ref    Use Iface",
            "16.15.161.128   198.51.100.1    255.255.255.255 UGH   0      0        0 wlan0",
            "198.51.100.0    0.0.0.0         255.255.255.0   U     0      0        0 wlan0",
        }, "\n")
        eq(loc.needs_default_route(stuck, resolv), "198.51.100.1")
    end)
    it("已有預設路由或無 wlan0 時回傳 nil", function()
        local ok_route = "0.0.0.0         198.51.100.1    0.0.0.0         UG    0      0        0 wlan0\n"
        eq(loc.needs_default_route(ok_route, resolv), nil)
        eq(loc.needs_default_route("Destination\n", resolv), nil)
    end)
end)
