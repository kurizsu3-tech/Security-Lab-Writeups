# Web 安全靶场 Write-up

面向 **渗透测试 / 安全服务** 方向的 Web 漏洞手动复现记录。

在本地 DVWA、Pikachu 靶场和 PortSwigger Web Security Academy 上逐个复现漏洞，每篇都按 **源码定位 → 手工复现 → 绕过对比 → 成因分析 → 修复建议** 五步写，不贴完 payload 就结束。

- **25 篇靶场文档**：DVWA 14 篇、Pikachu 2 篇、PortSwigger 25 个 Lab 的 9 篇复盘
- **全程手工**：Burp Suite 拦截改包，payload 自己构造，不用 sqlmap 一键出结果
- **对照 Low / Medium**：同一漏洞的两个难度并排放，说明"过滤做了什么、为什么能被绕过"
- **给出修复代码**：每篇结尾落到参数化查询、白名单、`escapeshellarg()` 这类具体写法
- **外加两个方法论目录**：`ops/` 应急响应排查 SOP、`code-audit/` 白盒审计流程与报告模板

> 最近更新：2026-12-21 · 新增 `baseline/check.sh`（Linux 基线核查脚本 v1，15 项，彩色表 + JSON 导出；在 Kali、dvwa 两台机器上跑通）和 `baseline/raw/D13/`（两台机器的原始输出）；12-19 新增 `baseline/` 三份基线核查表（Linux 25 + Windows 10 + 中间件 15，共 50 项；陪练起草，未审）；12-16 新增 `reports/扫描报告-v1.md`（靶场扫描报告 v1，10 条详情 + 误报剔除；陪练起草，未审）和 `scan/D10/`（报告引用的原始证据）；12-14 新增 `scan/D08/`（DVWA / DC-1 / Pikachu 三份扫描原始结果 + 归档索引）；12-12 新增 `code-audit/fix-diff.md`（11 类漏洞的 Low vs Impossible 修复代码对照）、PortSwigger 7 篇补「卡点与失败记录」、DVWA 5 篇补具体改法代码、`scripts/` 两个可跑脚本

## 能力快照

- **能独立做**：DVWA / Pikachu / PortSwigger 上的 SQL 注入（含布尔、时间、带外盲注）、XSS（反射 / 存储 / DOM）、CSRF（含 token 绑定缺陷）、文件包含、文件上传、命令注入、SSRF、PHP 反序列化——全部手工复现，不靠 sqlmap 一键出结果。
- **能写**：布尔盲注二分提取脚本（32 字符 242 请求）、纯 Python murmur3 的指纹脚本（免第三方库）；能按 Low / Impossible 对照写出具体修复代码。
- **能讲**：每篇都有「卡点与失败记录」，能说清当时卡在哪、报错长什么样、最后怎么出来的。

## 内容概览

| 目录 | 主题 | 文档 | 关卡 / 说明 |
|------|------|------|------|
| [DVWA](dvwa/) | SQL 注入 / XSS / CSRF / 文件包含 / 文件上传 / 命令注入 / 暴力破解 | 14 | 16 |
| [Pikachu](pikachu/) | SSRF / PHP 反序列化 / 文件包含 | 2 | — |
| [PortSwigger](portswigger/) | CSRF 8 个 + SQL 注入 17 个 Lab 的通关复盘 | 9 | 25 |
| [ops](ops/) | 应急响应：发现 → 隔离 → 取证 → 清除 → 加固 | 1 | 命令清单可直接照做 |
| [code-audit](code-audit/) | PHP 白盒审计：sink → source 流程、报告模板、修复代码对比 | 2 | 11 类漏洞 before/after |
| [reports](reports/) | 靶场扫描报告：范围 / 方法 / 统计 / 详情 / 修复 | 1 | 10 条详情 + 误报剔除表 |
| [baseline](baseline/) | 基线核查：Linux / Windows / 中间件 50 项核查表 + `check.sh` v1 | 3 份表 + 1 个脚本 | 15 项 Linux 检查在 Kali、dvwa 上跑通，两台各 PASS 5 / FAIL 10 |

## 目录结构

```text
.
├── dvwa/                    # DVWA 靶场，按漏洞类型命名
├── pikachu/                 # Pikachu 靶场
├── portswigger/             # PortSwigger Academy 7 天通关复盘 + 速查表
├── ops/                     # 应急响应排查 SOP（Linux 主机）
├── code-audit/              # 代码审计流程 + 修复代码对比表
├── scripts/                 # 可直接运行的小工具（盲注提取、指纹识别）
├── matrix/                  # 25 篇库盘点与取舍
├── env/                     # 靶场环境清单与踩坑
├── plan/                    # 8 周执行表、每日开工提示词、AI 教练规则、skill 原文
├── scan/                    # 扫描原始结果归档（D08 起：DVWA / DC-1 / Pikachu）
├── baseline/                # 基线核查：50 项核查表、check.sh v1、原始证据（D11 起）
├── reports/ log/            # 扫描报告、每日记录
└── README.md
```

