# 操作系统基线核查表（35 项）

> 建立：2026-12-19（周六，补做 D11 · 原定 12-17）· Linux 25 项 + Windows 10 项
> 状态：**陪练起草，用户还没逐条读**。每项的「验证」一行写着有没有在机器上跑过，没写「已验」的都是只写没跑。2026-12-21 用户读的是总表 `CHECKLIST.md` 的 Linux 部分，本文件的正文还没读
> 取值：通过标准里的数字取国内等保测评的常见口径（口令 90 天更换、闲置 10 分钟退出、日志留存 6 个月——最后这条是《网络安全法》第二十一条的要求），再参考 CIS Benchmark 的常见项。都是建议值，不是唯一正确答案

## 0. 怎么读这张表

每项固定 5 行：

- **命令**：可直接复制。带 `sudo` 的要 root
- **通过**：输出长什么样算 PASS
- **风险**：不过的时候，谁能利用、能干什么
- **说明**：读输出时会掉的坑
- **验证**：`已验`（在哪台机、PASS 还是 FAIL、证据在哪）或 `未验`

**风险等级**（标题后的【高 / 中 / 低】）是陪练按这三条定的，可以推翻：

- 高：不过就能被直接利用拿到权限
- 中：不过会扩大攻击面，或出了事追不回来
- 低：信息泄露，或属于加固建议

**先定被测机**。任何核查的第一步是记下被测机是谁，不然后面的结果不知道是谁的：

```bash
hostnamectl
```

**被测机**：Kali 2026.3（内核 `7.1.5+kali-amd64`）、dvwa 虚拟机（Debian 13，内核 `6.12.117+deb13-amd64`）

**谁跑的**：dvwa 上的各项是陪练经 guestcontrol 通道以 root 取的证，**用户还没读这些结果**；Kali 上的各项由用户在桌面终端里亲手跑，证据从会话里原样抄录。两种在 §3 里分开列。2026-12-21 起，下面 15 项改由 `check.sh` 跑：Kali 上用户在本机跑，dvwa 上用户从 Kali 经 ssh 跑，结果在 §3 的第三张表

---

## 1. Linux（25 项）

### 1.1 账号（6 项）

#### L01 · 空口令账号　【高】

- 命令：`sudo awk -F: '($2==""){print $1}' /etc/shadow`
- 通过：没有任何输出。有输出，每个名字都是一个口令字段为空的账号
- 风险：口令字段为空、shell 又能用的账号，谁都不用口令就能登进来
- 说明：第 2 列是 `!` 或 `*` 的算「锁定」，不算空。空口令账号能不能登还要看 shell（`/usr/sbin/nologin` 就登不了），所以这一条不过，下一步是看 shell
- 验证：已验 · Kali、dvwa · 都是 **PASS**。12-19 用户在 Kali 上手验，没有输出（证据 `baseline/raw/D11/kali-用户终端.md`）；12-21 `check.sh` 在两台机器上都 PASS（证据 `baseline/raw/D13/kali.txt`、`dvwa-check.txt`）

#### L02 · UID 为 0 的账号只有 root　【高】

- 命令：`awk -F: '($3==0){print $1}' /etc/passwd`
- 通过：只输出一行 `root`
- 风险：Linux 认权限看的是 UID，不是名字。多一个 UID 0 的账号，名字再不起眼也是 root。入侵者留后门爱用这招，因为看 `/home` 发现不了它
- 说明：这条不要 sudo，`/etc/passwd` 本来就人人可读
- 验证：已验 · Kali、dvwa · 都是 **PASS**。只输出一行 `root`。12-19 Kali 手验证据同 L01；12-21 `check.sh` 两台都 PASS，证据 `baseline/raw/D13/`

#### L03 · 口令复杂度　【中】

- 命令：`grep -n 'pam_pwquality' /etc/pam.d/common-password; grep -vE '^\s*(#|$)' /etc/security/pwquality.conf`
- 通过：第一条有一行不以 `#` 开头；第二条里 `minlen ≥ 8`，至少三类的额度是负数
- 风险：没有复杂度要求，用户会把口令设成 `123456`。口令爆破先试的就是这些
- 说明：光有 `pwquality.conf` 不算数，PAM 没引用它就不生效。生效之后看参数：`minlen` 是最小长度；`dcredit`、`ucredit`、`ocredit`、`lcredit` 是数字、大写、符号、小写的额度，**写负数才是「至少要有几个」**，写正数是「有就折算成几个字符」。RHEL / CentOS 的 PAM 行在 `system-auth` 和 `password-auth` 里
- 验证：未验

