# Google OAuth 授權流程圖（google-auth）

涵蓋檔案：`tools/google-auth.sh`、`kindle/dashboard.koplugin/tools/oauth_setup.lua`、`dashboard/google.lua`、`docs/google-auth.md`。

> 設計原則：授權必須由帳號擁有者本人操作；用戶端憑證與 OAuth Token 僅存放於 Kindle（`koreader/settings/dashboard/`，權限 `600`），Token 不經由 Mac 硬碟且永不印出。

## 1. 端對端授權與 PKCE 回呼時序圖

```mermaid
sequenceDiagram
    autonumber
    actor User as 使用者（帳號擁有者）
    participant Script as Mac：tools/google-auth.sh
    participant Browser as Mac 瀏覽器
    participant Tunnel as SSH 本機埠轉發（埠 53690）
    participant Setup as Kindle：oauth_setup.lua
    participant Google as Google 授權與 Token 端點
    participant Disk as Kindle 磁碟（settings/dashboard/）

    User->>Script: 執行 tools/google-auth.sh <用戶端 JSON 路徑>
    Script->>Disk: 透過 SSH 以 umask 077 寫入 google_client.json（權限 600）
    Script->>Setup: 透過 SCP 複製暫存檔 /tmp/oauth_setup.lua
    Script->>Tunnel: 建立 SSH 通道（轉發本機埠 53690 至 Kindle 迴路埠 53690）
    Tunnel->>Setup: 啟動 ./luajit /tmp/oauth_setup.lua

    Setup->>Disk: 讀取並驗證 google_client.json（須為 Desktop 類型）
    Setup->>Setup: 產生 PKCE verifier、S256 challenge 與隨機 state
    Setup->>Setup: 監聽 Kindle 迴路埠 53690（逾時 600 秒）
    Setup-->>Script: stdout 輸出「AUTH_URL ...」

    Script->>Browser: 攔截 AUTH_URL 並自動開啟 Google 授權頁面
    User->>Browser: 本人登入並勾選 Tasks 讀寫與 Calendar 唯讀權限
    Browser->>Google: 送出授權同意
    Google-->>Browser: 302 導回本機迴路埠 53690（附帶 code 與 state）

    Browser->>Tunnel: GET 本機迴路埠 53690（含 code 與 state）
    Tunnel->>Setup: 轉發回呼請求至 Kindle 監聽埠
    alt state 相符且取得 code
        Setup-->>Browser: 回傳 HTTP 200「授權完成，可以關掉這個分頁」
        Setup->>Setup: 關閉監聽 socket
        Setup->>Google: 由 Kindle 直接 HTTPS POST 換取 Token（附 code_verifier）
        Google-->>Setup: 回傳 access_token、refresh_token、expires_in、scope
        Setup->>Disk: 寫入 google_token.json.tmp → chmod 600 → 原子更名為 google_token.json
        Setup-->>Script: 僅印出「OK scopes: ...」（不印出任何金鑰或 Token）
    else 使用者拒絕（params.error）或 state 不符或 10 分鐘逾時
        Setup-->>Browser: 回傳失敗提示或 HTTP 404
        Setup-->>Script: 輸出錯誤訊息並以非零結束碼中止
    end

    Tunnel->>Setup: 結束後自動移除 /tmp/oauth_setup.lua
```

## 2. 錯誤分支與憑證存留邊界

```mermaid
flowchart TD
    S["啟動 oauth_setup.lua"] --> C1{"google_client.json 存在且為 Desktop 用戶端？"}
    C1 -- 否（缺檔或誤選 Web 類型） --> E1["stderr 報錯並 exit 1"]
    C1 -- 是 --> B["監聽迴路埠 53690（最長 600 秒）"]
    B --> W{"收到回呼請求？"}
    W -- 逾時 10 分鐘 --> E2["報錯 timed out 並 exit 1"]
    W -- 收到 params.error --> E3["回應「授權未完成」並 exit 1"]
    W -- 缺 code 或 state 不符 --> W404["回應 HTTP 404 並繼續等待"]
    W404 --> W
    W -- code 有效且 state 相符 --> EX["Kindle 直接以 PKCE code_verifier 換 Token"]
    EX --> OK{"HTTP 200 且含 refresh_token？"}
    OK -- 否 --> E4["報錯 token exchange failed 並 exit 1"]
    OK -- 是 --> SAVE["原子寫入 google_token.json（權限 600）"]
    SAVE --> CLEAN["刪除 /tmp/oauth_setup.lua；Mac 端不留 Token"]
```
