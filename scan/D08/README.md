# D08 扫描原始结果归档

> 扫描时间：2026-12-12 ~ 12-14 ｜ 扫描机：Kali `192.168.56.103`（Host-Only）
> 工具版本：Nikto v2.6.1、Nmap 7.99；whatweb、nuclei 的版本未记录
> `raw/` 是工具原始输出，**内容不改**；本页只做索引和搬运校验。过程与结论见 [`log/D08.md`](../../log/D08.md)。

## 1. 目标与结果

| 靶场 | Kali 眼里的地址 | 用了什么 | 结果 |
|---|---|---|---|
| DVWA | `192.168.56.101/dvwa/` | nikto + 手工 | 16 条告警，落在 7 个 URL |
| DC-1 | `192.168.56.102` | nmap、whatweb、nuclei + 手工 | 4 个开放端口，Drupal 7，0 条 CVE 命中 |
| Pikachu | `192.168.56.1:8082`（宿主机 Docker 容器） | nikto | 14 条告警，没有一条落在 `/vul/` 下 |

## 2. 文件清单（`raw/`，12 个，共 27,207 字节）

| 文件 | 靶场 | 怎么来的 | 内容 |
|---|---|---|---|
| `dvwa-nikto.txt` | DVWA | nikto 全量；目标 `192.168.56.101:80`、路径前缀 `/dvwa/`（命令未存入文件） | 16 条告警：安全头 7 条、4 个目录可列（7 行）、`.dockerignore`、登录页 |
| `dvwa-config-index.html` | DVWA | 手工 GET `/dvwa/config/` | Apache 目录列表：`config.inc.php` 与 `.bak`（均 11-22 20:06）、`.dist`（11-17 17:29） |
| `dvwa-config.bak.txt` | DVWA | 手工 GET `/dvwa/config/config.inc.php.bak` | 第 18–21 行是 `getenv('DB_…') ?: 默认值`；与 `.dist` 的 MD5 相同 → 模板，无实例凭据 |
| `dvwa-config.dist.txt` | DVWA | 手工 GET `/dvwa/config/config.inc.php.dist` | 同上，MD5 `30486c06bbb03e6b984cda712bdd791f` |
| `dc1-nmap.txt` | DC-1 | `nmap -sV -Pn -p- --min-rate 2000 -oN dc1-nmap.txt 192.168.56.102`（Kali 时间 12-12 06:19，19.11 秒） | 22 OpenSSH 6.0p1、80 Apache 2.2.22、111 rpcbind、54961 status |
| `dc1-whatweb.txt` | DC-1 | whatweb（输出带终端颜色码，见 §4 第 4 条） | Drupal 7、PHP 5.4.45-0+deb7u14、Apache 2.2.22；Drupal 插件报错 |
| `dc1-nuclei-drupal.txt` | DC-1 | nuclei `-tags drupal` 的命中行 | 3 条 info：`drupal-detect`、`drupal-login`、`drupal-eol:version=7`；0 条 CVE |
| `dc1-drupal-templates.txt` | DC-1 | 模板清单，生成命令未记录 | 12 行，全是路径带 `drupal` 的模板（见 §4 第 2 条） |
| `dc1-changelog.txt` | DC-1 | GET `/CHANGELOG.txt` | 404 页，文件不存在 |
| `dc1-drupalgeddon2.txt` | DC-1 | 手工 Drupalgeddon2（`/user/register` + `#post_render`）的响应页 | HTTP 200，标题 `User account \| Drupal Site`，回调未执行 |
| `dc1-login-500.html` | DC-1 | `/user/login` 时间盲注触发的 500 页 | 回显完整 SQL：`… name = :name_0 ;select sleep(5);--  AND status = 1` 与 `SQLSTATE[HY093]` |
| `pikachu-nikto.txt` | Pikachu | `nikto -h http://192.168.56.1:8082/ -o ~/pt/D8/raw/pikachu-nikto.txt`（12-14） | 14 条告警：安全头 7、过期组件 2（PHP 7.4.33、Apache 2.4.54）、`.DS_Store` / `install.php` / `README.md` 各 1、X-Powered-By 1、junk-method 误报提示 1 |

## 3. 搬运校验

12-14 从 Kali 的 `~/pt/D8/raw/` 经 `VBoxManage guestcontrol copyfrom` 搬回。宿主机与 Kali 内的 MD5 逐个比对，12 个全部一致：