#### L04 · 口令有效期　【中】

- 命令：`grep -E '^\s*PASS_MAX_DAYS' /etc/login.defs`
- 通过：值 ≤ 90
- 风险：口令不强制更换，泄露一次就一直有效——被钓鱼走的那一组，三年后还能用
- 说明：这只管以后新建的账号。已有账号看 `/etc/shadow` 第 5 列：空的就跟这个默认值走，有数字就以数字为准
- 验证：已验 · Kali、dvwa · 都是 **FAIL**。两台都是 `PASS_MAX_DAYS 99999`。2026-12-21 由 `check.sh` 跑出，证据 `baseline/raw/D13/`

#### L05 · 登录失败锁定　【中】

- 命令：`grep -rn 'pam_faillock' /etc/pam.d/`
- 通过：至少一行不以 `#` 开头
- 风险：不锁定，攻击者可以对同一个账号无限次试口令。放慢一点试，还能躲开「短时间大量失败」那类告警
- 说明：老系统用 `pam_tally2`，新系统是 `pam_faillock`，锁几次、锁多久在 `/etc/security/faillock.conf`。两个都没配就是没锁定
- 验证：已验 · Kali、dvwa · 都是 **FAIL**。两台都装了 `pam_faillock.so`，但 `/etc/pam.d` 里没有一行引用它。2026-12-21 `check.sh`，证据 `baseline/raw/D13/`

#### L06 · 闲置自动退出　【低】

- 命令：`grep -n 'TMOUT' /etc/profile /etc/profile.d/* /etc/bash.bashrc 2>/dev/null`
- 通过：有一行不带 `#` 的 `TMOUT=`，值 ≤ 600（秒）
- 风险：人走了终端没锁，路过的人可以用他的身份敲命令。用的是他的账号，日志里也记成他
- 说明：`TMOUT` 只对登录 shell 生效，用户自己 `unset` 就能去掉。它防的是忘了锁，不是蓄意
- 验证：已验 · Kali、dvwa · 都是 **FAIL**。两台都没有一行生效的 `TMOUT=`。2026-12-21 `check.sh`，证据 `baseline/raw/D13/`

### 1.2 权限（4 项）

#### L07 · su 只允许指定组　【中】

- 命令：`grep -n 'pam_wheel' /etc/pam.d/su`
- 通过：至少一行不以 `#` 开头
- 风险：不限制的话，任何能登上机器的普通用户，只要知道 root 口令就能切成 root。限制之后，不在那个组的账号口令对了也没用
- 说明：Debian 的模板里这几行前面都带 `#`，有这行不等于开了，要看行首
- 验证：已验 · Kali、dvwa · 都是 **FAIL**。两台的 `/etc/pam.d/su` 里 `pam_wheel` 各有 3 行，全是注释。2026-12-21 `check.sh`，证据 `baseline/raw/D13/`

#### L08 · sudo 授权最小化　【中】

- 命令：`sudo grep -rnE 'NOPASSWD|ALL' /etc/sudoers /etc/sudoers.d/`
- 通过：没有 `NOPASSWD`；`(ALL:ALL) ALL` 只出现在运维账号上，别的账号要么没有，要么只列了几条具体命令
- 风险：`NOPASSWD: ALL` 的账号丢了口令等于直接丢 root，连第二次认证都没有。授权面越大，能被滥用的命令越多——`vim`、`less`、`find` 这类能带出 shell 的命令，给了 sudo 就等于给了 root
- 说明：Kali 默认登录的账号有全部 sudo 权限（要密码）。攻击机上可以接受，服务器上不行
- 验证：未验

#### L09 · 关键文件权限　【中】

- 命令：`stat -c '%a %U:%G %n' /etc/passwd /etc/shadow /etc/group /etc/gshadow`
- 通过：`passwd`、`group` 是 `644 root:root`；`shadow`、`gshadow` 是 `640 root:shadow` 或 `600 root:root`
- 风险：`shadow` 要是人人都可读，口令哈希就能被拷走离线爆破。离线爆破在被测机上不留任何失败记录
- 说明：`%a` 是八进制权限（644 = 属主读写，组和其他人只读），`%U:%G` 是属主和属组，`%n` 是文件名。`shadow` 的最后一位 ≥ 4 就是其他人可读，不过
- 验证：已验 · Kali、dvwa · 都是 **PASS**。两台的 `shadow` 都是 `640 root:shadow`。`check.sh` 只判了 `shadow` 这一个文件，`passwd`、`group`、`gshadow` 没进脚本。2026-12-21 `check.sh`，证据 `baseline/raw/D13/`

