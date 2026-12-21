#!/bin/bash
# check.sh —— Linux 基线核查 v1
# 用法：sudo bash ~/pt/D13/check.sh

set -u
[ "$(id -u)" -eq 0 ] || { echo "要用 sudo 跑：sudo bash ~/pt/D13/check.sh"; exit 1; }

results=()

result() {
  results+=("$1|$2|$3")
}

report() {
  pass=0
  fail=0
  printf '%-5s %-5s %s\n' 编号 结果 说明
  for line in "${results[@]}"; do
    IFS='|' read -r id status note <<< "$line"
    printf '%-5s %-5s %s\n' "$id" "$status" "$note"
    if [ "$status" = PASS ]; then pass=$((pass + 1)); fi
    if [ "$status" = FAIL ]; then fail=$((fail + 1)); fi
  done
  echo "----"
  echo "PASS $pass 项，FAIL $fail 项"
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
