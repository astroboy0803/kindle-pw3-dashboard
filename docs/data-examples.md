# 資料範例

每個共用模組實際回傳的資料長什麼樣子，可以照著設計自己的畫面。
本檔由 `luajit tools/data-examples.lua > docs/data-examples.md` 產生，用的都是自編資料；CI 會檢查本檔與程式一致，請不要手動修改。

時間一律是台灣時間；日期是 `"YYYY-MM-DD"` 字串，時刻是 `"HH:MM"`。

## 天氣（`dashboard/weather.lua`，Open-Meteo）

`weather.parse(Open-Meteo 回應)`：目前天氣、三天預報、72 小時逐時降雨機率（以下逐時資料只列前 3 筆）。

```lua
{
  code = 61,
  days = {
    { code = 63, date = "2026-12-21", hi = 21, lo = 15, pop = 80 },
    { code = 3, date = "2026-12-22", hi = 16, lo = 12, pop = 40 },
    { code = 2, date = "2026-12-23", hi = 19, lo = 13, pop = 10 }
  },
  hourly = {
    { code = 1, pop = 0, time = "2026-12-21T00:00" },
    { code = 1, pop = 0, time = "2026-12-21T01:00" },
    { code = 1, pop = 0, time = "2026-12-21T02:00" },
    -- …共 72 筆
  },
  is_day = true,
  temp = 18,
  time = "2026-12-21T12:00"
}
```

其他工具：`weather.desc(63)` → `雨`、`weather.is_rain(63)` → `true`、`weather.find_day(wx, "2026-12-22")` → 那天的預報、`weather.hours_between(wx, "2026-12-21T12:00", "2026-12-21T18:00")` → 那段時間的逐時資料。

## 台灣假日與月曆（`dashboard/calendar.lua`）

`calendar.parse_tw(年度 JSON)`：以日期為鍵，每天都有一筆；`holiday=true` 是放假日（含週末），國定假日另有 `name`，週末卻是 `holiday=false` 就是補班日。以下只列 12 月的國定假日與補班日：

```lua
{ ["2026-12-25"] = { holiday = true, name = "行憲紀念日" } }
```

`calendar.month_grid(2026, 12, "2026-12-21", 假日)`：6 列 × 7 格（週日起算），以下是第 4 列：

```lua
{
  { date = "2026-12-20", day = 20, kind = "weekend", makeup = false, today = false },
  { date = "2026-12-21", day = 21, kind = "workday", makeup = false, today = true },
  { date = "2026-12-22", day = 22, kind = "workday", makeup = false, today = false },
  { date = "2026-12-23", day = 23, kind = "workday", makeup = false, today = false },
  { date = "2026-12-24", day = 24, kind = "workday", makeup = false, today = false },
  {
    date = "2026-12-25",
    day = 25,
    kind = "national",
    makeup = false,
    name = "行憲紀念日",
    today = false
  },
  { date = "2026-12-26", day = 26, kind = "weekend", makeup = false, today = false }
}
```

## 發布的行事曆（`dashboard/ics.lua`，Outlook／iCalendar `.ics`）

`ics.expand(ics.parse(文字), "2026-12-19", "2026-12-22")`：週期、例外、取消都已展開成每天的行程。

```lua
{
  {
    all_day = false,
    cancelled = true,
    date = "2026-12-19",
    finish = "09:00",
    start = "08:00",
    title = "Canceled: 原標題",
    uid = "status"
  },
  {
    all_day = false,
    cancelled = false,
    date = "2026-12-19",
    finish = "11:00",
    start = "10:00",
    title = "折行會議,假資料",
    uid = "daily"
  },
  {
    all_day = false,
    cancelled = false,
    date = "2026-12-19",
    finish = "14:00",
    start = "13:00",
    title = "原會議",
    uid = "override"
  },
  {
    all_day = false,
    cancelled = false,
    date = "2026-12-19",
    finish = "24:00",
    start = "23:00",
    title = "跨日",
    uid = "span"
  },
  { all_day = true, cancelled = false, date = "2026-12-20", title = "跨日", uid = "span" },
  { all_day = true, cancelled = false, date = "2026-12-21", title = "跨日", uid = "span" },
  -- …共 9 筆
}
```

## Google 日曆（`dashboard/agenda.lua`）

`agenda.normalize(Google events.list 的 items)`：轉成與 ics 相同的行程格式，跨日事件拆成每天一筆，取消的標 `cancelled`。

```lua
{
  { all_day = true, calendar = "家庭", date = "2026-12-21", title = "冬至" },
  {
    all_day = false,
    calendar = "家庭",
    date = "2026-12-21",
    finish = "15:00",
    start = "14:00",
    title = "牙醫"
  },
  {
    all_day = false,
    cancelled = true,
    date = "2026-12-22",
    finish = "21:00",
    start = "19:00",
    title = "取消的聚餐"
  },
  {
    all_day = false,
    calendar = "家庭",
    date = "2026-12-24",
    finish = "24:00",
    start = "15:00",
    title = "露營"
  },
  { all_day = true, calendar = "家庭", date = "2026-12-25", title = "露營" }
}
```

`agenda.for_date(行程, "2026-12-21")` 取出某天（略過取消）的行程，每筆包成 `{ src = 行程, idx = 原順序 }`。

## Google Tasks（`dashboard/tasks.lua`）

`tasks.sorted(tasks.list 的 items)`：略過已完成、刪除、隱藏的項目，子工作緊接在母工作後面（`child = true`）。以下只列每列的標題、到期日與層級：

```lua
{
  { child = false, title = "買牛奶" },
  { child = false, due = "2026-12-24", title = "寫週報" },
  { child = true, title = "整理數字" }
}
```

## 裝置設定（`dashboard/settings.lua`）

Kindle 上 `koreader/settings/dashboard/cities.json` 與 `sources.json` 讀進來、驗證後的結果。沒有設定檔時：

```lua
{
  cities = {
    { key = "c1", lat = 25.033, lon = 121.5654, name = "台北", pill = "solid" }
  },
  sources = { google_calendars = {}, google_title = "個人", ics_title = "工作" }
}
```

## 快取檔（`koreader/settings/dashboard/`）

背景抓取（`fetcher.refresh_all`、`panel_fetch.run`）把資料寫成 JSON，畫面從這裡讀。結構：

| 檔案 | 內容 |
|---|---|
| `weather.json` | `{ wx = { c1 = weather.parse 的結果, c2 = … }, last_success = epoch 秒 }` |
| `holidays.json` | `{ years = { ["2026"] = calendar.parse_tw 的結果 } }` |
| `events.json` | `{ work = ics 展開後的行程, personal = Google events.list 的 items, from, to, at }` |
| `tasks.json` | `{ lists = { {id, title} }, items = { [清單 id] = Google tasks.list 的 items }, at }` |
| `panel_status.json` | `{ ok_at = 最後成功 epoch, errors = { "ics: …" }, google = "not_authorized"? }` |

## 書庫同步（`dashboard/library.lua`）

`library.parse(rclone 紀錄, 結束碼)`：

```lua
{ copied = { "書A.epub" }, ok = true }
```

`library.message(結果)` 產生的通知文字：

```
下載 1 本新書：
・書A.epub
```
