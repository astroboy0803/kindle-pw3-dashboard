--[[ sample/app.lua — the sample screen: plain text, one page, landscape.
It shows that every data source works; replace it with your own screen by adding
custom/app.lua (same interface: new{on_exit_request}, start(), stop()).

Timers: clock every minute; data every hour on the hour (background subprocess) and
after a tap; the device does not auto-sleep while open (power button still works).
]]
local Device = require("device")
local Event = require("ui/event")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local Screen = Device.screen
local D = require("dashboard/ui_draw")
local background = require("dashboard/background")
local settings = require("dashboard/settings")
local store = require("dashboard/store")
local summary = require("sample/summary")

-- ------------------------------------------------------------------ widget
local View = InputContainer:extend{ data = nil, on_tap = nil, on_hold = nil, on_suspend = nil, on_resume = nil }

function View:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    self.ges_events = {
        Tap = { GestureRange:new{ ges = "tap", range = self.dimen } },
        Hold = { GestureRange:new{ ges = "hold", range = self.dimen } },
    }
end
function View:onTap() if self.on_tap then self.on_tap() end return true end
function View:onHold() if self.on_hold then self.on_hold() end return true end
function View:onSuspend() if self.on_suspend then self.on_suspend() end end
function View:onResume() if self.on_resume then self.on_resume() end end
function View:onCloseWidget() D.free() end

local PAD, LINE = 48, 50

local function section(bb, title, x, y, w)
    D.text(bb, title, "black", 34, x, y, w, 48, "left")
    D.rect(bb, x, y + 54, w, 3, D.BLACK)
    return y + 72
end

function View:paintTo(bb, x, y)
    local W, H = self.dimen.w, self.dimen.h
    bb:paintRect(x, y, W, H, D.WHITE)
    local d = self.data
    if not d then return end
    -- clock and date
    D.text(bb, d.clock, "black", 150, PAD, 24, 520, 170, "left")
    D.text(bb, d.date, "bold", 40, PAD, 196, 520, 56, "left")
    -- weather (right of the clock)
    local wy = 60
    for _, line in ipairs(d.weather) do
        D.text(bb, line, "bold", 34, 600, wy, W - 600 - PAD, 56, "left")
        wy = wy + 72
    end
    -- events (left) and tasks (right)
    local col = (W - 3 * PAD) / 2
    local ey = section(bb, "今天的行程", PAD, 290, col)
    for _, line in ipairs(d.events) do
        D.text(bb, line, "bold", 30, PAD, ey, col, 46, "left")
        ey = ey + LINE
    end
    local tx = PAD * 2 + col
    local ty = section(bb, d.tasks_title, tx, 290, col)
    for _, r in ipairs(d.tasks) do
        local indent = r.child and 40 or 0
        D.text(bb, (r.child and "└ " or "・") .. r.text, "bold", 30, tx + indent, ty, col - indent, 46, "left",
               r.child and D.GRAY_5 or D.BLACK)
        ty = ty + LINE
    end
    -- footer
    D.rect(bb, PAD, H - 80, W - 2 * PAD, 2, D.GRAY_9)
    D.text(bb, d.footer, "bold", 26, PAD, H - 70, W - 2 * PAD, 50, "left", D.GRAY_5)
end

-- ------------------------------------------------------------------ app
local App = {}
App.__index = App

function App:new(o)
    return setmetatable(o or {}, self)
end

function App:load()
    local ok, data = pcall(function()
        local cache = require("dashboard/fetcher").load_cache()
        return summary.build{
            now = os.time(), cities = settings.load_cities(), sources = settings.load_sources(),
            wx = cache.wx, last_success = cache.last_success,
            events = store.load("events"), tasks = store.load("tasks"),
        }
    end)
    if not ok then logger.warn("dashboard sample: build failed:", data) return end
    self.view.data = data
end

function App:repaint(mode)
    if not self.view then return end
    self:load()
    UIManager:setDirty(self.view, mode or "ui")
end

function App:fetch()
    local cities = settings.load_cities()
    background.run(function()
        local now = os.time()
        pcall(function() require("dashboard/fetcher").refresh_all(cities, os.date("*t", now)) end)
        pcall(function() require("dashboard/panel_fetch").run(now) end)
    end, function() self:repaint("partial") end)
end

function App:start()
    self.view = View:new{
        on_tap = function() self:fetch() end,
        on_hold = function() if self.on_exit_request then self.on_exit_request() end end,
        on_suspend = function() UIManager:unschedule(self.tick_fn) end,
        on_resume = function() self:repaint("full"); self:scheduleMinute() end,
    }
    self:load()
    UIManager:show(self.view, "full")
    self.tick_fn = function() self:onMinute() end
    self:scheduleMinute()
    UIManager:scheduleIn(2, function() self:fetch() end)
end

function App:scheduleMinute()
    UIManager:unschedule(self.tick_fn)
    UIManager:scheduleIn(60 - tonumber(os.date("%S")) + 0.2, self.tick_fn)
end

function App:onMinute()
    -- keep the screen on without blocking the power button
    pcall(function() Device.powerd:resetT1Timeout() end)
    UIManager:broadcastEvent(Event:new("InputEvent"))
    if tonumber(os.date("%M")) == 0 then
        self:fetch()
        self:repaint("full")
    else
        self:repaint("ui")
    end
    self:scheduleMinute()
end

function App:stop()
    UIManager:unschedule(self.tick_fn)
    background.cancel()
    if self.view then UIManager:close(self.view) end
    self.view = nil
end

return App
