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

-- 模擬 Wi-Fi 已連線但上不了網：rclone 查不到 Google 的網域，重試後放棄（自編的 rclone 輸出格式）。
describe("library 上不了網（模擬 rclone 輸出）", function()
    local NO_DNS = 'dial tcp: lookup www.googleapis.com: no such host'
    local offline = table.concat({
        "2026/12/20 03:00:01 NOTICE: gdrive: This remote uses rclone's shared client_id",
        "2026/12/20 03:00:01 ERROR : : error reading source root directory: couldn't list directory: Get \"https://www.googleapis.com/drive/v3/files\": " .. NO_DNS,
        "2026/12/20 03:00:01 ERROR : Attempt 1/3 failed with 1 errors and: " .. NO_DNS,
        "2026/12/20 03:00:02 ERROR : Attempt 2/3 failed with 1 errors and: " .. NO_DNS,
        "2026/12/20 03:00:03 ERROR : Attempt 3/3 failed with 1 errors and: " .. NO_DNS,
        "2026/12/20 03:00:03 Failed to copy: " .. NO_DNS,
    }, "\n")
    it("一本都沒下載：判定失敗並提示確認 Wi-Fi", function()
        local r = L.parse(offline, "1\n") -- done 檔內容是 rclone 的結束碼加換行
        falsy(r.ok)
        eq(r.copied, {})
        eq(L.message(r), "書庫同步失敗：請確認 Wi-Fi 已連線")
    end)
    it("下載到一半斷線：失敗訊息附上已下載本數", function()
        local partial = "2026/12/20 03:00:01 INFO  : 書A.epub: Copied (new)\n"
            .. "2026/12/20 03:00:09 ERROR : 書B.pdf: Failed to copy: " .. NO_DNS .. "\n"
            .. "2026/12/20 03:00:09 Failed to copy: " .. NO_DNS
        local r = L.parse(partial, "1\n")
        falsy(r.ok)
        eq(r.copied, { "書A.epub" })
        eq(L.message(r), "書庫同步失敗：請確認 Wi-Fi 已連線（已下載 1 本）")
    end)
end)
