# 环境清单

> 建档：2026-12-03（D1 前置准备日）
> 主机：Windows 11 专业版 26300 · Ryzen 7 9800X3D 8C/16T · 32 GB
> 原则：所有靶场只走 `192.168.56.0/24` 仅主机网段，不接物理网卡

## 1. 主机

| 项 | 值 |
|---|---|
| OS | Windows 11 专业版 build 26300 |
| CPU | AMD Ryzen 7 9800X3D，8 核 16 线程，SVM 已开 |
| 内存 | 32 GB |
| 显卡 | NVIDIA 621.40 |
| 磁盘 | C: 930 GB（空闲 805 GB）· D: 1863 GB（空闲 814 GB） |
| 磁盘规划 | ISO 和虚拟机都放 D 盘 |

## 2. 虚拟化与容器层

| 组件 | 版本 | 备注 |
|---|---|---|
| Oracle VirtualBox | 7.2.22 | 默认机器目录已改到 `D:\Dev\Labs\VMs` |
| Docker Desktop | 4.99.0（engine 29.9.3，compose v5.7.0） | WSL2 后端，可用 16 vCPU / 15.2 GB |
| WSL | 3.0.5 | 只有 `docker-desktop` 一个发行版 |
| Git | 2.56.1 | 2026-12-03 装，`C:\Program Files\Git` |

> **Hyper-V 已开启**（Docker 的 WSL2 需要），VirtualBox 因此走 Windows Hypervisor 平台后端，比纯 VT-x 略慢但稳定。
> 所以**不装 VMware Workstation**：两套虚拟化抢同一个后端，只会互相拖慢。

## 3. 网段

`192.168.56.0/24` — VirtualBox Host-Only，仅主机内部可达。

> ⚠️ 这个网段的 **DHCP 服务器是关闭的**，四台机器全部手工静态配 IP。任何一台设成"自动获取"都会永远卡在 `connecting (getting IP configuration)`。

| IP | 机器 | 说明 |
|---|---|---|
| .1 | 宿主 | VirtualBox Host-Only Ethernet Adapter |
| .101 | dvwa | Debian 13 + Apache + PHP 8.4 + MariaDB |
| .102 | DC-1 | VulnHub 黑盒，Drupal 7 |
| .103 | kali | 攻击机 eth1；eth0 是 NAT 出口 |

## 4. 三台虚拟机

| 名称 | 系统 | 规格 | 网卡 | 账号 | 快照 | 用途 |
|---|---|---|---|---|---|---|
| kali-linux-2026.3-virtualbox-amd64 | Kali 2026.3 | 8 GB / 4C | NAT + Host-Only | kali/kali | `lab-ready` | 攻击机，主力终端 |
| dvwa | Debian 13 | 3 GB / 2C | NAT + Host-Only | dvwa/dvwa1234（root 同密码） | `lab-ready` | DVWA 漏洞练习 |
| DC-1 | VulnHub DC-1 | 1 GB / 1C | 仅 Host-Only | 无（黑盒） | `dc1-clean` | 完整渗透流程练习 |

> Kali 的 VM 目录不在 `D:\Dev\Labs\VMs`，而是 `D:\Dev\Kali\kali-linux-2026.3-virtualbox-amd64`（导入早于“默认机器目录改到 D:\Dev\Labs\VMs”）。找不到 Kali 的 `.vbox` 就去这个路径，别以为虚拟机丢了。

## 5. 端口转发（宿主 → 靶场）

| 宿主 | 目标 | 用途 |
|---|---|---|
| 127.0.0.1:8080 | dvwa:80 | 宿主浏览器直接开 DVWA |
| 127.0.0.1:2222 | dvwa:22 | `ssh -i D:\Dev\Labs\ssh\lab_key -p 2222 dvwa@127.0.0.1` |
| 127.0.0.1:2223 | kali:22 | 目前 `kex_exchange_identification` 会断，见 §7；改用 guestcontrol |
| 0.0.0.0:8082 | pikachu-web（Docker） | Kali 里用 `http://192.168.56.1:8082/` |

## 6. 日常命令

```powershell
$vb = 'C:\Program Files\Oracle\VirtualBox\VBoxManage.exe'

# 起靶场（无界面）
& $vb startvm dvwa --type headless
& $vb startvm DC-1 --type headless

# 关靶场
& $vb controlvm dvwa acpipowerbutton
& $vb controlvm DC-1 acpipowerbutton

# 快照回滚（练废了）
& $vb snapshot dvwa restore dvwa-ready
& $vb snapshot DC-1 restore dc1-clean

# 从 Kali 里找靶机
sudo arp-scan -I eth1 -l
sudo netdiscover -r 192.168.56.0/24
```

## 7. 已知限制（踩过，别再踩）