#### L10 · SUID / SGID 文件清单　【中】

- 命令：`sudo find / -xdev -type f \( -perm -4000 -o -perm -2000 \) -ls 2>/dev/null`
- 通过：清单都在 `/usr/bin`、`/usr/sbin`、`/usr/lib` 下，都是系统自带的；`/home`、`/tmp`、`/opt`、`/var` 下一个都没有
- 风险：SUID 程序运行时拿的是文件属主的权限，通常是 root。普通用户能自己放一个带 SUID 的 bash，或者找到一个带漏洞的旧 SUID 程序，就是本地提权
- 说明：要 sudo，不然没权限的目录会被跳过、清单不全，而 `2>/dev/null` 把报错吞掉了，你看不出来。`-xdev` 不跨文件系统，`-perm -4000` 是「带 SUID 位」。这条要跑几十秒
- 验证：已验 · Kali · **PASS**。40 个带 SUID / SGID 的文件，31 个在 `/usr/bin`、4 个在 `/usr/sbin`、5 个在 `/usr/lib`，`/home`、`/tmp`、`/opt`、`/var` 下没有。其中 11 个是 Kismet 的采集程序 `kismet_cap_*`，攻击机上正常，服务器上出现就是问题。证据 `baseline/raw/D11/kali-suid.txt`，文件原样

### 1.3 SSH（5 项）

这一组都用 `sudo sshd -T`：它让 sshd 把**最终生效的配置**整份打出来，包括没写进文件、走默认值的项。只看 `sshd_config` 会漏掉默认值。sshd 服务没开也要查——哪天有人一开，用的就是现在这份配置。

#### L11 · 禁止 root 直接 SSH 登录　【中】

- 命令：`sudo sshd -T | grep -i permitrootlogin`
- 通过：`permitrootlogin no`
- 风险：root 这个用户名不用猜。再开着口令登录的话，爆破只需要试口令，成功就是最高权限
- 说明：Debian 系默认是 `prohibit-password`，root 还能用密钥登。`sshd -T` 在 OpenSSH 10.0（dvwa）把它打印成 `without-password`，在 10.4（Kali）打印成 `prohibit-password`，两个词是同一个值。**两个版本连关键字的大小写都不一样**：10.0 全小写（`permitrootlogin`），10.4 首字母大写（`PermitRootLogin`）。手看没影响；写脚本要先把两边都转成小写再比，`check.sh` 第一版就是在这里错的。基线要的是 `no`：先用普通账号登进来，要 root 再 `sudo`，日志里才分得清是谁
- 验证：已验 · dvwa、Kali · 都是 **FAIL**。同一个值，两台写法不同：dvwa（OpenSSH 10.0）是 `without-password`，Kali（10.4）是 `prohibit-password`。12-19 dvwa 手验证据 `baseline/raw/D11/dvwa-ssh.txt`；12-21 `check.sh` 证据 `baseline/raw/D13/`

#### L12 · 禁用口令认证　【高】

- 命令：`sudo sshd -T | grep -iE 'passwordauthentication|kbdinteractiveauthentication|permitemptypasswords'`
- 通过：三行都是 `no`
- 风险：口令认证开着，22 端口就是一个永远在线的猜口令入口，撞库、喷洒都从这里进。密钥认证把「猜一个字符串」换成「持有私钥」，爆破在计算上不可行
- 说明：只关 `passwordauthentication` 不够。`kbdinteractiveauthentication` 开着的话，PAM 的挑战-应答照样能走口令。Debian 系默认就是 `yes`，dvwa 实测如此
- 验证：已验 · dvwa、Kali · 都是 **FAIL**。两台都是 `passwordauthentication yes`，另外两个是 `no`。Kali 的 sshd 服务没开也没自启，22 端口没有监听，所以是「配置不过，现在打不进来」。12-20 Kali 手验证据 `baseline/raw/D11/kali-ssh-passwordauth.png`；12-21 `check.sh` 两台结果相同，证据 `baseline/raw/D13/`

