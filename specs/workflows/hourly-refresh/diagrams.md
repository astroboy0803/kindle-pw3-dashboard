# 每小時與手動背景抓取流程圖（hourly-refresh）

涵蓋模組：`dashboard/background.lua`、`dashboard/fetcher.lua`、`dashboard/panel_fetch.lua`、`dashboard/google.lua`、`dashboard/store.lua`。

本流程只描述「資料怎麼在背景抓取並寫進快取」。何時觸發、抓取期間畫面顯示什麼、完成後怎麼重畫，由畫面決定；範例畫面 `sample/app.lua` 的做法是：開啟後 2 秒、每小時整點、使用者點擊時各觸發一次。

## 1. 觸發與去重

```mermaid
flowchart TD
    C["畫面呼叫 background.run(工作函式, on_done)"] --> BUSY{"已有子行程執行中？"}
    BUSY -- 是 --> SKIP["回傳 false，不另外 fork；呼叫端自行決定稍後再試"]
    BUSY -- 否 --> FORK["fork 背景子行程，回傳 true"]
    FORK --> POLL["UI 行程每秒輪詢子行程（最長 180 秒）"]
```

## 2. 子行程抓取與寫快取時序圖

```mermaid
sequenceDiagram
    autonumber
    participant UI as 畫面（UI 主行程）
    participant BG as background.lua（子行程管理）
    participant Child as 背景子行程（不碰 UI）
    participant Fetch as fetcher.lua（天氣／假日）
    participant Panel as panel_fetch.lua（待辦／行程）
    participant Cache as 本機快取（settings/dashboard/）

    UI->>BG: background.run(工作函式, on_done)
    BG->>Child: ffiutil.runInSubProcess() 建立子行程
    BG-->>UI: 回傳 true

    par UI 維持可操作並每秒輪詢
        loop 每 1 秒檢查
            BG->>Child: isSubProcessDone(pid)
        end
    and 背景子行程依序抓取並落盤
        opt 呼叫端有要先寫回的動作（例如完成待辦）
            Child->>Child: pcall(google.complete_task) 送出 PATCH
        end
        Child->>Fetch: refresh_all(城市清單, 目前時間)
        alt 裝置在線（NetworkMgr:isOnline）
            Fetch->>Cache: 抓每個城市的天氣寫入 weather.json（全成功才更新 last_success）
            Fetch->>Cache: 補抓缺漏年份的台灣假日寫入 holidays.json
        else 裝置離線
            Fetch-->>Child: 保留既有快取、不顯示錯誤對話框
        end

        Child->>Panel: run(目前時間，範圍今天～今天+30天)
        alt Google 已授權（token 與 client 存在）
            Panel->>Cache: 抓所有清單與未完成待辦寫入 tasks.json
            Panel->>Cache: 抓 sources.json 指定的 Google 日曆寫入 events.personal
        else Google 尚未授權
            Panel->>Panel: 標記 status.google = not_authorized
        end
        opt sources.json 已設定 ics 網址
            Panel->>Cache: 下載並展開週期事件寫入 events.work
        end
        Panel->>Cache: 寫入 events.json 與 panel_status.json（全無錯誤才更新 ok_at；否則保留前次並記 errors）
    end

    alt 子行程正常結束
        Child-->>BG: 行程結束
        BG->>UI: 呼叫 on_done(true)
    else 超過 180 秒逾時
        BG->>Child: terminateSubProcess(pid) 強制終止
        BG->>UI: 呼叫 on_done(false)
    end

    UI->>Cache: 重新讀取快取（fetcher.load_cache()、store.load(...)）
```

## 3. 設計要點與邊界

- **UI 不凍結**：所有 HTTPS 請求都在 `ffiutil.runInSubProcess` 子行程執行；子行程只讀寫 `settings/dashboard/` 下的快取檔，不直接操作 KOReader 畫面。PW3 每次連網會卡住 1–3 秒，所以不在 UI 行程連網。
- **快取保底**：離線或單一來源失敗時保留上次成功的快取；天氣全成功才推進 `last_success`，面板全無錯誤才推進 `panel_status.ok_at`，畫面可以據此判斷資料是否過期。
- **防重入與逾時**：同時只允許一個背景子行程；逾時 180 秒自動終止並呼叫 `on_done(false)`，呼叫端不會卡在「更新中」。
