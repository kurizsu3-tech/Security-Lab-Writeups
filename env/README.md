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

| IP | 机器 | 说明 |
|---|---|---|
| .1 | 宿主 | VirtualBox Host-Only Ethernet Adapter |
| .101 | dvwa | Debian 13 + Apache + PHP 8.4 + MariaDB |
| .102 | DC-1 | VulnHub 黑盒，Drupal 7 |
| .103 | kali | 攻击机 eth1；eth0 是 NAT 出口 |

## 4. 三台虚拟机

| 名称 | 系统 | 规格 | 网卡 | 账号 | 快照 | 用途 |
|---|---|---|---|---|---|---|
| kali-linux-2026.3-virtualbox-amd64 | Kali 2026.3 | 8 GB / 4C | NAT + Host-Only | kali/kali | `clean-install` | 攻击机，主力终端 |
| dvwa | Debian 13 | 3 GB / 2C | NAT + Host-Only | dvwa/dvwa1234（root 同密码） | `dvwa-ready` | DVWA 漏洞练习 |
| DC-1 | VulnHub DC-1 | 1 GB / 1C | 仅 Host-Only | 无（黑盒） | `dc1-clean` | 完整渗透流程练习 |

## 5. 端口转发（宿主 → 靶场）

| 宿主 | 目标 | 用途 |
|---|---|---|
| 127.0.0.1:8080 | dvwa:80 | 宿主浏览器直接开 DVWA |
| 127.0.0.1:2222 | dvwa:22 | `ssh -i D:\Dev\Labs\ssh\lab_key -p 2222 dvwa@127.0.0.1` |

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

- Kali 官方镜像**没装 Guest Additions**，`VBoxManage guestcontrol` 用不了，命令只能在控制台里敲。
- dvwa 的 `.101` 是 NetworkManager 里 `lab-hostonly` 的静态配置；哪天没了，进机器跑 `bash /tmp/fix-nics.sh`。
- 靶机拿到 `10.0.2.x` 而不是 `192.168.56.x` → 网卡被设成 NAT 了，改回 host-only。
- **360 安全卫士 + 主动防御在跑，Defender 已被顶掉。** 打 Web、导 lsass 前把 `D:\Dev` 和 Docker 数据目录加白名单，W4 那两天退出 360。
- Docker 默认吃 15.2 GB；W4 要同时开三台 VM 时先关 Docker，或写 `%UserProfile%\.wslconfig` 限到 8 GB。

## 8. 与 8 周计划 §5 的差异

| 计划要求 | 实际 | 原因 |
|---|---|---|
| VMware Workstation / VirtualBox | 只用 VirtualBox | 已装且三台机都建好了；Hyper-V 在跑，不必再引入 VMware |
| Kali Linux | 已导入 2026.3 | 省掉一天装系统时间 |
| Windows Server 2019/2022 评估版 | **待下载** | W4（12-28）用 |
| Windows 10/11 评估版 | **待下载**（用 Win11 企业版） | W6（01-11）用；Win10 评估版已随 EOL 下架 |
| Vulhub | 已 clone 到 `D:\Dev\vulhub` | 工具本体不进本仓库；本仓库 `vulhub/` 放自写笔记 |
| JDK 8/11、Go | 暂不装 | W3 做 ysoserial 时在 Kali 里装 openjdk-8 即可 |

## 9. 待办

- [ ] Windows Server 2022 评估版 ISO（W4 前）
- [ ] Windows 11 企业版评估版 ISO（W6 前）
- [ ] 用 Docker 起 DVWA / Pikachu / Shiro 三个环境（D1 B 块）
- [ ] 把 `D:\Dev` 加进 360 白名单