#### L13 · 限制单次连接的认证次数　【低】

- 命令：`sudo sshd -T | grep -i maxauthtries`
- 通过：`maxauthtries 4` 或更小
- 风险：每个连接被断开之前能连着错这么多次。它限的是每个连接，不是每个来源
- 说明：真正挡爆破靠 L05 的失败锁定或 fail2ban（按来源封），这一条只是把每条连接的口子收小
- 验证：已验 · dvwa · **FAIL**。`maxauthtries 6`

#### L14 · 关闭转发与隧道　【低】

- 命令：`sudo sshd -T | grep -iE 'x11forwarding|allowtcpforwarding|permittunnel|allowagentforwarding'`
- 通过：`x11forwarding no`、`permittunnel no`；`allowtcpforwarding`、`allowagentforwarding` 业务不用就是 `no`
- 风险：拿到任何一个能登录的小账号，就能用它开一条 SSH 隧道，把内网里只有这台机器够得着的端口转到自己本地。内网横向最常用的一条路
- 说明：跳板机必须开着转发，别的机器都该关。别以为 X11 转发默认是关的，dvwa 实测是开着的
- 验证：已验 · dvwa · **FAIL**。`x11forwarding yes`、`allowtcpforwarding yes`、`allowagentforwarding yes`、`permittunnel no`

#### L15 · 会话超时 + 日志级别　【低】

- 命令：`sudo sshd -T | grep -iE 'clientaliveinterval|clientalivecountmax|loglevel'`
- 通过：`clientaliveinterval` 在 300–900，`clientalivecountmax` ≥ 2；`loglevel verbose`
- 风险：会话不超时，SSH 窗口开着人走了，别人接上就是他的会话。`loglevel` 用默认的 `info` 不记「用了哪把公钥」，事后查不出哪把密钥登进来过
- 说明：两个数相乘才是断开时间（300 × 2 = 600 秒）。`clientalive` 只能发现对端没响应，客户端还活着就不算闲置，它不等于「没敲命令就断」。`sshd -T` 把日志级别打成大写的 `INFO`
- 验证：已验 · dvwa · **FAIL**。`clientaliveinterval 0`（不超时）、`clientalivecountmax 3`、`loglevel INFO`

### 1.4 日志（4 项）

Debian 13 和 Kali 默认不装 rsyslog，日志只在 journald 里，没有 `/var/log/auth.log`。这一组按 journald 写，老系统（CentOS 7、Debian 12）用 rsyslog + logrotate，每条的说明里带一句。

#### L16 · 日志落盘　【中】

- 命令：`ls -ld /var/log/journal /run/log/journal 2>&1`
- 通过：`/var/log/journal` 存在
- 风险：只有 `/run/log/journal` 的话，日志只在内存里，机器一重启就没了。攻击者得手后重启一下，自己的登录和操作记录全清空
- 说明：`/etc/systemd/journald.conf` 里 `Storage=persistent` 才是持久化。老系统看 `systemctl is-active rsyslog`
- 验证：已验 · dvwa、Kali · 都是 **PASS**。`/var/log/journal` 存在。12-19 dvwa 手验证据 `baseline/raw/D11/dvwa-journald.txt`；12-21 `check.sh` 两台都 PASS，证据 `baseline/raw/D13/`

#### L17 · 内核审计有规则　【中】

- 命令：`sudo auditctl -l`
- 通过：列出规则，且有对 `/etc/passwd`、`/etc/shadow`、`/etc/sudoers` 的 `-w` 监控
- 风险：journald 只记谁登录过，不记谁改了 shadow。没有审计规则，加后门账号、改 sudoers 这些动作事后追不回来
- 说明：`auditctl: command not found` 是没装，`No rules` 是装了没配。两种都不过
- 验证：已验 · dvwa、Kali · 都是 **FAIL**。两台都没装 auditd，`auditctl` 不存在。12-19 dvwa 手验证据 `baseline/raw/D11/dvwa-journald.txt`；12-21 `check.sh`，证据 `baseline/raw/D13/`

#### L18 · 日志保留 ≥ 180 天　【中】