- **Host-Only 没有 DHCP**（`VBoxManage list hostonlyifs` 里 `DHCP: Disabled`）。所有机器必须静态配 IP。
- **NetworkManager 的 `ipv6.method=auto` 会让连接卡在 `connecting (getting IP configuration)`**——隔离网段上没有 IPv6 可等。Kali 和 dvwa 的 profile 都已改成 `ipv6.method link-local`，**这是根治项**。
- **NM 还会把连接标成 `active` 却根本不加地址**——2026-12-05 查清根因，不是 profile 丢、也不是网卡坏：**NetworkManager 1.58 的 IPv4 ACD（地址冲突检测）会永久挂在 `acd pending`，地址永远不写进内核**，而激活流程照样一路走到 `activated`。`nmcli con up` 是空操作，`con down/up` 也救不回来。**根治：两个 profile 都设 `ipv4.dad-timeout=0`（已设，重启验证通过）**；兜底才是 `ip addr add`。
  - 命中特征：`nmcli device status` 显示 connected，但 `ip -4 addr` 是空的
  - 确认命令：`journalctl -u NetworkManager | grep acd` —— 只有 `acd pending`、后面没有 `success`，就是这个病
  - 另一条旁证：`journalctl -u NetworkManager` 里 l3cfg 只登记 `ip6-address`，**一个 `ip4-address` 对象都没有**，说明 NM 压根没打算加
- **判断网络状态永远以 `ip -4 addr` 为准**，别信 `nmcli device status` 的 "connected"。
- **Kali ping 不通宿主 `.1`** 是 Windows 防火墙拦入站 ICMP，不是故障（DVWA 的 `.101` 能通才说明网段没问题）。要验证宿主可达性用 TCP：`curl http://192.168.56.101`。真要打通 ICMP 得在宿主加防火墙规则，W4 做域渗透前再处理。
- **dvwa 已做开机自愈**：`lab-nics.service`（`/usr/local/bin/lab-nics-up.sh`），等 35 秒检查、必要时 down/up、最后 `ip addr` 兜底。断电重启验证过零干预。
- **Kali 没有保留兜底单元**：同样的单元在 Kali 上开机时文件会被清成 0 字节（systemd 因此报 masked），原因未查明。**别再用“兜底单元 + 定时 `ip addr add`”这条路**——2026-12-05 把根因坐实成 ACD 卡死后，靠 `ipv4.dad-timeout=0` 根治，重启验证通过（见上一条）。文件被清成 0 字节这个现象本身仍未解释，同一个目录下的 `/etc/NetworkManager/conf.d/99-lab-unmanaged.conf` 也是 0 字节。
- **360 的信任区读不出来**（存加密库）。EICAR 行为测试无结论——它的实时监控不是"写即查"模式，对照组也没被拦。信任区是否生效只能在 360 界面里确认。真正要防的是**主动防御**对 lsass 读取这类行为的拦截，W4 那两天建议临时退出。
- **网卡命名两套**：Kali 是 `eth0/eth1`（内核参数 `net.ifnames=0`），dvwa 是 `enp0s3/enp0s8`（可预测命名）。写脚本时 `ifname` 别照抄，抄错就是"脚本跑了但没生效"。
- **图形界面在 vt7**。X 启动带 `-novtswitch`，一旦被留在 tty1，控制台里 `sudo chvt 7`（或点一下 VM 窗口再按 `Ctrl+Alt+F7`）就回来。
- `journalctl` 里的 `vmwgfx ... unsupported hypervisor` 是 Hyper-V 共存导致的告警，DRM 照样能用，**可以忽略**；真黑屏了再把显示控制器换成 VBoxSVGA。
- Guest Additions **是装了的**（7.2.16），`VBoxManage guestcontrol` 能免 SSH 直接跑命令——这是目前最稳的通道。
- Kali 走 NAT 转发 `127.0.0.1:2223` 时 SSH 会 `kex_exchange_identification` 断开，别指望它。
- dvwa 的 `.101` 丢了：`sudo nmcli con mod lab-hostonly ipv4.method manual ipv4.addresses 192.168.56.101/24` 然后 `con up`。
- 靶机拿到 `10.0.2.x` 而不是 `192.168.56.x` → 网卡被设成 NAT 了，改回 host-only。
- **360 安全卫士 + 主动防御在跑，Defender 已被顶掉。** 打 Web、导 lsass 前把 `D:\Dev` 和 Docker 数据目录加白名单，W4 那两天退出 360。
- Docker 默认吃 15.2 GB；W4 要同时开三台 VM 时先关 Docker，或写 `%UserProfile%\.wslconfig` 限到 8 GB。

## 8. 与 8 周计划 §5 的差异

