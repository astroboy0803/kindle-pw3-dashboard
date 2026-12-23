#!/bin/sh
# 規格一致性與機敏資料檢查（standards/sdd/standard.md §四）。
#   sh tools/spec-check.sh            檢查；有問題時 exit 1
#   sh tools/spec-check.sh --update   核對完成後，把 specs/index.md 中雜湊不符的列更新為目前值（會列出被改的列）
# 檢查項目：
#   1. specs/index.md：每列的 SHA-256 與檔案一致、主要規格存在、正式程式沒有漏列或重複
#   2. specs/**/test-spec.md：引用的測試檔與 it 名稱確實存在
#   3. 已追蹤檔案不含機敏樣式；本機 config.sh 可用 SENSITIVE_WORDS="字1|字2" 追加只存在本機的關鍵字
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
EXTRA=""
if [ -f config.sh ]; then
    # shellcheck disable=SC1091
    . ./config.sh
    EXTRA=${SENSITIVE_WORDS:-}
fi
UPDATE=${1:-}
SENSITIVE_EXTRA="$EXTRA" UPDATE="$UPDATE" python3 -I - <<'PY'
import hashlib, os, re, subprocess, sys, glob

root = os.getcwd()
errors = []

def sha(p):
    with open(p, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()

# ---------- 1. specs/index.md（共用）＋ specs/custom/index.md（自己的畫面，選用）
row_re = re.compile(r"^\|\s*`([^`]+)`\s*\|\s*`?([0-9a-f]{64}|待更新)`?\s*\|\s*(.+?)\s*\|\s*$", re.M)
seen = {}
rows = []
for index_path in ["specs/index.md", "specs/custom/index.md"]:
    if not os.path.exists(index_path):
        continue
    base = os.path.dirname(index_path)
    text = open(index_path, encoding="utf-8").read()
    updated = []
    for path, h, spec in row_re.findall(text):
        rows.append(path)
        if path in seen:
            errors.append(f"index: 重複列 {path}")
        seen[path] = True
        if not os.path.exists(path):
            errors.append(f"index: 檔案不存在 {path}")
            continue
        m = re.search(r"\(([^)]+)\)", spec)
        if "待釐清" not in spec:
            target = os.path.normpath(os.path.join(base, m.group(1))) if m else None
            if not target or not os.path.exists(target):
                errors.append(f"index: {path} 的主要規格不存在（{spec}）")
        cur = sha(path)
        if h != cur:
            if os.environ.get("UPDATE") == "--update":
                text = text.replace(f"`{path}` | `{h}`", f"`{path}` | `{cur}`")
                updated.append(path)
            else:
                errors.append(f"index: 雜湊不符（程式改了，先核對規格與測試再更新）{path}")
    if updated:
        open(index_path, "w", encoding="utf-8").write(text)
        print(f"{index_path} 已更新雜湊：\n  " + "\n  ".join(updated))

formal = set()
for pat in ["kindle/dashboard.koplugin/*.lua", "kindle/dashboard.koplugin/dashboard/*.lua",
            "kindle/dashboard.koplugin/sample/*.lua", "kindle/dashboard.koplugin/custom/*.lua",
            "kindle/dashboard.koplugin/tools/*.lua", "tools/*.sh", "tools/*.lua"]:
    formal.update(glob.glob(pat))
for p in sorted(formal - set(seen)):
    errors.append(f"index: 正式程式沒有列在索引 {p}")

# ---------- 2. test-spec 追溯
ref_re = re.compile(r"`((?:custom/)?spec/[\w_]+_spec\.lua)`\s*›\s*`(?:describe\s+)?([^`]+)`\s*›\s*`(?:it\s+)?([^`]+)`")
plugin = "kindle/dashboard.koplugin"
n_refs = 0
for ts in glob.glob("specs/**/test-spec.md", recursive=True):
    for f, d, it in ref_re.findall(open(ts, encoding="utf-8").read()):
        n_refs += 1
        p = os.path.join(plugin, f)
        if not os.path.exists(p):
            errors.append(f"{ts}: 測試檔不存在 {f}")
            continue
        src = open(p, encoding="utf-8").read()
        for name, kind in ((d, "describe"), (it, "it")):
            if f'"{name}"' not in src and f"'{name}'" not in src:
                errors.append(f"{ts}: {f} 找不到 {kind} 「{name}」")

# ---------- 3. 機敏掃描
patterns = [r"\b192\.168\.\d+\.\d+", r"\b10\.\d+\.\d+\.\d+\b", r"\b172\.(1[6-9]|2\d|3[01])\.\d+\.\d+",
            r"outlook\.office365\.com/owa/calendar/[0-9a-f]",
            r"[\w.+-]+@(?!example\.(com|org)\b)(?![\w.-]*noreply)[\w-]+\.[\w.-]+",
            r"ya29\.[\w-]{10,}", r"GOCSPX-[\w-]{10,}", r"CWA-[0-9A-Fa-f-]{20,}",
            r"\"refresh_token\"\s*:\s*\"1//", r"\"client_secret\"\s*:\s*\"[^\"<]{8,}",
            r"-----BEGIN [A-Z ]*PRIVATE KEY-----", r"ssh-(rsa|ed25519) AAAA",
            r"\d{6,}-[a-z0-9]{20,}\.apps\.googleusercontent\.com"]
rx = re.compile("|".join(patterns))
extra = os.environ.get("SENSITIVE_EXTRA", "").strip()
# Personal words from config.sh: match regardless of case (e.g. an abbreviation inside a field name).
rx_extra = re.compile(extra, re.IGNORECASE) if extra else None
files = subprocess.run(["git", "ls-files", "-co", "--exclude-standard"], capture_output=True, text=True).stdout.split("\n")
skip_ext = (".png", ".jpg", ".otf", ".ttf")
for f in files:
    if not f or f.endswith(skip_ext) or not os.path.isfile(f) or f == "tools/spec-check.sh":
        continue
    try:
        s = open(f, encoding="utf-8").read()
    except UnicodeDecodeError:
        continue
    for i, line in enumerate(s.split("\n"), 1):
        if rx.search(line) or (rx_extra and rx_extra.search(line)):
            errors.append(f"機敏: {f}:{i} 符合機敏樣式（內容不顯示）")

print(f"index {len(rows)} 列、test-spec 引用 {n_refs} 個測試、掃描 {len([f for f in files if f])} 個檔案")
if errors:
    print("\n".join("✗ " + e for e in errors))
    sys.exit(1)
print("✓ 全部通過")
PY
