--[[ One-time Google OAuth (installed-app loopback flow with PKCE), run ON THE KINDLE:
    cd /mnt/us/koreader && ./luajit plugins/dashboard.koplugin/tools/oauth_setup.lua
It reads settings/dashboard/google_client.json (downloaded from Google Cloud Console,
type "Desktop app"), prints an authorization URL, waits on 127.0.0.1:PORT for Google's
redirect (reach it from a computer with `ssh -L PORT:127.0.0.1:PORT`), exchanges the code
and stores the token in settings/dashboard/google_token.json (mode 600).
The token is never printed. Started by tools/google-auth.sh on the Mac.
]]
package.path = "common/?.lua;frontend/?.lua;" .. package.path
package.cpath = "common/?.so;common/?/?.so;libs/?.so;" .. package.cpath

local https = require("ssl.https")
local ltn12 = require("ltn12")
local socket = require("socket")
local rj = require("rapidjson")
local sha = require("ffi/sha2")

local PORT = 53690
local DIR = "settings/dashboard"
local CLIENT_FILE = DIR .. "/google_client.json"
local TOKEN_FILE = DIR .. "/google_token.json"
local SCOPES = "https://www.googleapis.com/auth/tasks https://www.googleapis.com/auth/calendar.readonly"
local REDIRECT = "http://127.0.0.1:" .. PORT

local function die(msg) io.stderr:write("ERROR: " .. msg .. "\n"); os.exit(1) end

local function read_file(p)
    local f = io.open(p, "r"); if not f then return nil end
    local s = f:read("*a"); f:close(); return s
end

local function random_b64url(nbytes)
    local f = assert(io.open("/dev/urandom", "rb"))
    local raw = f:read(nbytes); f:close()
    return (sha.bin_to_base64(raw):gsub("+", "-"):gsub("/", "_"):gsub("=", ""))
end

local function urlencode(s)
    return (tostring(s):gsub("[^%w%-%._~]", function(c) return string.format("%%%02X", c:byte()) end))
end

local function form(t)
    local parts = {}
    for k, v in pairs(t) do parts[#parts + 1] = urlencode(k) .. "=" .. urlencode(v) end
    return table.concat(parts, "&")
end

local function urldecode(s)
    return (s:gsub("+", " "):gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

-- client
local client_json = read_file(CLIENT_FILE) or die("missing " .. CLIENT_FILE)
local cj = rj.decode(client_json)
local c = cj and (cj.installed or cj.web)
if not (c and c.client_id and c.client_secret) then die("google_client.json is not a Desktop-app client") end
if cj.web then die("client type is 'Web application'; create a 'Desktop app' client instead") end

-- PKCE
local verifier = random_b64url(48)
local challenge = (sha.bin_to_base64(sha.hex_to_bin(sha.sha256(verifier))):gsub("+", "-"):gsub("/", "_"):gsub("=", ""))
local state = random_b64url(16)

local auth_url = "https://accounts.google.com/o/oauth2/v2/auth?" .. form{
    client_id = c.client_id, redirect_uri = REDIRECT, response_type = "code",
    scope = SCOPES, access_type = "offline", prompt = "consent",
    code_challenge = challenge, code_challenge_method = "S256", state = state,
}

local server = assert(socket.bind("127.0.0.1", PORT))
server:settimeout(600)
print("AUTH_URL " .. auth_url)
io.stdout:flush()

local function respond(conn, status, text)
    local body = "<!doctype html><meta charset=utf-8><title>Kindle 看板</title>"
        .. "<body style='font:20px sans-serif;margin:3em'>" .. text .. "</body>"
    conn:send("HTTP/1.1 " .. status .. "\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: "
        .. #body .. "\r\nConnection: close\r\n\r\n" .. body)
    conn:close()
end

local code
while not code do
    local conn = server:accept()
    if not conn then die("timed out waiting for Google (10 min)") end
    conn:settimeout(10)
    local line = conn:receive("*l") or ""
    repeat local h = conn:receive("*l") until not h or h == ""
    local query = line:match("^GET /%?([^ ]*)") or ""
    local params = {}
    for k, v in query:gmatch("([^&=]+)=([^&]*)") do params[urldecode(k)] = urldecode(v) end
    if params.error then
        respond(conn, "200 OK", "授權未完成：" .. params.error)
        die("authorization refused: " .. params.error)
    elseif params.code and params.state == state then
        code = params.code
        respond(conn, "200 OK", "✅ 授權完成，可以關掉這個分頁。")
    else
        respond(conn, "404 Not Found", "這不是授權回應。")
    end
end
server:close()

-- exchange code for tokens
local out = {}
local body = form{
    code = code, client_id = c.client_id, client_secret = c.client_secret,
    redirect_uri = REDIRECT, grant_type = "authorization_code", code_verifier = verifier,
}
local _, status = https.request{
    url = "https://oauth2.googleapis.com/token", method = "POST",
    headers = { ["content-type"] = "application/x-www-form-urlencoded", ["content-length"] = tostring(#body) },
    source = ltn12.source.string(body), sink = ltn12.sink.table(out),
}
local resp = rj.decode(table.concat(out)) or {}
if status ~= 200 or not resp.refresh_token then
    die("token exchange failed: HTTP " .. tostring(status) .. " " .. tostring(resp.error or ""))
end

local token = {
    refresh_token = resp.refresh_token,
    access_token = resp.access_token,
    expires_at = os.time() + (tonumber(resp.expires_in) or 3600) - 60,
    scope = resp.scope,
}
local f = assert(io.open(TOKEN_FILE .. ".tmp", "w"))
f:write(rj.encode(token)); f:close()
os.execute("chmod 600 " .. TOKEN_FILE .. ".tmp")
assert(os.rename(TOKEN_FILE .. ".tmp", TOKEN_FILE))
print("OK scopes: " .. tostring(resp.scope))
