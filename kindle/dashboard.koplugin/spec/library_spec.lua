-- spec/library_spec.lua — 書庫同步：設定覆寫、指令組成、結果解讀與訊息。
local S = require("spec.framework")
local describe, it, eq, truthy, falsy = S.describe, S.it, S.eq, S.truthy, S.falsy
local L = require("dashboard/library")

describe("library.config", function()
    it("沒有覆寫時用預設路徑", function()
        eq(L.config(nil), L.DEFAULTS)
    end)
    it("只採用已知欄位的非空字串", function()
        local c = L.config{ source = "drive:書", dest = "", extra = "x", rclone = 5 }
        eq(c.source, "drive:書")
        eq(c.dest, L.DEFAULTS.dest)
        eq(c.rclone, L.DEFAULTS.rclone)
        eq(c.extra, nil)
    end)
end)

describe("library.command", function()
    it("路徑加單引號，含單引號的路徑也安全", function()
        eq(L.quote("a b"), "'a b'")
        eq(L.quote("it's"), "'it'\\''s'")
    end)
    it("用 copy（不刪檔）、背景執行並寫入結束碼", function()
        local cmd = L.command(L.config(), "/tmp/l.log", "/tmp/l.done")
        truthy(cmd:find(" copy 'gdrive:Kindle 書庫' '/mnt/us/documents/Kindle 書庫'", 1, true))
        falsy(cmd:find(" sync ", 1, true))
        truthy(cmd:find("echo $? > '/tmp/l.done'", 1, true))
        truthy(cmd:match("&$"))
    end)
end)

describe("library.parse", function()
    local log = table.concat({
        "2026/12/20 00:14:01 NOTICE: gdrive: This remote uses rclone's shared client_id",
        "2026/12/20 00:14:30 INFO  : 書A.epub: Copied (new)",
        "2026/12/20 00:14:31 INFO  : 子資料夾/書B.pdf: Copied (replaced existing)",
        "2026/12/20 00:14:31 INFO  : There was nothing to transfer",
    }, "\n")
    it("數出新下載的書並去掉資料夾", function()
        local r = L.parse(log, "0\n")
        truthy(r.ok)
        eq(r.copied, { "書A.epub", "書B.pdf" })
    end)
    it("結束碼非 0 判定失敗", function()
        falsy(L.parse("", "1").ok)
        falsy(L.parse("", nil).ok)
    end)
end)

describe("library.message", function()
    it("沒有新書", function()
        eq(L.message{ ok = true, copied = {} }, "書庫已是最新，沒有新書")
    end)
    it("列出書名，超過 5 本只列前 5 本", function()
        local names = {}
        for i = 1, 7 do names[i] = "b" .. i end
        local m = L.message{ ok = true, copied = names }
        truthy(m:find("下載 7 本新書", 1, true))
        truthy(m:find("・b5", 1, true))
        falsy(m:find("・b6", 1, true))
        truthy(m:find("共 7 本", 1, true))
    end)
    it("失敗時提示 Wi-Fi", function()
        truthy(L.message{ ok = false, copied = {} }:find("Wi-Fi", 1, true))
    end)
end)