- 命令：`grep -vE '^\s*(#|$)' /etc/systemd/journald.conf /etc/systemd/journald.conf.d/* 2>/dev/null`
- 通过：有 `MaxRetentionSec=180day` 或更长，且 `SystemMaxUse` 大到装得下 180 天的量
- 风险：journald 默认按容量淘汰（文件系统的 10%，最多 4 GB），不按时间。日志量大的机器可能只留得下几周，出事后要查半年前的登录，查不到
- 说明：只剩一行 `[Journal]` 或没输出，都是全走默认值，也就是没配时间保留。老系统看 `/etc/logrotate.d/rsyslog` 里 `rotate` 的数字乘周期。`check.sh` 只判了 `MaxRetentionSec` 这一半，`SystemMaxUse` 要人看
- 验证：已验 · dvwa、Kali · 都是 **FAIL**。两台都没有设 `MaxRetentionSec`，全走默认值。12-19 dvwa 手验证据 `baseline/raw/D11/dvwa-journald.txt`；12-21 `check.sh`，证据 `baseline/raw/D13/`

#### L19 · 日志文件权限　【低】

- 命令：`stat -c '%a %U:%G %n' /var/log/journal /var/log/journal/*/* 2>&1`
- 通过：目录是 `2755 root:systemd-journal`，里面的日志文件是 `640 root:systemd-journal`，普通用户读不了内容
- 风险：日志人人可读，谁都能翻出别的用户敲过什么、哪个账号登录失败了几十次。横向移动之前的免费情报
- 说明：`2755` 里的 `2` 是 setgid 位，新建的文件自动归 `systemd-journal` 组。中间那层机器 ID 目录 Debian 默认是 `2755`，CIS 要求 `2750`；文件本身是 `640`，别人列得出文件名、读不了内容，所以这里拿文件权限算通过。通配符要写到两层（`*/*`），只写一层看到的都是目录，我就先写错了一次。L16 没过的话没有 `/var/log/journal`，这条无从谈起
- 验证：已验 · dvwa · **PASS**。目录 `2755`，文件都是 `640 root:systemd-journal`。证据 `baseline/raw/D11/dvwa-journald.txt`

### 1.5 服务（3 项）

#### L20 · 监听端口清单　【中】

- 命令：`sudo ss -tulnp`
- 通过：每个监听端口都说得出它是哪个服务、为什么该开；没有 23（telnet）、512–514（rlogin / rsh）、2049（NFS）、111（rpcbind）
- 风险：每个监听端口都是一个入口。开着没人管、没人更新的服务就是攻击面——dvwa 虚拟机那台 Apache 的旧版本告警，就是从 80 端口扫出来的
- 说明：`-t` TCP、`-u` UDP、`-l` 只看监听、`-n` 不解析成域名、`-p` 显示是哪个进程。`0.0.0.0` 和 `*` 是所有网卡都听，`127.0.0.1` 是只有本机能连
- 验证：已验 · Kali、dvwa · 都是 **PASS**。Kali 一个监听端口都没有。dvwa 监听着 tcp 的 22、80、3306、631 和 udp 的 5353、33194、59211，没有 telnet / rsh / NFS / rpcbind。其中 5353 是 avahi、631 是 cups，属于 L21 要看的「多余服务」，**还没对账**。2026-12-21 `check.sh`，证据 `baseline/raw/D13/`

#### L21 · 多余服务关闭　【中】

- 命令：`systemctl list-unit-files --state=enabled --type=service`
- 通过：没有业务不需要的服务（telnet、rsh、NFS、打印 cups、avahi 这类）
- 风险：telnet、rsh 明文传口令，抓包就看得见。装了没用的服务不打补丁，也没人看它的日志
- 说明：列出来的是开机会自启的服务，比「当前正在跑的」短，更好对账
- 验证：未验

#### L22 · 时间同步　【低】

- 命令：`timedatectl`
- 通过：`System clock synchronized: yes`，`NTP service: active`
- 风险：几台机器时间不一致，出了事把日志按时间拼起来时对不上。Kerberos 这类认证对时间偏差敏感，差多了直接认证失败
- 说明：Kali 用的是 `systemd-timesyncd`，老版本 Debian 和 RHEL 用 `chrony`，看哪一个在跑就行。dvwa 的时间现在是对的，但 RTC 还是 12-16 的时间，系统时间多半是 Guest Additions 从宿主机对过来的（这是推断，没查 VBoxService 的日志），不是 NTP，所以这一项照样不过
- 验证：已验 · dvwa · **FAIL**。`System clock synchronized: no`，`NTP service: inactive`

