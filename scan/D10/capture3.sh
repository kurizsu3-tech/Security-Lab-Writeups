#!/bin/sh
# D10 证据抓取，第三轮。在 Kali 里跑：sh ~/pt/D10/capture3.sh
#
# 线索：.DS_Store 泄露的 13 个名字里，有 6 个是目录（assets inc pkxss test vul wiki）。
# nikto 的字典里没有这些路径，所以它没检查过。知道名字之后逐个访问，看目录能不能列。
# 容器里 mod_autoindex 是启用的，但镜像自带的 docker-php.conf 对 /var/www/ 设了 Options -Indexes，预期是 403。
# 白盒还看到 test/ 里有两个文件、/server-status 是 Require local，这里用黑盒各验一次。
# 同样只发 GET。
set -u
OUT="$HOME/pt/D10/raw"
PIKACHU=http://192.168.56.1:8082
DVWA=http://192.168.56.101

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

# 1) 目录能不能列
for d in assets inc pkxss test vul wiki; do
  cap "pikachu-dir-$d" "$PIKACHU/$d/"
done

# 2) 子目录里有没有 .DS_Store。有的话存下正文，抽出里面的名字（去重后再看）
{
  stamp
  for d in assets inc pkxss test vul wiki; do
    code=$(curl -sS -o "$OUT/pikachu-DS_Store-$d.bin" -w '%{http_code}' "$PIKACHU/$d/.DS_Store")
    echo "--- GET /$d/.DS_Store -> HTTP $code"
    if [ "$code" = "200" ]; then
      ls -l "$OUT/pikachu-DS_Store-$d.bin"
      echo "strings -e b -n 3 | sort -u"
      strings -e b -n 3 "$OUT/pikachu-DS_Store-$d.bin" | sort -u
    else
      rm -f "$OUT/pikachu-DS_Store-$d.bin"
    fi
  done
} > "$OUT/pikachu-DS_Store-subdirs.txt" 2>&1

# 3) test/ 里的两个文件（名字来自白盒）
cap pikachu-test-phpinfo "$PIKACHU/test/phpinfo.txt"
cap pikachu-test-yijuhua "$PIKACHU/test/yijuhua.txt"

# 4) 其它
cap pikachu-gitattributes   "$PIKACHU/.gitattributes"
hdr pikachu-server-status   "$PIKACHU/server-status"
hdr pikachu-server-info     "$PIKACHU/server-info"
hdr dvwa-server-status      "$DVWA/server-status"

echo "=== $OUT ==="
ls -la "$OUT"