文件命名统一为 `漏洞-难度.md`（如 `sqli-blind-low.md`），按文件名排序即按漏洞类型分组，同类漏洞的 Low / Medium 会挨在一起。

## DVWA

| # | 漏洞 | 难度 | 文档 | 关键点 |
|---|------|------|------|--------|
| 1 | SQL 注入 | Low | [sqli-low.md](dvwa/sqli-low.md) | `ORDER BY` 数列、`UNION` 回显、`information_schema` 拖表拖字段 |
| 2 | SQL 注入 | Medium | [sqli-medium.md](dvwa/sqli-medium.md) | 前端下拉框只是摆设，Burp 改包 + 十六进制绕过引号过滤 |
| 3 | SQL 盲注 | Low | [sqli-blind-low.md](dvwa/sqli-blind-low.md) | 布尔盲注逐字符猜解、二分查找把 36 次压到 6 次、Python 脚本 |
| 4 | XSS 反射型 | Low | [xss-reflected-low.md](dvwa/xss-reflected-low.md) | 输出点定位、`<script>` 被拦后换事件属性、Cookie 窃取链路 |
| 5 | XSS 存储型 | Low | [xss-stored-low.md](dvwa/xss-stored-low.md) | 留言板两处注入点、`maxlength` 用 Burp 绕过、自建接收端验证 |
| 6 | XSS DOM 型 | Low | [xss-dom-low.md](dvwa/xss-dom-low.md) | `document.write` 型 DOM XSS，服务端日志里看不到 payload |
| 7 | XSS DOM 型 | Medium | [xss-dom-medium.md](dvwa/xss-dom-medium.md) | 服务端只过滤 `<script`，DOM 层用 `<img onerror>` 或大小写绕过 |
| 8 | CSRF | Low | [csrf-low.md](dvwa/csrf-low.md) | 无 token 的改密请求，构造自动提交表单 |
| 9 | CSRF | Medium | [csrf-medium.md](dvwa/csrf-medium.md) | `stripos(Referer, SERVER_NAME)` 子串校验，用文件名带上目标 IP 绕过 |
| 10 | 文件包含 | Low | [file-inclusion-low.md](dvwa/file-inclusion-low.md) | LFI 读 `/etc/passwd`、`php://filter` 读源码、RFI + `data://` GetShell |
| 11 | 文件包含 | Medium | [file-inclusion-medium.md](dvwa/file-inclusion-medium.md) | `str_replace` 删 `../`，双写 / `..././` / 绝对路径三种绕过 |
| 12 | 文件上传 | Low + Medium | [file-upload-low-medium.md](dvwa/file-upload-low-medium.md) | 一句话木马、Content-Type 伪造、`.php.jpg` 与 `%00` 截断 |
| 13 | 命令注入 | Low + Medium | [command-injection-low-medium.md](dvwa/command-injection-low-medium.md) | 分号 / `&&` / 管道符、`str_replace` 黑名单不全、`escapeshellarg()` 修复 |
| 14 | 暴力破解 | Low | [brute-force-low.md](dvwa/brute-force-low.md) | Burp Intruder Sniper 模式、按响应长度差异定位正确口令 |

## Pikachu

| 模块 | 文档 | 关键点 |
|------|------|--------|
| SSRF | [ssrf.md](pikachu/ssrf.md) | `curl_exec` 与 `file_get_contents` 两个入口、内网端口探测、`gopher://` 构造 POST、`php://filter` 读源码 |
| 反序列化 / 文件包含 | [deserialization-and-file-inclusion.md](pikachu/deserialization-and-file-inclusion.md) | PHP 魔术方法触发链、`__destruct` 写 shell、`php://input` 与伪协议包含 |

## PortSwigger Web Security Academy

7 天、25 个 Lab 的完整复盘，每日一篇：

| 天 | 主题 | Lab | 文档 |
|----|------|-----|------|
| 1 | CSRF 原理与三个经典缺陷 | 1–4 | [day1.md](portswigger/day1.md) |
| 2 | 令牌绑定缺陷与 Referer 绕过 | 5–8 | [day2.md](portswigger/day2.md) |
| 3 | SQLi 原理、隐藏数据、登录绕过、指纹 | 9–12 | [day3.md](portswigger/day3.md) |
| 4 | UNION 起步与库表枚举 | 13–16 | [day4.md](portswigger/day4.md) |
| 5 | UNION 取数与布尔盲注 | 17–20 | [day5.md](portswigger/day5.md) |
| 6 | 时间盲注与带外（OAST） | 21–24 | [day6.md](portswigger/day6.md) |
| 7 | XML 编码绕 WAF + 全局复盘 | 25 | [day7.md](portswigger/day7.md) |

