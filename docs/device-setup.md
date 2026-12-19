# 裝置設定指南（Kindle Paperwhite 3）

說明如何準備一台可供看板外掛使用的 Kindle，以及完整復原步驟。

> **作者驗證過的組合**：Kindle Paperwhite 3（第 7 代，2015，Wi-Fi，平台 Wario／板 Muscat）、韌體 **5.16.2.1.1**、越獄工具 **WinterBreak2**、**KOReader**（`kindlepw2` 版）。其他型號或韌體版本未測試，請依實際機型調整並自行評估越獄風險。

Kindle 的 USB 為大量儲存模式（macOS 通常掛載為 `/Volumes/Kindle`，Kindle 端路徑為 `/mnt/us`）。

## 1. 越獄（以 WinterBreak2 為例）

可先到 [kindlemodding.org Jailbreak Wizard](https://kindlemodding.org/jailbreak-wizard.html) 依機型與韌體確認適合的越獄方法。對 PW3 + 5.16.2.1.1 而言，WinterBreak2 免註冊且不清空資料（Shadow 只支援 MTP 新機型，LanguageBreak 會清空裝置）。

1. 全程保持飛航模式；確認 Kindle 根目錄沒有 `update*.bin`。
2. 從 [Winterbreak2 releases](https://github.com/KindleModding/Winterbreak2/releases) 下載 `wb2.zip`，解壓 `winterbreak2/` 到 Kindle 根目錄（macOS 建議執行 `dot_clean -m /Volumes/Kindle` 清除 `._` 檔）。
3. 暫時填滿剩餘空間（例如留約 70 MB）以防越獄途中觸發 OTA，可用 `fill_disk/` 放入大檔（`dd if=/dev/zero`）。
4. 拔掉 USB、連上 Wi-Fi，用 Kindle 內建的 **Web Browser** 開啟 WinterBreak2 說明頁面的啟動網址並依指示執行 Jailbreak（流程會下載並執行 `kindlemodding.org` 的 `jb.sh`）。
5. 書庫出現 `JAILBROKEN` 即成功。完成後可刪除 `fill_disk/` 與 `winterbreak2/`。

> ⚠️ **不要**再疊裝舊版 universal hotfix 或 renameotabin：維護者明確警告會與現代 `jb.sh` 堆疊衝突（見 WinterBreak issue #63）。

## 2. 驗證 OTA 已被擋

- 確認 `/usr/bin/otaupd`、`/usr/bin/otav3` 已被改名為 `.bck`，且 `status otaupd`、`status otav3`、`status ota-update` 皆為 `stop/waiting`。
- 確認根目錄沒有待安裝的更新檔。

## 3. 越獄後的常用工具位置

- KMC：`/var/local/kmc/`（`bin -> kindlepw2/bin`），包含 `fbink`、`fbdepth`、`kpm`、`su`、`sh_integration_launcher`。
- FBInk 另位於 `/mnt/us/libkh/bin/fbink`。
- 放在書庫（`/mnt/us/documents/`）的 `.sh` 腳本可直接點擊以 root 執行，輸出會透過 `fbink` 顯示在螢幕上方。
- 若搜尋列 `;kpm` 未接上，可改用 `.sh` 呼叫 `/var/local/kmc/bin/kpm`。

## 4. 安裝 KOReader

透過 KMC 的 `kpm` 安裝（PW3 韌體 `< 5.16.3` 應使用 `kindlepw2` 版本，不可用 `kindlehf`）：

```sh
/var/local/kmc/bin/kpm update
/var/local/kmc/bin/kpm install koreader
```

## 5. SSH

使用 KOReader 內附的 `dropbear` 獨立啟動 SSH（只允許金鑰登入，port 2222）：

1. 在電腦上產生一組專用金鑰（私鑰只留在自己電腦，不得放進 repo）：
   ```sh
   ssh-keygen -t ed25519 -f ~/.ssh/<kindle_key>
   ```
2. 把公鑰（`<kindle_key>.pub` 的內容）寫入 Kindle 的 `/mnt/us/koreader/settings/SSH/authorized_keys`。
3. 手動啟動指令（`-s` 代表停用密碼登入）：
   ```sh
   cd /mnt/us/koreader && ./dropbear -E -R -s -p 2222 -P /tmp/dropbear_koreader.pid
   ```
4. **開機自動啟動**：將 [`kindle/system/kindle_ssh.conf`](../kindle/system/kindle_ssh.conf) 放到 `/etc/upstart/`（需先執行 `mntroot rw`，放完後執行 `mntroot ro`）。
   - 此 upstart 設定只有 `pre-start script` 而無 `exec`，`dropbear` 自行 fork 至背景，因此停止 framework 時不會順帶停掉 SSH。若要手動停止，執行 `kill $(cat /tmp/dropbear_koreader.pid)`。
5. **防火牆永久規則**：Kindle 連上 Wi-Fi 時會執行 `iptables-restore < /etc/sysconfig/iptables` 覆蓋臨時規則。先備份原檔為 `/etc/sysconfig/iptables.orig`，再將下面這行加入 `/etc/sysconfig/iptables`（放在 `# Loopback` 段之前）：
   ```
   -A INPUT -i wlan0 -p tcp -m tcp --dport 2222 -j ACCEPT
   ```
   原廠規則已包含 `RELATED,ESTABLISHED` 與 `OUTPUT ACCEPT`，只需增加這一條即可。
6. **測試連線**：
   ```sh
   ssh -i ~/.ssh/<kindle_key> -p 2222 root@<KINDLE_IP>
   ```
7. **備用手動開關**：可將 [`kindle/documents/ssh_on.sh`](../kindle/documents/ssh_on.sh) 複製到 Kindle 的 `/mnt/us/documents/`，從書庫點擊啟動；結果會寫入 `/mnt/us/ssh_log.txt` 並於螢幕上方顯示 IP。

注意事項：
- Kindle 防火牆會擋 ICMP，**ping 不通不代表離線**。
- 接上 USB 進入大量儲存模式時，SSH 會中斷；螢幕休眠時 Wi-Fi 也會關閉。
- 建議在路由器為 Kindle 設定固定 IP（DHCP 保留）。

## 6. rclone（Google Drive 唯讀）

若要使用「同步書庫（Google Drive）」功能，需在 Kindle 安裝 `rclone`（選用）：

1. 下載 `linux-arm-v7` 靜態執行檔（例如 `rclone` ARMv7 版本，可在 Kindle 的 Linux 3.0.35 核心執行），放至 `/mnt/us/rclone/rclone` 並賦予執行權限。
2. 由使用者本人在電腦透過 SSH 通道開啟瀏覽器完成唯讀授權：
   ```sh
   ssh -t -i ~/.ssh/<kindle_key> -p 2222 -L 53682:127.0.0.1:53682 root@<KINDLE_IP> \
     '/mnt/us/rclone/rclone config create gdrive drive scope=drive.readonly config_is_local=true --config /mnt/us/rclone/rclone.conf'
   ```
   在瀏覽器開啟終端機印出的 `http://127.0.0.1:53682/auth?...`，登入並同意唯讀存取。
3. 授權設定 `/mnt/us/rclone/rclone.conf` **只存在 Kindle 上**（USB 連線時可見；裝置送人或出售前請刪除並到 Google 帳號移除存取權）。

## 復原方式

- **移除 SSH**（依序執行）：
  1. `kill $(cat /tmp/dropbear_koreader.pid)`
  2. `mntroot rw; rm /etc/upstart/kindle_ssh.conf; cp /etc/sysconfig/iptables.orig /etc/sysconfig/iptables; mntroot ro`
  3. 刪除 `/mnt/us/koreader/settings/SSH/authorized_keys`、`/mnt/us/documents/ssh_on.sh`、`/mnt/us/ssh_log.txt`
- **移除 rclone**：刪除 `/mnt/us/rclone/`，並到 Google 帳號「第三方存取權」移除 rclone。
- **移除 KOReader**：執行 `/var/local/kmc/bin/kpm uninstall koreader`（或刪除 `/mnt/us/koreader` 與書庫內的 KOReader scriptlet）。
- **解除越獄**（含 KMC 與 OTA 還原）：請依 [kindlemodding.org unjailbreaking](https://kindlemodding.org/jailbreaking/faq/unjailbreaking.html) 的官方流程，**不要**手動把 `otaupd.bck`／`otav3.bck` 改回原名（改回後 OTA 可能立刻把機器升級至無法越獄的版本）。請先完成上述三項再解除越獄。
- **恢復原廠設定前**：OTA 被擋時直接做 factory reset 可能卡在 Update Failed，請先閱讀 [recovering-from-a-reset](https://kindlemodding.org/jailbreaking/faq/recovering-from-a-reset.html)。
- **畫面卡死**：長按實體電源鍵約 40 秒強制重開機。