### 1.6 内核参数（3 项）

`sysctl` 读的是 `/proc/sys` 下的内核运行时参数。要写进 `/etc/sysctl.conf` 或 `/etc/sysctl.d/*.conf`，重启才不丢。

#### L23 · 转发、源路由、ICMP 重定向　【低】

- 命令：`sysctl net.ipv4.ip_forward net.ipv4.conf.all.accept_source_route net.ipv4.conf.all.accept_redirects net.ipv4.conf.all.send_redirects`
- 通过：四个都是 `0`（当路由器用的机器 `ip_forward` 才是 1）
- 风险：ICMP 重定向是「网关告诉主机走另一条路」。攻击者冒充网关发重定向，流量就被引到他那里过一遍。源路由让发包方自己指定路径，可以绕开防火墙
- 说明：`all` 是所有网卡的汇总。新网卡起来时用的是 `default` 那一份，也要看
- 验证：未验

#### L24 · SYN cookies、反向路径过滤、广播忽略　【中】

- 命令：`sysctl net.ipv4.tcp_syncookies net.ipv4.conf.all.rp_filter net.ipv4.icmp_echo_ignore_broadcasts`
- 通过：`tcp_syncookies = 1`、`rp_filter` 不是 `0`、`icmp_echo_ignore_broadcasts = 1`
- 风险：SYN flood 用假地址把半连接队列占满，机器就不再接受新连接，cookies 让内核不用为没完成的握手留状态。`rp_filter` 丢掉「来源地址不该从这个网卡来」的包，挡伪造源地址的反射攻击
- 说明：`rp_filter` 是 `1`（严格）或 `2`（宽松）都算过，`0` 才是关。我原先写「现在多是 `2`」，实测不对：2026-12-21 Kali 和 dvwa 两台都是 `0`
- 验证：已验 · Kali、dvwa · 都是 **FAIL**。两台都是 `tcp_syncookies=1`、`icmp_echo_ignore_broadcasts=1`、`rp_filter=0`，不过的是 `rp_filter`。2026-12-21 `check.sh`，证据 `baseline/raw/D13/`

#### L25 · 地址随机化、内核指针、dmesg　【中】

- 命令：`sysctl kernel.randomize_va_space kernel.kptr_restrict kernel.dmesg_restrict`
- 通过：`randomize_va_space = 2`、`kptr_restrict` ≥ `1`、`dmesg_restrict = 1`
- 风险：`randomize_va_space` 是 ASLR。关掉它内存布局固定，栈、堆、libc 的地址可预测，漏洞利用才好写——本地提权 exp 跑不起来时，第一件事就是看这个值。`kptr_restrict` 为 `0` 时普通用户能从 `/proc/kallsyms` 读到内核函数地址，`dmesg_restrict` 为 `0` 时普通用户能看内核日志，两个都是写 exploit 的原料
- 说明：多数发行版默认 `kptr_restrict` 和 `dmesg_restrict` 都是 `0`。`kptr_restrict = 1` 只挡普通用户，`2` 连 root 也挡
- 验证：已验 · Kali、dvwa · 都是 **FAIL**。两台 `randomize_va_space` 都是 `2`、`kptr_restrict` 都是 `0`；`dmesg_restrict` Kali 是 `0`、dvwa 是 `1`。2026-12-21 `check.sh`，证据 `baseline/raw/D13/`

---

## 2. Windows（10 项）

实验室里没有装好的 Windows 虚拟机，只下了 ISO，**这 10 项全部未验**。命令在 PowerShell 里跑，标了要管理员权限的先开「管理员 PowerShell」。

### 2.1 密码策略（2 项）

#### W01 · 口令复杂度与长度　【中】

- 命令：`secedit /export /cfg $env:TEMP\secpol.cfg; Select-String 'PasswordComplexity','MinimumPasswordLength','MaximumPasswordAge' $env:TEMP\secpol.cfg`
- 通过：`PasswordComplexity = 1`、`MinimumPasswordLength` ≥ 8、`MaximumPasswordAge` ≤ 90 且不是 0
- 风险：和 Linux 的 L03、L04 一样：没有要求就会有 `123456`，而且永远不用换
- 说明：这三项在组策略里叫「密码必须符合复杂性要求」「密码长度最小值」「密码最长使用期限」。`secedit /export` 导出的是本地安全策略，加了域的机器最终生效的是域策略
- 验证：未验