| 计划要求 | 实际 | 原因 |
|---|---|---|
| VMware Workstation / VirtualBox | 只用 VirtualBox | 已装且三台机都建好了；Hyper-V 在跑，不必再引入 VMware |
| Kali Linux | 已导入 2026.3 | 省掉一天装系统时间 |
| Windows Server 2019/2022 评估版 | 已下 2022 评估版（5.41 GB） | W4（12-28）搭域控用 |
| Windows 10/11 评估版 | 已下 Win10 21H2 评估版（5.19 GB） | W6（01-11）应急用；Win11 企业版直链未取到 |
| Vulhub | 已 clone 到 `D:\Dev\vulhub` | 工具本体不进本仓库；本仓库 `vulhub/` 放自写笔记 |
| JDK 8/11、Go | 暂不装 | W3 做 ysoserial 时在 Kali 里装 openjdk-8 即可 |

## 9. 待办

- [x] Pikachu（Docker，`D:\Dev\pikachu`，端口 8082）—— 2026-12-03 建好
- [x] Windows Server 2022 评估版 ISO —— 5.41 GB，已校验（§11）
- [x] Windows 10 21H2 评估版 ISO —— 5.19 GB，已校验（§11）
- [ ] Shiro 环境（`vulhub/shiro/CVE-2016-4437`，D1 B 块）
- [ ] 把 `D:\Dev` 加进 360 白名单
- [x] Kali 两个 profile 设 `ipv4.dad-timeout=0` —— 2026-12-05 修 NM 1.58 的 ACD 卡死，重启验证通过

## 10. 靶场清单

| 靶场 | 形态 | 地址 | 状态 |
|---|---|---|---|
| DVWA | VirtualBox VM（Debian 13） | `http://192.168.56.101/dvwa` / `http://127.0.0.1:8080/dvwa` | ✅ 可打 |
| Pikachu | Docker Compose（`D:\Dev\pikachu`） | `http://127.0.0.1:8082/`，Kali 用 `http://192.168.56.1:8082/` | ✅ 可打 |
| DC-1 | VulnHub 黑盒 VM | `http://192.168.56.102` | ✅ 可打（黑盒，无账号） |
| Shiro-550 | Vulhub 容器（`vulhub/shiro/CVE-2016-4437`） | `http://127.0.0.1:8081/` | ✅ `deleteMe` 指纹命中 |
| Vulhub | Docker（155 个 CVE 环境） | 按需 `docker compose up -d` | ✅ 待逐个起（W3 用 6 个） |

> Shiro 用 8081 而不是默认的 8080：dvwa 虚拟机的 NAT 转发占了宿主 `127.0.0.1:8080`。覆盖写在 `vulhub/shiro/CVE-2016-4437/docker-compose.override.yml`，用 `ports: !override` 才能真的替换（默认是追加合并）。

**分工记忆**：要「一个端口」的靶场用 Docker，要「一台完整机器」的靶场用 VM。

## 11. 系统镜像归档（`D:\Dev\Labs\iso\`）

| 文件 | 字节数 | 大小 | SHA256 |
|---|---|---|---|
| `SERVER2022_EVAL_zh-cn.iso` | 5,807,689,728 | 5.41 GB | `e8964c25d7b8766ef973787479c1cc55378bfe4f1acb7b0233713a4a52b3a736` |
| `WIN10_21H2_EVAL_zh-cn.iso` | 5,577,336,832 | 5.19 GB | `73b9c6dc045a75bda16b786819eecc390a405bbb447f9d3c2984853bebfb410c` |

**来源**：微软 Evaluation Center 官方直链（`software-download.microsoft.com`）。没有用 MSDN/itellyou——那站只给 ed2k 链接，需要电驴/迅雷客户端；官方直链是同一份原版镜像，支持断点续传。

**校验三件套**：① 字节数与服务器 `Content-Length` 完全一致；② 偏移 `0x8001` 读到 ISO9660 魔数 `CD001`；③ 上表 SHA256。

**评估期**：Server 2022 = 180 天，Win10 21H2 = 90 天。8 周（56 天）都在期内。

## 12. 快照

| 机器 | 快照 | 含义 |
|---|---|---|
| Kali | `clean-install` | 官方镜像原样，网卡未配 |
| Kali | **`lab-ready`** | **D1 起点**：eth0 `10.0.2.15` + eth1 `192.168.56.103` |

> ⚠️ Kali 的 `lab-ready` 快照打在 2026-12-03，**早于 `ipv4.dad-timeout=0` 这次修复**。现在回滚快照等于把 NM 的 ACD 毛病一起回滚，所以下次开 Kali 第一件事：确认 `ip -4 addr` 有两个地址，没有就重新打一个 `lab-ready-2` 快照。
| dvwa | `dvwa-ready` | 刚装好 DVWA 时的状态 |
| dvwa | **`lab-ready`** | **D1 起点**：`.101` 静态 + 开机自愈单元 + Apache/MariaDB |
| DC-1 | `dc1-clean` | 黑盒初始态 |

练废了就地回滚：

```powershell
$vb = 'C:\Program Files\Oracle\VirtualBox\VBoxManage.exe'
& $vb snapshot 'kali-linux-2026.3-virtualbox-amd64' restore lab-ready
& $vb snapshot dvwa restore lab-ready
& $vb snapshot DC-1 restore dc1-clean
```
