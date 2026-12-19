--[[ Generate docs/data-examples.md: what each shared module returns, produced by running the
real modules on made-up data (no network, no personal data).
usage (repo root):  luajit tools/data-examples.lua > docs/data-examples.md
CI checks that the committed file matches this output.
]]
local root = (arg and arg[0] or ""):match("^(.*)/tools/[^/]+$") or "."
local plugin = root .. "/kindle/dashboard.koplugin"
package.path = plugin .. "/?.lua;" .. package.path
_G.__SPEC_ROOT = plugin
require("spec.koreader_stub").install()

local H = require("spec.helpers")
local json = require("spec.json")
local util = require("dashboard/util")
local weather = require("dashboard/weather")
local calendar = require("dashboard/calendar")
local ics = require("dashboard/ics")
local agenda = require("dashboard/agenda")
local tasks = require("dashboard/tasks")
local settings = require("dashboard/settings")
local library = require("dashboard/library")

-- ------------------------------------------------------------------ printer
local function is_array(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n == #t
end

local function keys_sorted(t)
    local ks = {}
    for k in pairs(t) do ks[#ks + 1] = k end
    table.sort(ks, function(a, b) return tostring(a) < tostring(b) end)
    return ks
end

local function key_str(k)
    if type(k) == "string" and k:match("^[%a_][%w_]*$") then return k end
    return "[" .. (type(k) == "string" and string.format("%q", k) or tostring(k)) .. "]"
end

-- max_items: arrays longer than this show the first items and a count
local function dump(v, indent, max_items)
    indent = indent or ""
    if type(v) == "string" then return string.format("%q", v) end
    if type(v) ~= "table" then return tostring(v) end
    if next(v) == nil then return "{}" end
    local inner = indent .. "  "
    local parts = {}
    if is_array(v) then
        local shown = math.min(#v, max_items or #v)
        local flat = true
        for i = 1, shown do if type(v[i]) == "table" then flat = false end end
        for i = 1, shown do parts[#parts + 1] = dump(v[i], inner, max_items) end
        if #v > shown then parts[#parts + 1] = string.format("-- …共 %d 筆", #v) end
        if flat then return "{ " .. table.concat(parts, ", ") .. " }" end
        return "{\n" .. inner .. table.concat(parts, ",\n" .. inner) .. "\n" .. indent .. "}"
    end
    for _, k in ipairs(keys_sorted(v)) do
        parts[#parts + 1] = key_str(k) .. " = " .. dump(v[k], inner, max_items)
    end
    local one = "{ " .. table.concat(parts, ", ") .. " }"
    if #one <= 100 and not one:find("\n") then return one end
    return "{\n" .. inner .. table.concat(parts, ",\n" .. inner) .. "\n" .. indent .. "}"
end

local out = {}
local function p(s) out[#out + 1] = s or "" end
local function code(v, max_items)
    p("```lua"); p(dump(v, "", max_items)); p("```"); p()
end

-- ------------------------------------------------------------------ document
p("# 資料範例")
p()
p("每個共用模組實際回傳的資料長什麼樣子，可以照著設計自己的畫面。")
p("本檔由 `luajit tools/data-examples.lua > docs/data-examples.md` 產生，用的都是自編資料；CI 會檢查本檔與程式一致，請不要手動修改。")
p()
p("時間一律是台灣時間；日期是 `\"YYYY-MM-DD\"` 字串，時刻是 `\"HH:MM\"`。")
p()

-- weather
p("## 天氣（`dashboard/weather.lua`，Open-Meteo）")
p()
p("`weather.parse(Open-Meteo 回應)`：目前天氣、三天預報、72 小時逐時降雨機率（以下逐時資料只列前 3 筆）。")
p()
local wx = weather.parse(H.om{ date = "2026-12-21", temp = 18, code = 61, is_day = 1,
    days = { { hi = 21, lo = 15, pop = 80, code = 63 }, { hi = 16, lo = 12, pop = 40, code = 3 },
             { hi = 19, lo = 13, pop = 10, code = 2 } } })
code(wx, 3)
p("其他工具：`weather.desc(63)` → `" .. weather.desc(63) .. "`、`weather.is_rain(63)` → `" .. tostring(weather.is_rain(63))
  .. "`、`weather.find_day(wx, \"2026-12-22\")` → 那天的預報、`weather.hours_between(wx, \"2026-12-21T12:00\", \"2026-12-21T18:00\")` → 那段時間的逐時資料。")
p()

-- calendar
p("## 台灣假日與月曆（`dashboard/calendar.lua`）")
p()
p("`calendar.parse_tw(年度 JSON)`：以日期為鍵，每天都有一筆；`holiday=true` 是放假日（含週末），國定假日另有 `name`，週末卻是 `holiday=false` 就是補班日。以下只列 12 月的國定假日與補班日：")
p()
local hol = calendar.parse_tw(json.read_file(plugin .. "/spec/fixtures/tw-calendar-2026.json"))
local dec = {}
for k, v in pairs(hol) do
    local y, m, d = k:match("^(%d+)-(%d+)-(%d+)$")
    local wd = util.weekday(tonumber(y), tonumber(m), tonumber(d))
    local weekend = wd == 0 or wd == 6
    if k:sub(1, 7) == "2026-12" and (v.name or (weekend and not v.holiday)) then dec[k] = v end
end
code(dec)
p("`calendar.month_grid(2026, 12, \"2026-12-21\", 假日)`：6 列 × 7 格（週日起算），以下是第 4 列：")
p()
code(calendar.month_grid(2026, 12, "2026-12-21", hol)[4])

-- ics
p("## 發布的行事曆（`dashboard/ics.lua`，Outlook／iCalendar `.ics`）")
p()
p("`ics.expand(ics.parse(文字), \"2026-12-19\", \"2026-12-22\")`：週期、例外、取消都已展開成每天的行程。")
p()
local f = assert(io.open(plugin .. "/spec/fixtures/sample.ics", "r"))
local inst = ics.expand(ics.parse(f:read("*a")), "2026-12-19", "2026-12-22")
f:close()
code(inst, 6)

-- agenda
p("## Google 日曆（`dashboard/agenda.lua`）")
p()
p("`agenda.normalize(Google events.list 的 items)`：轉成與 ics 相同的行程格式，跨日事件拆成每天一筆，取消的標 `cancelled`。")
p()
local g = agenda.normalize({
    { summary = "牙醫", start = { dateTime = "2026-12-21T14:00:00+08:00" }, ["end"] = { dateTime = "2026-12-21T15:00:00+08:00" }, _calendar = "家庭" },
    { summary = "冬至", start = { date = "2026-12-21" }, ["end"] = { date = "2026-12-22" }, _calendar = "家庭" },
    { summary = "露營", start = { dateTime = "2026-12-24T15:00:00+08:00" }, ["end"] = { dateTime = "2026-12-25T11:00:00+08:00" }, _calendar = "家庭" },
    { summary = "取消的聚餐", status = "cancelled", start = { dateTime = "2026-12-22T19:00:00+08:00" }, ["end"] = { dateTime = "2026-12-22T21:00:00+08:00" } },
})
code(g)
p("`agenda.for_date(行程, \"2026-12-21\")` 取出某天（略過取消）的行程，每筆包成 `{ src = 行程, idx = 原順序 }`。")
p()

-- tasks
p("## Google Tasks（`dashboard/tasks.lua`）")
p()
p("`tasks.sorted(tasks.list 的 items)`：略過已完成、刪除、隱藏的項目，子工作緊接在母工作後面（`child = true`）。以下只列每列的標題、到期日與層級：")
p()
local rows = tasks.sorted({
    { id = "b", title = "寫週報", position = "002", due = "2026-12-24T00:00:00.000Z" },
    { id = "b1", title = "整理數字", position = "001", parent = "b" },
    { id = "a", title = "買牛奶", position = "001" },
    { id = "c", title = "已完成的事", position = "003", status = "completed" },
})
local brief = {}
for i, r in ipairs(rows) do brief[i] = { title = r.item.title, due = tasks.due_date(r.item.due), child = r.child } end
code(brief)

-- settings
p("## 裝置設定（`dashboard/settings.lua`）")
p()
p("Kindle 上 `koreader/settings/dashboard/cities.json` 與 `sources.json` 讀進來、驗證後的結果。沒有設定檔時：")
p()
code({ cities = settings.cities(nil), sources = settings.sources(nil) })

-- caches
p("## 快取檔（`koreader/settings/dashboard/`）")
p()
p("背景抓取（`fetcher.refresh_all`、`panel_fetch.run`）把資料寫成 JSON，畫面從這裡讀。結構：")
p()
p("| 檔案 | 內容 |")
p("|---|---|")
p("| `weather.json` | `{ wx = { c1 = weather.parse 的結果, c2 = … }, last_success = epoch 秒 }` |")
p("| `holidays.json` | `{ years = { [\"2026\"] = calendar.parse_tw 的結果 } }` |")
p("| `events.json` | `{ work = ics 展開後的行程, personal = Google events.list 的 items, from, to, at }` |")
p("| `tasks.json` | `{ lists = { {id, title} }, items = { [清單 id] = Google tasks.list 的 items }, at }` |")
p("| `panel_status.json` | `{ ok_at = 最後成功 epoch, errors = { \"ics: …\" }, google = \"not_authorized\"? }` |")
p()

-- library
p("## 書庫同步（`dashboard/library.lua`）")
p()
p("`library.parse(rclone 紀錄, 結束碼)`：")
p()
local r = library.parse("2026/12/20 00:14:30 INFO  : 書A.epub: Copied (new)\n", "0")
code(r)
p("`library.message(結果)` 產生的通知文字：")
p()
p("```")
p(library.message(r))
p("```")
p()

io.write(table.concat(out, "\n"))
