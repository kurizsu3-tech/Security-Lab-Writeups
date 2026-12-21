# baseline/raw · 原始证据索引

> 2026-12-19（周六，补做 D11、D12）起，12-20 续，12-21 D13

| 文件 | 机器 | 内容 | 谁跑的 | 怎么跑的 |
|---|---|---|---|---|
| `D11/dvwa-ssh.txt` | dvwa | L11–L15 的原始输出；`---net` 段是当时的网卡状态 | 陪练 | VBoxManage guestcontrol，root，全部只读命令 |
| `D11/dvwa-journald.txt` | dvwa | L16–L19、L22 的原始输出；末尾是 L19 改了命令之后的补跑 | 陪练 | 同上 |
| `D11/dvwa-network.txt` | dvwa | dvwa 从保存状态恢复后拿不到 IPv4 地址的诊断 | 陪练 | 同上 |
| `D12/dvwa-mariadb.txt` | dvwa | M01–M05 的原始输出，含三次补跑 | 陪练 | 同上，只读查询（SELECT / SHOW） |
| `D11/kali-用户终端.md` | Kali | 用户亲手跑的各项，从会话抄录。**不是文件原样** | 用户 | Kali 桌面终端 |
| `D11/kali-suid.txt` | Kali | L10 的原样输出，40 行 | 用户 | 命令末尾加 `\| tee ~/suid.txt` 存成文件，陪练经通道 `copyfrom` 取回 |
| `D11/kali-ls-sudo.png` | Kali | `ls -l /usr/bin/sudo` 的终端截图（验证 sudo 的 SUID 位，不在 50 项里） | 用户 | 截图 |
| `D11/kali-ssh-passwordauth.png` | Kali | L12 的终端截图 | 用户 | 截图 |
| `D11/kali-sudo-log.txt` | Kali | sudo 日志，用户跑过的每条 sudo 命令的时间戳 | 陪练 | guestcontrol，kali 账号，只读 |
| `D13/kali-run1.txt`、`D13/kali-run1.json` | Kali | `check.sh` 修正前的第一次运行。15 行里 L11、L12、L20 三行是错的，留着当证据 | 用户 | `sudo bash check.sh --json … \| tee …`，陪练经通道 `copyfrom` 取回，MD5 两边一致 |
| `D13/kali-diag-sshd.sh`、`D13/kali-diag-sshd.txt` | Kali | 陪练写的只读诊断脚本，和它的输出：同一条 `sshd -T`，在 Kali 上关键字首字母大写 | 用户跑脚本 | `sudo bash diag-sshd.sh`，输出写进文件，陪练 `copyfrom` 取回 |
| `D13/kali.txt`、`D13/kali.json` | Kali | 修正版在 Kali 上的运行结果，15 行全对 | 用户 | 同 `kali-run1` |
| `D13/dvwa.json` | dvwa | 用户从 Kali 经 ssh 在 dvwa 上跑的结果 JSON | 用户 | 先 `scp` 把脚本拷过去，再 `ssh -t dvwa@192.168.56.101 sudo bash check.sh --json d13.json`，陪练 `copyfrom` 取回 |
| `D13/dvwa-check.txt` | dvwa | 同一份脚本在 dvwa 上的文字表，开头几行 `#` 是陪练加的说明 | 陪练 | guestcontrol，root，`bash /home/dvwa/check.sh` |

**约定**

- 陪练取的文件，开头几行 `#` 是陪练加的说明（取证时间、方式），之后是通道的原样输出，只去掉了 CR
- 段首的 `---XX` 是 `os.md`、`middleware.md` 里的编号
- dvwa 的 D11、D12 这几份是**陪练取的证，用户还没读**；D13 里 `kali-run1`、`kali`、`kali-diag-sshd`、`dvwa` 这几份是用户亲手跑出来的
- Kali 的各项由用户亲手跑。用户贴文本的，原样抄进 `kali-用户终端.md`；用户贴截图的，截图存进来，再把里面的输出抄进同一个文件。能存文件的命令，让用户在末尾加 `| tee ~/文件名`，陪练经通道 `copyfrom` 取回，这样证据是文件原样。用户只回「如你所说」而不贴输出的，照实写成「用户确认与预期一致」。**12-21 起默认走 `tee` 存文件**：用户打字费劲、爱发截图，而截图不一定送得到（12-21 有一张就没收到）；终端还会把连续的 `-` 画成实线，截图里看不出 `----` 那行
- 带 sudo 的命令，事后从 Kali 的 sudo 日志取旁证（`kali-sudo-log.txt`）。Kali 的时钟比宿主机慢 13 小时，日志里的时间要加 13 小时才是北京时间。慢的原因 12-21 查清了：时区设成了 EST（美东）
- `D12/dvwa-mariadb.txt` 里没有口令哈希：M01 只取了「口令是否为空」这一列。补跑里的 `priv` JSON 是 `mariadb.sys` 一个账号的，它的口令字段本来就是空的
