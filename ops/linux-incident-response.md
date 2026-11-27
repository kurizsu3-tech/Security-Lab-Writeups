# Linux 主机入侵排查 SOP

一份按「发现 → 隔离 → 取证 → 清除 → 加固」顺序排的排查手册，命令可以直接照抄。

定位说明：这是**流程与命令清单**，不是案例复盘。我在本地虚拟机（CentOS / Ubuntu）上把每条命令跑过一遍，确认输出含义和坑；真实应急现场的判断依赖日志完整性和业务上下文，这份文档只解决「从哪下手、先看什么」。

> 适用：Web 服务器（Nginx / Apache + PHP / Java）被挂 webshell、被挖矿、被勒索，或客户说「服务器 CPU 跑满 / 网站被跳转 / 发现奇怪文件」时的第一轮响应。

---

## 0. 先做三件事（顺序别错）

1. **别急着重启**。内存里的进程、网络连接、命令行参数一重启就没了；勒索场景重启还可能触发二次加密。
2. **先确认授权和范围**。谁报的、哪台机器、业务能不能停、能不能断网——写进工单再动手。
3. **留证据**。动手前对 `ps`、`ss`、`lsof`、`crontab` 各存一份快照，带时间戳：

```bash
mkdir -p /tmp/ir-$(date +%F-%H%M) && cd /tmp/ir-$(date +%F-%H%M)
ps auxf > ps.txt; ss -antp > ss.txt; lsof -i -n -P > lsof.txt
crontab -l > crontab.txt 2>/dev/null; systemctl list-units --type=service > svc.txt
```

---

## 1. 发现：先看异常，别先删东西

### 1.1 进程

```bash
ps auxf --sort=-%cpu | head -30      # 谁在吃 CPU
pstree -p | head -50                # 看父子关系：nginx/apache 不应该有 bash/sh 子进程
ls -l /proc/<pid>/exe               # 进程真实路径（可能被删但仍在跑：显示 deleted）
cat /proc/<pid>/cmdline | tr '\0' ' '   # 完整命令行，挖矿常带矿池地址
```

重点看三处：
- **父进程异常**：`nginx → sh → ./kdevtmpfsi` 这种链路基本就是被拉起的马。
- **路径异常**：从 `/tmp`、`/dev/shm`、`/var/tmp` 启动的进程。
- **名字伪装**：`kdevtmpfsi`、`kinsing`、`sysupdate`、`dbus-daemon`（真 dbus 不在业务机上）。

### 1.2 网络连接

```bash
ss -antp | grep -v ':22 '
ss -antp | awk '{print $5}' | cut -d: -f1 | sort | uniq -c | sort -rn | head
```

- 外联到非常见端口（3333、5555、14444、矿池 3333/7777/9999）→ 挖矿。
- 长期 ESTABLISHED 到境外 IP、且进程是 php-fpm → 大概率 webshell 回连。

### 1.3 持久化（这是最容易漏的一步）

```bash
# 用户级
for u in $(cut -d: -f1 /etc/passwd); do echo "== $u"; crontab -l -u $u 2>/dev/null; done
# 系统级
cat /etc/crontab; ls -l /etc/cron.*/ /etc/cron.d/; ls -l /var/spool/cron/
# systemd 定时器与自启服务
systemctl list-timers --all
systemctl list-unit-files --state=enabled | grep -v -E 'ssh|network|crond|rsyslog'
# 开机脚本
cat /etc/rc.local 2>/dev/null; ls -l /etc/profile.d/; tail -5 ~/.bashrc ~/.bash_profile
```

挖矿几乎都靠 crontab 或 systemd 拉起，**只杀进程不清计划任务，五分钟就复活**。

### 1.4 账号与登录

```bash
awk -F: '$3==0{print}' /etc/passwd          # 除 root 外还有 UID 0 的直接标红
last -20; lastb -20                          # 登录成功/失败记录
grep -E 'Accepted|Failed password' /var/log/secure | tail -50    # CentOS
grep -E 'Accepted|Failed password' /var/log/auth.log | tail -50  # Ubuntu
stat /etc/shadow                             # 看修改时间是否与案发时间吻合
```

### 1.5 文件落地

```bash
# 案发时间前后 7 天新增/修改的文件，排除系统目录
find /var/www /tmp /var/tmp /dev/shm /home -type f -mtime -7 2>/dev/null | head -100
# 最近被改的 php 文件（网站目录）
find /var/www -name '*.php' -mtime -30 -printf '%TY-%Tm-%Td %TH:%TM  %p\n' | sort | tail -30
# 提权痕迹
find / -perm -4000 -type f 2>/dev/null
```

判断文件「新不新」不要只看 `ls`，看三个时间：

```bash
stat 可疑文件   # Modify(内容) / Change(元数据) / Access(访问)
```

攻击者常用 `touch -r` 把 mtime 改回正常值，但 **ctime 改不了**——`Change` 时间晚于同目录其他文件，就是可疑点。

### 1.6 日志

```bash
# Web 访问日志里找 webshell 命中
grep -E '(eval|assert|base64|cmd=|shell|pass=)' /var/log/nginx/access.log | tail -50
# 按请求体长度排序，异常长的 POST 往往是加密马
awk '{print length($0), $0}' /var/log/nginx/access.log | sort -rn | head -20
journalctl --since "2026-11-20" --until "2026-11-27" -p err
```

