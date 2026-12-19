# 複製成 config.sh（已在 .gitignore）後填入自己的值。config.sh 只放在自己的電腦上，不要提交。
# 看板內容的設定（城市、行程來源）不在這裡，放在 Kindle 的 koreader/settings/dashboard/，
# 見 specs/settings/spec.md。

# --- 連線（tools/*.sh 使用）---
KINDLE_IP="<KINDLE_IP>"                 # 建議在路由器設定 DHCP 保留，IP 才不會變
KINDLE_SSH_PORT=2222                    # Kindle 上 SSH（KOReader 內附的 dropbear，開機時獨立啟動）的連接埠
KINDLE_SSH_KEY="$HOME/.ssh/<kindle_key>"

# --- 提交前檢查（tools/spec-check.sh 使用，選填）---
# 你不想出現在 repo 的字詞（例如日曆名稱、公司名稱），以 | 分隔（例如 "字1|字2"）；spec-check 會掃描已追蹤檔案。
SENSITIVE_WORDS=""
