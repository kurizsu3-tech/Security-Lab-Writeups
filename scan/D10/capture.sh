#!/bin/sh
# D10 证据抓取。在 Kali 里跑：sh ~/pt/D10/capture.sh
#
# 红线：只发 GET。Pikachu 的 install.php 收到带 submit 的 POST 会先 drop database，这个脚本里没有 POST。
#
# 每个文件是一次完整的往返，格式来自 curl -v：
#   以 > 开头的行是我们发出的请求，以 < 开头的行是对方回的响应头，之后是正文。
#   curl 自己的说明行以 * 开头，# 开头的行是这个脚本加的。
set -u
OUT="$HOME/pt/D10/raw"
PIKACHU=http://192.168.56.1:8082
DVWA=http://192.168.56.101/dvwa
mkdir -p "$OUT"

stamp() {
  echo "# 时间：$(date -u +%Y-%m-%dT%H:%M:%SZ)（UTC。本机时钟是美东时间，别拿它对目标日志）"
}

# cap <文件名> <URL>：请求 + 响应头 + 正文
cap() {
  {
    stamp
    echo "# 命令：curl -sS -N -v '$2'"
    curl -sS -N -v "$2"
    rc=$?
    echo
    echo "# curl 退出码：$rc"
  } > "$OUT/$1.txt" 2>&1
}

# hdr <文件名> <URL>：只留请求和响应头，正文丢弃。正文已经归档过的文件用它，不再存第二份
hdr() {
  {
    stamp
    echo "# 命令：curl -sS -N -v -o /dev/null '$2'"
    curl -sS -N -v -o /dev/null "$2"
    rc=$?
    echo
    echo "# curl 退出码：$rc"
  } > "$OUT/$1.txt" 2>&1
}

# ---- Pikachu ----
cap  pikachu-install.php      "$PIKACHU/install.php"
cap  pikachu-Dockerfile       "$PIKACHU/Dockerfile"
cap  pikachu-README           "$PIKACHU/README.md"
cap  pikachu-index            "$PIKACHU/"
cap  pikachu-control-404      "$PIKACHU/d10-no-such-file.txt"
hdr  pikachu-DS_Store-headers "$PIKACHU/.DS_Store"

# .DS_Store 的正文 12-15 已归档（scan/D09/raw/pikachu-DS_Store.bin），这里只补当时没入库的派生输出
if [ -f "$HOME/pt/D9/raw/pikachu-DS_Store.bin" ]; then
  {
    echo "# 输入：~/pt/D9/raw/pikachu-DS_Store.bin"
    echo "# md5sum"
    md5sum "$HOME/pt/D9/raw/pikachu-DS_Store.bin"
    echo "# file"
    file "$HOME/pt/D9/raw/pikachu-DS_Store.bin"
    echo "# wc -c"
    wc -c < "$HOME/pt/D9/raw/pikachu-DS_Store.bin"
    echo "# xxd | head -n 4"
    xxd "$HOME/pt/D9/raw/pikachu-DS_Store.bin" | head -n 4
    echo "# strings -e b -n 3"
    strings -e b -n 3 "$HOME/pt/D9/raw/pikachu-DS_Store.bin"
  } > "$OUT/pikachu-DS_Store-derived.txt" 2>&1
else
  echo "# ~/pt/D9/raw/pikachu-DS_Store.bin 不在，派生输出没生成" > "$OUT/pikachu-DS_Store-derived.txt"
fi

# ---- DVWA ----
hdr  dvwa-login-headers        "$DVWA/login.php"
hdr  dvwa-config-index-headers "$DVWA/config/"
hdr  dvwa-config-bak-headers   "$DVWA/config/config.inc.php.bak"
cap  dvwa-tests-index          "$DVWA/tests/"
cap  dvwa-database-index       "$DVWA/database/"
cap  dvwa-docs-index           "$DVWA/docs/"
cap  dvwa-dockerignore         "$DVWA/.dockerignore"
cap  dvwa-control-404          "$DVWA/d10-no-such-file.txt"

# ---- nikto 规则原文（只读本机规则库，不发请求）----
{
  echo "# 命令：grep -rn -i -e 'ds_store' -e 'install.php' -e 'x-frame-options' -e 'suggested security header' /usr/share/nikto/databases/ | cut -c1-400"
  grep -rn -i -e 'ds_store' -e 'install.php' -e 'x-frame-options' -e 'suggested security header' /usr/share/nikto/databases/ | cut -c1-400
} > "$OUT/nikto-rules.txt" 2>&1

echo "=== $OUT ==="
ls -la "$OUT"