另外还有一份跨 DBMS 的语法速查表（MySQL / MSSQL / Oracle / PostgreSQL 的注释、版本、拼接、延迟、报错注入写法对照）：[cheatsheet.md](portswigger/cheatsheet.md)。总目录见 [portswigger/README.md](portswigger/README.md)。

## 应急响应（ops）

[linux-incident-response.md](ops/linux-incident-response.md)：按 **发现 → 隔离 → 取证 → 清除 → 加固** 排的排查手册，附可直接照抄的命令清单。

覆盖这些位置和判断依据：

- 进程：父子关系异常（`nginx → sh`）、`/proc/<pid>/exe` 真实路径、`cmdline` 里的矿池地址
- 网络：`ss` 看外联，非预期端口与长期 ESTABLISHED
- 持久化：用户级 / 系统级 crontab、systemd timer、`rc.local`、`profile.d`
- 账号与登录：UID 0 异常账号、`last`/`lastb`、`/var/log/secure`
- 文件：`find -mtime` 落地文件、`stat` 的 **ctime 改不掉**（攻击者常改 mtime）
- 特征速查：webshell（冰蝎 / 哥斯拉 / 一句话）、挖矿、勒索的动作与判断特征

> 定位是流程与命令清单，不是案例复盘；每条命令都在本地虚拟机上跑过。

## 代码审计（code-audit）

[README.md](code-audit/README.md)：**sink → source** 的审计流程、常见 PHP sink 对照表、五段式报告模板、按漏洞类型的「错误写法 vs 正确写法」diff 对照。

[fix-diff.md](code-audit/fix-diff.md)：**11 类漏洞的修复代码对照表**——错误写法、正确写法、为什么够、常见"假修复"一张表看完。代码直接抄自靶机 `vulnerabilities/*/source/{low,impossible}.php`，不是网上搜的模板。

三条结论写在这里，面试也常问：

1. 从 sink 倒着读，不从第一行读。
2. 工具只负责缩小范围（Semgrep 规则粗筛），能不能利用、怎么绕过必须人看。
3. 修复要落到「哪一行改成什么」，`str_replace` 白名单不全、只过滤 `<script>`、`in_array` 但取 `$_FILES['name']` 这些典型失效写法都有对照。

## 单篇文档的写法

每个漏洞固定五段，方便当 checklist 复用：

1. **漏洞概述** —— 这个漏洞是什么，触发条件是什么
2. **源码分析** —— 贴出后端关键代码，指出哪一行把用户输入当成了代码/命令
3. **手工复现** —— 每一步的输入、返回、为什么这么试，含 Burp 原始请求
4. **绕过与对比** —— Low 与 Medium 的过滤差异，以及绕过为什么成立
5. **成因与修复** —— 落到具体代码的修复方案，不是"加强过滤"这种空话

## 环境

- **靶场**：DVWA（PHP + MySQL）、Pikachu
- **代理与抓包**：Burp Suite Community Edition + Chrome + FoxyProxy
- **系统**：Kali Linux / Windows + 本地虚拟机
- **辅助**：sqlmap（仅用于验证手工结论）、Python（盲注与爆破脚本）

## 进度

- [ ] 一篇完整的渗透测试报告样例（发现 → 验证 → 影响 → 修复 → 复测）
- [x] 应急响应排查 SOP：Linux 主机从发现到加固的命令清单
- [ ] 代码审计：开源 PHP 项目白盒报告 1 篇（模板已就位）
- [x] 修复代码对比：11 类漏洞的 Low vs Impossible 对照（[code-audit/fix-diff.md](code-audit/fix-diff.md)）
- [ ] DVWA High 与 Impossible 级别对照（重点补 SQL 注入与 XSS 的防御代码）
- [ ] 内网渗透：VulnHub 靶机、域内信息收集与横向

## 免责声明

本仓库所有内容仅用于个人学习与**已获授权的测试环境**。请勿将其中任何技术用于未授权的真实目标，否则后果自负。

## 关于

目前求职方向：**渗透测试 / 安全服务工程师**。

如果这些记录对你有帮助，欢迎 Star；发现问题也欢迎开 Issue 指正。

## 许可

- 文档内容：[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
- 脚本代码：[MIT](LICENSE)