#### W02 · 账户锁定　【中】

- 命令：`net accounts`
- 通过：`锁定阈值` 3–5 次，`锁定持续时间` ≥ 10 分钟，两个都不是「从不」
- 风险：3389 对外开着又不锁定，RDP 就是无限次的猜口令入口
- 说明：Windows 默认「从不」
- 验证：未验

### 2.2 审计策略（2 项）

#### W03 · 审核策略　【中】

- 命令：`auditpol /get /category:*`
- 通过：「登录/注销」「账户登录」「账户管理」「策略更改」「权限使用」都是「成功和失败」；「对象访问」「详细追踪」至少记失败
- 风险：没开审核，安全日志里什么都没有。谁登录过、谁建了账号、谁提了权，事后都答不出
- 说明：Windows 默认的审核项很少，「无审核」的子类别越多，盲区越大。开了之后这些事件 ID 才会出现：4624 登录成功、4625 登录失败、4720 建账号、4728 加进安全组、7045 装服务
- 验证：未验

#### W04 · 安全日志容量　【中】

- 命令：`wevtutil gl Security | findstr /i "maxSize retention"`
- 通过：`maxSize` ≥ 268435456（256 MB）
- 风险：默认 20 MB 的安全日志，开了审核之后一两天就轮转一遍。攻击者多制造点登录失败，就能把真正的入侵记录冲掉
- 说明：`maxSize` 的单位是字节。Windows 只能按容量保留，要留满 6 个月得把日志转到别的机器上
- 验证：未验

### 2.3 RDP（3 项）

#### W05 · 要求网络级别认证（NLA）　【中】

- 命令：`reg query "HKLM\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp" /v UserAuthentication`
- 通过：`UserAuthentication    REG_DWORD    0x1`
- 风险：没有 NLA，连接在认证之前就能走进 RDP 协议栈深处。BlueKeep 这类「未认证就能打」的漏洞打的正是这一段，未登录的探测和截图也从这里来
- 说明：`UserAuthentication` 这个键就是组策略里的「要求使用网络级别身份验证进行远程连接」
- 验证：未验

#### W06 · 可远程登录的账号受限　【中】

- 命令：`net localgroup "Remote Desktop Users"`
- 通过：组里只有运维需要的账号，没有普通用户和共享账号
- 风险：RDP 权限给宽了，任何一个口令弱、被钓鱼过的普通账号都成了进桌面的入口
- 说明：Administrators 组本身就能远程登录，所以本机 Administrators 里的人也要对账
- 验证：未验

#### W07 · 不用的 RDP 关掉　【高】

- 命令：`reg query "HKLM\SYSTEM\CurrentControlSet\Control\Terminal Server" /v fDenyTSConnections`
- 通过：`0x1`（已禁用）。必须开的话是 `0x0`，并且防火墙只对运维网段放行 3389
- 风险：3389 对全网开放是勒索软件最常见的入口，爆破或买到的账号进去，直接登录桌面加密文件。改默认端口只是降噪，不算加固
- 说明：`fDenyTSConnections` 是 1 表示「禁止连接」，和直觉相反
- 验证：未验

### 2.4 SMB（2 项）

#### W08 · SMBv1 关闭　【高】

- 命令：`Get-WindowsOptionalFeature -Online -FeatureName SMB1Protocol | Select FeatureName,State`
- 通过：`State` 是 `Disabled`
- 风险：SMBv1 是 2017 年「永恒之蓝」（MS17-010）的入口，WannaCry 靠它几小时传遍全球。它只为十几年前的老系统兼容而存在，没有理由还开着
- 说明：要在管理员 PowerShell 里跑。Win10 1709 以后默认不装，从老版本升上来的机器可能还留着
- 验证：未验

#### W09 · 禁止匿名访问　【中】

- 命令：`reg query "HKLM\SYSTEM\CurrentControlSet\Control\LSA" | findstr /i "RestrictAnonymous"`
- 通过：`RestrictAnonymous` 和 `RestrictAnonymousSam` 都是 `0x1`
- 风险：不限制的话，不需要任何凭据就能连上 IPC$（空会话），把用户名、组、共享、域信息列出来。有了用户名清单，下一步就是喷洒口令
- 说明：`RestrictAnonymous` 对应组策略里的「可匿名访问的共享」，`RestrictAnonymousSam` 对应「可匿名访问的 SAM 账户」
- 验证：未验

