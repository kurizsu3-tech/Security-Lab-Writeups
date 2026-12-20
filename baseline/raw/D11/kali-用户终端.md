# Kali · 用户亲手跑的检查项（从会话抄录）

> **不是文件原样。** 用户在 Kali 的桌面终端里跑，把输出贴回会话，陪练抄在这里。
> 旁证：Kali 的 sudo 日志里有每条 sudo 命令的时间戳，文末附上（收工时陪练经通道取回）。
> Kali 的时钟比宿主机慢 13 个小时，日志里的时间要加 13 小时才是北京时间。
> 被测机：Kali 2026.3，内核 `7.1.5+kali-amd64`，eth1 `192.168.56.103`

## L01 · 空口令账号 · PASS

- 命令：`sudo awk -F: '($2==""){print $1}' /etc/shadow`
- 用户贴回的原话：「没输出」
- 旁证：sudo 日志 `Dec 19 09:06:08 kali sudo[2817]: kali : TTY=pts/0 ; PWD=/home/kali ; USER=root ; COMMAND=/usr/bin/awk -F: '($2==""){print $1}' /etc/shadow`（即北京时间 22:06:08）
- 判定：PASS。没有口令字段为空的账号

## L02 · UID 为 0 的账号只有 root · PASS

- 命令：`awk -F: '($3==0){print $1}' /etc/passwd`
- 用户贴回的原话（整句）：「只有root 为什么遭到入侵的UID为0 ，为什么能有多个UID为0 的账号」。输出部分是「只有root」，后面是提问
- 旁证：这条没用 sudo，sudo 日志里不会有记录
- 判定：PASS。UID 为 0 的账号只有 root

## 旁证 · `id; sudo id`（不在 50 项里，是为 L02 的提问做的验证）

- 命令：`id; sudo id`
- 用户贴回的原话：「如你所说 但是为什么加了sudo 就会变」。没有贴两行的原文，只是确认和预期一致
- 旁证：`sudo id` 走了 sudo，日志里应有 `COMMAND=/usr/bin/id` 一条（文末核对）

## 旁证 · `ls -l /usr/bin/sudo`（验证 sudo 的 SUID 位，不在 50 项里）

- 命令：`ls -l /usr/bin/sudo`
- 用户 2026-12-20 贴回的是一张终端截图，已存为 `baseline/raw/D11/kali-ls-sudo.png`
- 截图里的输出：`-rwsr-xr-x 1 root root 30552 Jun  8  2026 /usr/bin/sudo`
- 判定：假设成立。属主是 root，属主执行位上是 `s`（SUID），八进制是 4755

## L10 · SUID / SGID 文件清单 · PASS

- 命令：`sudo find / -xdev -type f \( -perm -4000 -o -perm -2000 \) -ls 2>/dev/null | tee ~/suid.txt`（在表的命令后面加了 `| tee ~/suid.txt`，为了存一份原样输出）
- 用户贴回的原话：「好了 没有看到」（指在 `/home`、`/tmp`、`/opt`、`/var` 下没看到带 `s` 的文件）
- 原始输出：`baseline/raw/D11/kali-suid.txt`，是 `tee` 存的文件，经通道 `copyfrom` 取回，**文件原样**。40 行，31 个在 `/usr/bin`，4 个在 `/usr/sbin`，5 个在 `/usr/lib`
- 旁证：sudo 日志里这条命令跑了三次（北京时间 22:34:02、22:34:18、22:34:34），最后一次 25 秒，`suid.txt` 是这一次存的
- 陪练核对：对原样输出 grep ` (/home|/tmp|/opt|/var)/`，没有命中，和用户说的一致
- 判定：PASS。没有系统目录之外的 SUID / SGID 文件

## L12 · 禁用口令认证 · FAIL

- 命令：`sudo sshd -T | grep -iE 'passwordauthentication|kbdinteractiveauthentication|permitemptypasswords'`
- 用户 2026-12-20 贴回的是一张终端截图，已存为 `baseline/raw/D11/kali-ssh-passwordauth.png`
- 截图里的输出：
  ```
  passwordauthentication yes
  kbdinteractiveauthentication no
  permitemptypasswords no
  ```
- 判定：FAIL。口令认证开着，和 dvwa 一样
- 补充（陪练经通道只读查的 sshd 服务状态，同一时刻）：
  ```
  is-enabled: disabled
  is-active: inactive
  no listener on port 22
  ```
