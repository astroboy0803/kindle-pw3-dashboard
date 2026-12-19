-- spec/koreader_stub.lua — 讓需要 KOReader 的模組能在 Mac 上載入的最小替身。
-- 只提供被測函式用得到的部分；畫面、網路與裝置行為一律改由實機驗證。
local S = {}

local function noop() end
local function stub_table() return setmetatable({}, { __index = function() return noop end }) end

S.settings_dir = os.getenv("TMPDIR") and (os.getenv("TMPDIR") .. "/dashboard-spec") or "/tmp/dashboard-spec"

function S.install()
    package.loaded["device"] = {
        screen = { scaleBySize = function(_, n) return n end, getWidth = function() return 1448 end,
                   getHeight = function() return 1072 end },
        powerd = { getCapacity = function() return 80 end, resetT1Timeout = noop },
        getPowerDevice = function(self) return self.powerd end,
        isKindle = function() return false end,
    }
    package.loaded["datastorage"] = { getSettingsDir = function() return S.settings_dir end }
    package.loaded["logger"] = { warn = noop, info = noop, dbg = noop, err = noop }
    package.loaded["ffi/blitbuffer"] = { COLOR_BLACK = 0, COLOR_WHITE = 15, COLOR_LIGHT_GRAY = 12,
                                         COLOR_GRAY_9 = 9, COLOR_GRAY_4 = 4 }
    package.loaded["ui/font"] = stub_table()
    package.loaded["ui/widget/textwidget"] = stub_table()
    package.loaded["ui/widget/imagewidget"] = stub_table()
    os.execute("mkdir -p '" .. S.settings_dir .. "/dashboard'")
end

return S