---

## 2. 特征速查（一眼判断是哪类）

### webshell

| 维度 | 特征 |
|---|---|
| 文件 | 体积小（几 KB）、时间戳最新、权限常为 644 但属主是 www-data、文件名像 `1.php`/`shell.php`/`.php.jpg` |
| 内容 | `eval(`、`assert(`、`base64_decode(`、`gzinflate(`、`str_rot13(`、`$_POST[` 直接拼接、`preg_replace` 带 `/e` |
| 冰蝎 | 请求体为 AES 加密二进制、固定 `User-Agent`（如 `Mozilla/5.0 ...` 但长度异常）、POST 无常规参数名 |
| 哥斯拉 | Cookie 或参数中有固定特征串、响应体为 base64 后 XOR |
| 一句话 | `<script language="php">@eval($_POST['x']);</script>` |

```bash
grep -rnE 'eval\(|assert\(|base64_decode\(|gzinflate\(|str_rot13\(|create_function\(' /var/www --include='*.php' | head -50
```

### 挖矿

CPU 单核跑满、进程名伪装、`/tmp` 下有可执行文件、外联矿池域名（`pool.minexmr.com`、`xmr.*`）、常由 Redis 未授权 / ThinkPHP RCE / Weblogic 打进来。

### 勒索

文件后缀被改（`.locked`、`.encrypted`、`.phobos`）、目录里有勒索信（`README.txt`、`HOW_TO_DECRYPT`）、`vssadmin delete shadows` 执行记录。

处置要点：**立即隔离但不要关机**、保留内存、先查投放时间点与入口（Email 网关 / RDP / VPN 弱口令）、再用 [No More Ransom](https://www.nomoreransom.org/) 匹配家族尝试解密。

---

## 3. 隔离

- 网络层：交换机端口 shutdown 或 `iptables -I INPUT -j DROP`（保留 22 端口给取证机，加白名单）。
- 保留一条带外通道（堡垒机 / 带外管理口），别把远程取证的路一起断了。
- 虚拟机场景先打快照，再做任何删改。
- 通知业务方：隔离意味着业务中断，谁批准、几点恢复，写清楚。

---

## 4. 取证

```bash
# 内存（优先，断电即失）
avml /evidence/mem.lime            # Linux 推荐；或 LiME 模块
# 磁盘镜像
dd if=/dev/sda of=/evidence/disk.img bs=4M status=progress
# 校验
sha256sum /evidence/* > /evidence/hash.txt
# 关键目录打包（比整盘快，够复盘用）
tar -czf /evidence/www-$(date +%F).tar.gz /var/www /etc/cron.d /var/spool/cron
```

取证三条纪律：
1. 先只读挂载或镜像，**不要在原始磁盘上做删除、清理**。
2. 每个动作记时间、记命令、记输出，最后能还原成时间线。
3. 证据文件算哈希并留底，报告里要能对应上。

---

## 5. 清除

按这个顺序，别跳步：

1. 停进程：`kill -9 <pid>`，再从 `ps`/`ss` 确认没有残留。
2. 清持久化：`crontab -r -u <user>`、删 `/etc/cron.d/*` 可疑文件、`systemctl disable --now <unit>`。
3. 删文件：`rm -f` 落地马、临时目录二进制；Web 目录先打包备份再删，便于比对。
4. 删账号：`userdel -r <user>`、恢复被改的 `/etc/passwd`、`/etc/shadow`、`~/.ssh/authorized_keys` 里的陌生公钥。
5. 修入口：这才是根因——上传点没做白名单、框架版本有 RCE、Redis 未授权、弱口令。**只清马不修入口，一周内必然复发。**

---

## 6. 加固

| 项 | 动作 |
|---|---|
| 口令 | 全量重置（业务账号、数据库、SSH、后台） |
| 补丁 | 框架 / 中间件升级到修复版（ThinkPHP、Shiro、Fastjson、Weblogic） |
| 暴露面 | 关闭外网 Redis / 数据库端口，管理后台加 IP 白名单 |
| 权限 | Web 目录去执行权限（`chmod -R a-x`），上传目录禁止解析 |
| 日志 | 留存 ≥ 6 个月（等保 2.0 要求），接入集中日志 |
| 监控 | 加 CPU 异常、外联矿池域名、webshell 关键字告警 |
| 复查 | 7 天后回扫一遍持久化位置（crontab / systemd / 启动脚本） |

---

## 交付物

一次完整的应急，最终要交出去的是这几样，别只交一句「已经清理干净」：

- 事件时间线（首次入侵时间、发现时间、处置时间）
- 入口与影响范围（哪台、哪个漏洞、有没有横向）
- 证据清单（文件路径 + 哈希）
- 处置动作记录
- 加固建议与复查结果

---

## 参考

- 等保 2.0 三级「安全运维管理」中对日志留存与事件处置的要求
- No More Ransom（勒索解密）：https://www.nomoreransom.org/
- 本仓库 Pikachu / DVWA 目录里的 webshell 上传与文件包含复现，可作为「入口是怎么被打进来的」的对照材料

> 仅用于已获授权的排查与学习环境。未经授权对他人主机执行上述操作可能构成犯罪。