### 2.5 共享（1 项）

#### W10 · 共享清单　【中】

- 命令：`net share`
- 通过：没有业务之外的共享；`C$`、`ADMIN$`、`IPC$` 这类管理共享已关闭，或确认只有管理员能用
- 风险：共享权限设宽，敏感文件直接能读。勒索软件进了第一台机器后，顺着共享把能碰到的文件全加密
- 说明：名字带 `$` 的是隐藏的管理共享，资源管理器里看不见，`net share` 里才列出来
- 验证：未验

---

## 3. 上机验证记录

跑一条记一行。原始输出另存在 `baseline/raw/`，这里只放结论和证据所在。

**dvwa（陪练经通道取证，2026-12-19，用户还没读）**

| 编号 | 结果 | 一句话结论 | 证据 |
|---|---|---|---|
| L11 | FAIL | root 可以用密钥直接 SSH 登录（`without-password`） | `baseline/raw/D11/dvwa-ssh.txt` |
| L12 | FAIL | 口令认证开着 | 同上 |
| L13 | FAIL | 单个连接可以连错 6 次 | 同上 |
| L14 | FAIL | X11 转发、端口转发、agent 转发都开着 | 同上 |
| L15 | FAIL | 会话不超时，日志级别是 `INFO` | 同上 |
| L16 | PASS | 日志落在 `/var/log/journal`，重启不丢 | `baseline/raw/D11/dvwa-journald.txt` |
| L17 | FAIL | `auditd` 没装 | 同上 |
| L18 | FAIL | 全走默认值，没按时间保留 | 同上 |
| L19 | PASS | 日志文件都是 `640 root:systemd-journal` | 同上 |
| L22 | FAIL | 没开时间同步 | 同上 |

**Kali（用户亲手跑）**

| 编号 | 结果 | 一句话结论 | 证据 |
|---|---|---|---|
| L01 | PASS | 没有口令字段为空的账号 | `baseline/raw/D11/kali-用户终端.md`。用户贴回「没输出」，sudo 日志里有这条命令为证 |
| L02 | PASS | UID 为 0 的账号只有 root | 同上 |
| L10 | PASS | 40 个带 SUID / SGID 的文件，全在系统目录下 | `baseline/raw/D11/kali-suid.txt`，文件原样 |
| L12 | FAIL | 口令认证开着；sshd 没开，现在打不进来 | `baseline/raw/D11/kali-ssh-passwordauth.png` |

**两台 · `check.sh` v1（2026-12-21，用户亲手跑）**

Kali 上在本机跑。dvwa 上先用 `scp` 把脚本拷过去，再 `ssh -t dvwa@192.168.56.101 sudo bash check.sh --json d13.json`。两台都是 `PASS 5 项，FAIL 10 项`，PASS / FAIL 逐项相同，不同的只在说明里的实际值。证据在 `baseline/raw/D13/`：Kali 是 `kali.txt`、`kali.json`；dvwa 是 `dvwa.json`（用户那次的输出）和 `dvwa-check.txt`（陪练随后补的一份文字表，结果相同）。

| 编号 | Kali | dvwa | 说明里不同的地方 |
|---|---|---|---|
| L01 | PASS | PASS | |
| L02 | PASS | PASS | |
| L04 | FAIL | FAIL | 都是 `99999` |
| L05 | FAIL | FAIL | 都是装了模块、没有引用它的行 |
| L06 | FAIL | FAIL | |
| L07 | FAIL | FAIL | 都是 3 行注释 |
| L09 | PASS | PASS | 都是 `640` |
| L11 | FAIL | FAIL | Kali 写 `prohibit-password`，dvwa 写 `without-password` |
| L12 | FAIL | FAIL | 都是 `passwordauthentication=yes` |
| L16 | PASS | PASS | |
| L17 | FAIL | FAIL | 都没装 |
| L18 | FAIL | FAIL | 都没设 |
| L20 | PASS | PASS | Kali 没有监听端口；dvwa 有 7 个 |
| L24 | FAIL | FAIL | 都是 `rp_filter=0` |
| L25 | FAIL | FAIL | Kali 两个不过，dvwa 一个 |

`kali-run1.txt`、`kali-run1.json` 是修正前的第一次运行，L11、L12、L20 三行是错的，留着当证据；错在哪、怎么查出来的见 `log/D13.md`。
