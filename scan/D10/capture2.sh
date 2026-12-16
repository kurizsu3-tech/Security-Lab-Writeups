#!/bin/sh
# D10 证据抓取，第二轮。在 Kali 里跑：sh ~/pt/D10/capture2.sh
#
# 红线同第一轮：只发 GET / HEAD。
# 第一轮跑完看了目录列表，才知道有这些文件，所以分两轮。
set -u
OUT="$HOME/pt/D10/raw"
DVWA=http://192.168.56.101/dvwa
PIKACHU=http://192.168.56.1:8082

stamp() {
  echo "# 时间：$(date -u +%Y-%m-%dT%H:%M:%SZ)（UTC。本机时钟是美东时间，别拿它对目标日志）"
}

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

# 第一轮的目录列表里列出来的文件，确认真的能下载
hdr dvwa-database-sqli-db-headers "$DVWA/database/sqli.db"
cap dvwa-database-sqlite-schema   "$DVWA/database/create_sqlite_db.sql"
hdr dvwa-tests-test_url-headers   "$DVWA/tests/test_url.py"
hdr dvwa-docs-pdf-headers         "$DVWA/docs/DVWA_v1.3.pdf"

# .DS_Store 的响应到底有没有 Content-Type：12-15 的抄录说有，第一轮的 -v 输出里没有，用 HEAD 再看一次
{
  stamp
  echo "# 命令：curl -sS -I '$PIKACHU/.DS_Store'"
  curl -sS -I "$PIKACHU/.DS_Store"
} > "$OUT/pikachu-DS_Store-HEAD.txt" 2>&1

# nikto：规则第 3 个字段是什么、Suggested security header 这句话从哪来
{
  echo "# 命令 1：nikto -Help 2>&1 | grep -n -i -A 16 'Tuning'"
  nikto -Help 2>&1 | grep -n -i -A 16 'Tuning'
  echo
  echo "# 命令 2：grep -rn -i 'Suggested security header' /usr/share/nikto/plugins/ | cut -c1-300"
  grep -rn -i 'Suggested security header' /usr/share/nikto/plugins/ | cut -c1-300
  echo
  echo "# 命令 3：ls /usr/share/nikto/databases/"
  ls /usr/share/nikto/databases/
} > "$OUT/nikto-notes.txt" 2>&1

echo "=== $OUT ==="
ls -la "$OUT"
