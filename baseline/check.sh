#!/bin/bash
# check.sh —— Linux 基线核查 v1
# 用法：sudo bash check.sh [--json 结果文件.json]
# 范围：baseline/CHECKLIST.md §3 挑的 15 项 Linux 检查，通过标准以 baseline/os.md 为准
# 来历：骨架、root 闸、L01 / L04 / L09 是用户 2026-12-21 在 Kali 上亲手写的；
#       其余 12 项、彩色输出、JSON 导出是陪练同日补的，用户还没逐行读

set -u
[ "$(id -u)" -eq 0 ] || { echo "要用 sudo 跑：sudo bash ~/pt/D13/check.sh"; exit 1; }

# ---- 参数 ----
json_file=""
while [ $# -gt 0 ]; do
  case "$1" in
    --json)
      [ $# -ge 2 ] || { echo "--json 后面要跟文件名"; exit 2; }
      json_file=$2
      shift 2
      ;;
    -h|--help)
      echo "用法：sudo bash check.sh [--json 结果文件.json]"
      exit 0
      ;;
    *)
      echo "不认识的参数：$1"
      exit 2
      ;;
  esac
done

results=()

result() {
  # 说明里的换行换成「；」，保证一项只占一行
  local nl=$'\n' note=$3
  note=${note//$nl/；}
  results+=("$1|$2|$note")
}

report() {
  pass=0
  fail=0
  # 输出到终端才上色。重定向进文件时 stdout 不是终端，文件里就不会有颜色码
  if [ -t 1 ]; then
    c_pass=$'\e[32m'; c_fail=$'\e[31m'; c_end=$'\e[0m'
  else
    c_pass=''; c_fail=''; c_end=''
  fi
  # 按编号排序，两台机器的结果好对照
  if [ "${#results[@]}" -gt 0 ]; then
    mapfile -t results < <(printf '%s\n' "${results[@]}" | LC_ALL=C sort)
  fi
  printf '%-5s %-5s %s\n' 编号 结果 说明
  for line in "${results[@]}"; do
    IFS='|' read -r id status note <<< "$line"
    color=''
    if [ "$status" = PASS ]; then pass=$((pass + 1)); color=$c_pass; fi
    if [ "$status" = FAIL ]; then fail=$((fail + 1)); color=$c_fail; fi
    printf '%-5s %s%-5s%s %s\n' "$id" "$color" "$status" "$c_end" "$note"
  done
  echo "----"
  echo "PASS $pass 项，FAIL $fail 项"
  if [ -n "$json_file" ]; then
    if json_write 2>/dev/null; then
      echo "JSON 写到了 $json_file"
    else
      echo "JSON 没写成：$json_file（目录不存在，或没权限）"
    fi
  fi
  return 0
}

json_escape() {
  # JSON 字符串里不能直接放反斜杠、双引号、控制字符，换成转义写法
  local s=$1
  s=${s//\\/\\\\}
  s=${s//\"/\\\"}
  s=${s//$'\n'/\\n}
  s=${s//$'\t'/\\t}
  printf '%s' "$s"
}

json_write() {
  # 把结果写成 JSON，给别的程序读。时间用 UTC，以 Z 结尾
  local i n=${#results[@]}
  {
    printf '{\n'
    printf '  "host": "%s",\n' "$(json_escape "$(hostname)")"
    printf '  "time": "%s",\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
    printf '  "os": "%s",\n' "$(json_escape "$(. /etc/os-release && printf '%s' "$PRETTY_NAME")")"
    printf '  "kernel": "%s",\n' "$(json_escape "$(uname -r)")"
    printf '  "summary": {"pass": %d, "fail": %d},\n' "$pass" "$fail"
    printf '  "results": [\n'
    for i in "${!results[@]}"; do
      IFS='|' read -r id status note <<< "${results[$i]}"
      printf '    {"id": "%s", "status": "%s", "note": "%s"}' "$id" "$status" "$(json_escape "$note")"
      if [ "$i" -lt $((n - 1)) ]; then printf ','; fi
      printf '\n'
    done
    printf '  ]\n'
    printf '}\n'
  } > "$json_file"
}

trap report EXIT

# ===== 检查从这行往下写 =====

# L01 空口令账号：通过标准是没有输出
out=$(awk -F: '($2==""){print $1}' /etc/shadow)
if [ -z "$out" ]; then
  result L01 PASS "没有空口令账号"
else
  result L01 FAIL "空口令账号：$out"
fi

# L04 口令有效期：通过标准是 PASS_MAX_DAYS ≤ 90
val=$(awk '$1 == "PASS_MAX_DAYS" {print $2}' /etc/login.defs)
if [ -z "$val" ]; then
  result L04 FAIL "没设置 PASS_MAX_DAYS，走默认的 99999 天"
elif [ "$val" -le 90 ]; then
  result L04 PASS "PASS_MAX_DAYS=$val"
else
  result L04 FAIL "PASS_MAX_DAYS=$val，超过 90 天"
fi

# L09 关键文件权限：通过标准是 shadow 是 640 或 600
perm=$(stat -c '%a' /etc/shadow)
if [ "$perm" = 640 ] || [ "$perm" = 600 ]; then
  result L09 PASS "/etc/shadow 是 $perm"
else
  result L09 FAIL "/etc/shadow 是 $perm，不是 640 或 600"
fi

# ===== 以下 12 项由陪练补 =====
# 写法照上面三项：先只取出要判断的那一个值，再按形状判断。
# 「没有输出就算通过」的只有 L01，它靠开头的 root 闸保证不是「没读到」；
# 其余各项查不了的时候，说明里照实写「没跑成」「没装」「没找到」，不猜。

first_line() {
  # 取第一行写进说明；一个字都没有就写明「没有任何输出」
  local l
  l=$(printf '%s\n' "$1" | head -n 1)
  printf '%s' "${l:-（没有任何输出）}"
}

# L02 UID 为 0 的账号只有 root：通过标准是只输出一行 root
out=$(awk -F: '($3==0){print $1}' /etc/passwd)
if [ "$out" = root ]; then
  result L02 PASS "UID 0 的账号只有 root"
else
  result L02 FAIL "UID 0 的账号：${out:-一个都没查到，/etc/passwd 读不了}"
fi

# L05 登录失败锁定：通过标准是 /etc/pam.d 里至少有一行不带 # 的 pam_faillock
# -h 不带文件名；第二条 grep 去掉注释行和空行，剩下的才是生效的
out=$(grep -rh 'pam_faillock' /etc/pam.d/ 2>/dev/null | grep -vE '^[[:space:]]*(#|$)')
if [ -n "$out" ]; then
  result L05 PASS "有生效的 pam_faillock"
else
  result L05 FAIL "pam.d 里没有一行生效的 pam_faillock，同一个账号可以无限次试口令"
fi

# L06 闲置自动退出：通过标准是有一行不带 # 的 TMOUT=，值 ≤ 600（秒）
# 多处都设了的话取最后一行；tr 删掉引号，awk 取等号后面开头的数字
val=$(grep -hE '^[[:space:]]*(export[[:space:]]+|readonly[[:space:]]+)?TMOUT=' \
        /etc/profile /etc/profile.d/*.sh /etc/bash.bashrc 2>/dev/null \
      | tail -n 1 | tr -d '"\047' | awk -F= '{v=$2; sub(/[^0-9].*/, "", v); print v}')
if [ -z "$val" ]; then
  result L06 FAIL "没有一行生效的 TMOUT=，终端不会自动退出"
elif [ "$val" -le 600 ]; then
  result L06 PASS "TMOUT=$val"
else
  result L06 FAIL "TMOUT=$val，超过 600 秒"
fi

# L07 su 只允许指定组：通过标准是 /etc/pam.d/su 里至少有一行不带 # 的 pam_wheel
out=$(grep -h 'pam_wheel' /etc/pam.d/su 2>/dev/null | grep -vE '^[[:space:]]*(#|$)')
n=$(grep -c 'pam_wheel' /etc/pam.d/su 2>/dev/null)
if [ -n "$out" ]; then
  result L07 PASS "有生效的 pam_wheel"
else
  result L07 FAIL "su 里的 pam_wheel 共 ${n:-0} 行，全是注释，没生效"
fi

# ---- SSH 两项都读 sshd -T：它打出的是最终生效的配置，包括没写进文件的默认值 ----
# 退出码不是 0 就是没跑成（没装、没有主机密钥），两项照实写「查不了」，不猜
sshd_out=$(sshd -T 2>&1)
sshd_rc=$?

# L11 禁止 root 直接 SSH 登录：通过标准是 permitrootlogin no
# 关键字用 tolower() 比大小写不敏感：OpenSSH 10.4（Kali）把它打成 PermitRootLogin，10.0（dvwa）打成小写
# 退出码是 0 也不等于取到了值，所以「值是空的」单独算一种，不往下猜
val=$(printf '%s\n' "$sshd_out" | awk 'tolower($1) == "permitrootlogin" {print tolower($2)}')
if [ "$sshd_rc" -ne 0 ]; then
  result L11 FAIL "sshd -T 没跑成，查不了：$(first_line "$sshd_out")"
elif [ -z "$val" ]; then
  result L11 FAIL "sshd -T 的输出里没找到 permitrootlogin，查不了：$(first_line "$sshd_out")"
elif [ "$val" = no ]; then
  result L11 PASS "permitrootlogin no"
else
  result L11 FAIL "permitrootlogin $val，root 还能直接 SSH 登录（要的是 no）"
fi

# L12 禁用口令认证：通过标准是三个开关都是 no
# 只关 passwordauthentication 不够，kbdinteractive 开着照样能走口令，所以数的是「=no」有几行
out=$(printf '%s\n' "$sshd_out" \
      | awk 'tolower($1) ~ /^(passwordauthentication|kbdinteractiveauthentication|permitemptypasswords)$/ {print tolower($1) "=" tolower($2)}')
nono=$(printf '%s\n' "$out" | grep -c '=no$')
found=$(printf '%s\n' "$out" | grep -c '=')
if [ "$sshd_rc" -ne 0 ]; then
  result L12 FAIL "sshd -T 没跑成，查不了：$(first_line "$sshd_out")"
elif [ "$found" -ne 3 ]; then
  result L12 FAIL "sshd -T 的输出里三个开关只找到 $found 个，查不了：$(first_line "$sshd_out")"
elif [ "$nono" -eq 3 ]; then
  result L12 PASS "三个开关都是 no"
else
  result L12 FAIL "$(printf '%s' "$out" | tr '\n' ' ')"
fi

# L16 日志落盘：通过标准是 /var/log/journal 存在
if [ -d /var/log/journal ]; then
  result L16 PASS "日志落在 /var/log/journal，重启不丢"
elif [ -d /run/log/journal ]; then
  result L16 FAIL "只有 /run/log/journal，日志只在内存里，重启就没"
else
  result L16 FAIL "/var/log/journal 和 /run/log/journal 都没有"
fi

# L17 内核审计有规则：通过标准是 auditctl -l 里有对 passwd、shadow、sudoers 的 -w 监控
# 「没装」和「装了没配」都不过，说明里写清是哪一种
if [ -z "$(command -v auditctl)" ]; then
  result L17 FAIL "没装 auditd，找不到 auditctl"
else
  out=$(auditctl -l 2>&1)
  n=$(printf '%s\n' "$out" | grep -cE '^-w /etc/(passwd|shadow|sudoers)')
  if [ "$n" -eq 3 ]; then
    result L17 PASS "passwd、shadow、sudoers 三个都有审计规则"
  else
    result L17 FAIL "装了 auditctl，但三个关键文件只对上 $n 个：$(first_line "$out")"
  fi
fi

# L18 日志保留：通过标准是 MaxRetentionSec ≥ 180 天
# 值带单位（180day、6month、1year），awk 按单位换成天数。systemd 里大写 M 是月，小写 m 是分钟
val=$(grep -hE '^[[:space:]]*MaxRetentionSec[[:space:]]*=' \
        /etc/systemd/journald.conf /etc/systemd/journald.conf.d/*.conf 2>/dev/null \
      | tail -n 1 | cut -d= -f2- | tr -d '[:space:]')
days=$(printf '%s' "$val" | awk '{
  n = $0 + 0; u = $0; sub(/^[0-9.]+/, "", u)
  if (u == "infinity") { print 1000000000; exit }
  if      (u ~ /^(d|day|days)$/)                d = 1
  else if (u ~ /^(w|week|weeks)$/)              d = 7
  else if (u ~ /^(M|month|months)$/)            d = 30
  else if (u ~ /^(y|year|years)$/)              d = 365
  else if (u ~ /^(h|hour|hours)$/)              d = 1 / 24
  else if (u ~ /^(m|min|minute|minutes)$/)      d = 1 / 1440
  else if (u ~ /^(s|sec|second|seconds|ms|msec|us|usec)$/) d = 1 / 86400
  else                                          d = -1
  printf "%d", n * d }')
if [ -z "$val" ]; then
  result L18 FAIL "没设 MaxRetentionSec，日志按容量淘汰，不按时间留"
elif [ "$days" -lt 0 ]; then
  result L18 FAIL "MaxRetentionSec=$val，单位看不懂"
elif [ "$days" -ge 180 ]; then
  result L18 PASS "MaxRetentionSec=$val，约 $days 天；容量上限 SystemMaxUse 脚本没查，要人看"
else
  result L18 FAIL "MaxRetentionSec=$val，约 $days 天，不到 180 天"
fi

# L20 监听端口：脚本能判的是没有 telnet(23) / rpcbind(111) / rlogin·rsh(512–514) / NFS(2049)
# 「每个端口都说得出为什么开」脚本判不了，清单打在说明里，要人对
# 一个端口都没监听时 ss 什么都不打印。这种情况要先单独判，不能把「空输出」也喂给 awk，
# 否则 awk 会拿一个空行拼出「/」当端口号（2026-12-21 在 Kali 上踩到）
ss_out=$(ss -Htuln 2>&1)
ss_rc=$?
if [ "$ss_rc" -ne 0 ]; then
  result L20 FAIL "ss 没跑成，列不出端口：$(first_line "$ss_out")"
elif [ -z "$ss_out" ]; then
  result L20 PASS "没有监听端口"
else
  # awk 取「本机地址:端口」的最后一段当端口，和协议拼成 tcp/22 这样的写法
  ports=$(printf '%s\n' "$ss_out" | awk '{ n = split($5, a, ":"); print $1 "/" a[n] }' | sort -u | tr '\n' ' ')
  bad=$(printf '%s\n' "$ports" | tr ' ' '\n' | grep -E '/(23|111|512|513|514|2049)$' | tr '\n' ' ')
  if [ -z "$bad" ]; then
    result L20 PASS "没有 telnet/rsh/NFS/rpcbind；监听的有 ${ports% }（每个为什么开，要人对）"
  else
    result L20 FAIL "不该开的端口：${bad% }；监听的有 ${ports% }"
  fi
fi

# L24 SYN cookies、反向路径过滤、广播忽略：通过标准是 1、不是 0、1
s=$(sysctl -n net.ipv4.tcp_syncookies 2>/dev/null)
r=$(sysctl -n net.ipv4.conf.all.rp_filter 2>/dev/null)
b=$(sysctl -n net.ipv4.icmp_echo_ignore_broadcasts 2>/dev/null)
bad=""
[ "$s" = 1 ] || bad="$bad tcp_syncookies=${s:-读不到}"
{ [ -n "$r" ] && [ "$r" != 0 ]; } || bad="$bad rp_filter=${r:-读不到}"
[ "$b" = 1 ] || bad="$bad icmp_echo_ignore_broadcasts=${b:-读不到}"
if [ -z "$bad" ]; then
  result L24 PASS "tcp_syncookies=$s rp_filter=$r icmp_echo_ignore_broadcasts=$b"
else
  result L24 FAIL "没开的：${bad# }"
fi

# L25 地址随机化、内核指针、dmesg：通过标准是 2、≥ 1、1
a=$(sysctl -n kernel.randomize_va_space 2>/dev/null)
k=$(sysctl -n kernel.kptr_restrict 2>/dev/null)
d=$(sysctl -n kernel.dmesg_restrict 2>/dev/null)
bad=""
[ "$a" = 2 ] || bad="$bad randomize_va_space=${a:-读不到}"
{ [ -n "$k" ] && [ "$k" -ge 1 ]; } || bad="$bad kptr_restrict=${k:-读不到}"
[ "$d" = 1 ] || bad="$bad dmesg_restrict=${d:-读不到}"
if [ -z "$bad" ]; then
  result L25 PASS "randomize_va_space=$a kptr_restrict=$k dmesg_restrict=$d"
else
  result L25 FAIL "没开的：${bad# }"
fi
