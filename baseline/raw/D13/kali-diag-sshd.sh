#!/bin/bash
# 诊断：check.sh 在 Kali 上为什么没从 sshd -T 取到值。只读，不改任何东西
# 输出全部写进 diag-sshd.txt，跑完回「好了」就行
exec > /home/kali/pt/D13/diag-sshd.txt 2>&1
echo "== 身份和路径"; id; echo "PATH=$PATH"; type -a sshd; ls -l /usr/sbin/sshd
echo "== 版本"; ssh -V 2>&1
echo "== 这里的 stdin / stdout 是不是终端"
echo "stdin: $([ -t 0 ] && echo 终端 || echo 不是终端)   stdout: $([ -t 1 ] && echo 终端 || echo 不是终端)"
echo "== A. check.sh 里的写法：先整个存进变量"
out=$(sshd -T 2>&1); echo "rc=$?"; echo "行数=$(printf '%s\n' "$out" | wc -l)"; printf '%s\n' "$out" | head -n 4
echo "== B. 直接跑，只看前 3 行"
sshd -T | head -n 3; echo "rc=${PIPESTATUS[0]}"
echo "== C. 同 B，但 stdin 换成 /dev/null"
sshd -T < /dev/null 2>&1 | head -n 3; echo "rc=${PIPESTATUS[0]}"
echo "== D. 只取三个关键字"
sshd -T 2>&1 | grep -iE '^(permitrootlogin|passwordauthentication|kbdinteractiveauthentication|permitemptypasswords)'
echo "== 完成"