```
53ef76eaf4f927c2d35d99b4e1e2ba23  dc1-changelog.txt
59d35ccc721d80d9e485bba2827c5b95  dc1-drupal-templates.txt
4ba70a02453377755b526e52bc5dcd53  dc1-drupalgeddon2.txt
3a828e0e089ad57037b62aa5bc55d559  dc1-login-500.html
1942bbde377c1f8175b1d0407e74a304  dc1-nmap.txt
d5ac89232a018ca05addd180c7093b13  dc1-nuclei-drupal.txt
6a56c1b884a27bd7b273f1c987cf2e9f  dc1-whatweb.txt
315a4cbca0b5d3bbb25c9a83e3b9f9d5  dvwa-config-index.html
30486c06bbb03e6b984cda712bdd791f  dvwa-config.bak.txt
30486c06bbb03e6b984cda712bdd791f  dvwa-config.dist.txt
325c3de004409768c1e58ceeb8416b8d  dvwa-nikto.txt
e2d33ad75ed693c52c739ae49e34cbc4  pikachu-nikto.txt
```

## 4. 读之前先知道的六件事

1. **`dvwa-nikto.txt` 是 16 条告警，不是 20 条。** 证据：`grep -c '^+ ' dvwa-nikto.txt` 得 18，其中 2 行是 Target Host / Port。
2. **`dc1-drupal-templates.txt` 是 12 行，`log/D08.md` 里记的是「22 条模板」。** 这 12 行里没有一条按 CVE 编号命名的模板，全是路径带 `drupal` 的——正是 log 卡点 #1 说的错误筛选口径。生成命令没记录，**待确认**。
3. **`.bak` 的来历标「待验证」。** 它和 `.dist` 内容完全相同，但目录列表里它的修改时间（11-22 20:06）与线上的 `config.inc.php` 同一分钟，而不是 `.dist` 的 11-17 17:29。「无实例凭据」的结论不受影响；「它是安装模板」这个解释可能要改成「改配置那一刻的备份，当时内容与模板相同」。**12-15 已验证（D9）：** 进机器比对，三个文件 MD5 相同；`.bak` 是建好配置 51 秒后留的备份，之后配置没改过，所以它泄露的就是线上在用的默认值。「无实例凭据」这句因此改了措辞。见 [`scan/误报分析.md`](../误报分析.md) §5 第 2 条。
4. `dc1-whatweb.txt` 带终端颜色码，grep 前先去掉：`sed 's/\x1b\[[0-9;]*m//g' dc1-whatweb.txt`。
5. **Pikachu 的 `GET /.DS_Store` 告警未验证。** `.dockerignore` 那类规则的触发条件只有 `CODE:200`，这条的规则原文没取到；镜像里是否真有该文件要手工看正文。**12-15 已验证：真，低危。** 规则是 `BODY:Bud1`，不是只看 200；文件确实存在，泄露 13 个名字。见 [`scan/误报分析.md`](../误报分析.md) §5 第 1 条。
6. **Kali 的文件时间比宿主机慢约 13 小时。** `pikachu-nikto.txt` 在 Kali 里是 12-14 10:53，宿主机当时约 23:53，疑似 Kali 的时区设成了美东。拿扫描时间和目标日志比对之前，先用 `timedatectl` 确认。**12-15 已确认：`America/New_York`（EST）。**

## 5. 给 D9 的取材池

nikto 告警共 30 条（DVWA 16 + Pikachu 14），另有 DC-1 的 nmap / whatweb / nuclei 结果。D9 的计划是取 20 条、手工验证 5 条。现成的 5 个手验候选：

| # | 对象 | 为什么值得验 | 预判 |
|---|---|---|---|
| 1 | Pikachu `GET /.DS_Store` | 触发条件大概率只是状态码 200 | 疑误报 |
| 2 | DVWA `/dvwa/config/` 的 `.bak` | 文件确实能下载，但内容是模板 | 真，低危 |
| 3 | DVWA `X-Frame-Options header is deprecated…` | 触发条件是「没有这个头」，文案与条件不符 | 文案误导 |
| 4 | Pikachu `GET /install.php` | 靶场自带的安装页 | 疑真 |
| 5 | DC-1 nuclei 0 条 CVE | 手工已证实注入点未打补丁 | 漏报 |

「预判」只是开工前的猜测，以手验结果为准。手验结果见 [`scan/误报分析.md`](../误报分析.md)：5 条里 0 条假，第 1 条的预判错了方向。
