# Web 安全靶场 Write-up

面向 **渗透测试 / 安全服务** 方向的 Web 漏洞手动复现记录。

在本地 DVWA、Pikachu 靶场、PortSwigger Web Security Academy 和 Vulhub 的中间件靶场上逐个复现漏洞。Web 漏洞每篇按 **源码定位 → 手工复现 → 绕过对比 → 成因分析 → 修复建议** 五步写，中间件每篇按 **环境 → 指纹 → 利用 → 修复 → 检测** 五段写，都不贴完 payload 就结束。

- **30 篇复现文档**：DVWA 14 篇、Pikachu 2 篇、PortSwigger 25 个 Lab 的 9 篇复盘、中间件 RCE 5 篇（Log4j2 / Shiro / Fastjson / Struts2 / Weblogic）
- **全程手工**：Burp Suite 拦截改包，payload 自己构造，不用 sqlmap 一键出结果
- **对照 Low / Medium**：同一漏洞的两个难度并排放，说明"过滤做了什么、为什么能被绕过"
- **给出修复代码**：每篇结尾落到参数化查询、白名单、`escapeshellarg()` 这类具体写法
- **证据可回查**：中间件五篇的请求 / 响应原文、容器日志、白盒源码按字节归档在各自的 `raw/`，README 里的结论能翻到出处
- **另有三条线**：`ops/` 应急响应排查 SOP、`code-audit/` 白盒审计流程与修复对照、`scan/` + `reports/` + `baseline/` 的扫描、手验、报告与基线核查

> 本页只写「这里有什么」。做到哪一天、还欠什么，统一在 [PROGRESS.md](PROGRESS.md) 和 [`log/`](log/) 里维护。

## 能力快照

- **能独立做**：DVWA / Pikachu / PortSwigger 上的 SQL 注入（含布尔、时间、带外盲注）、XSS（反射 / 存储 / DOM）、CSRF（含 token 绑定缺陷）、文件包含、文件上传、命令注入、SSRF、PHP 反序列化——全部手工复现，不靠 sqlmap 一键出结果；中间件 RCE 五个（Log4j2 JNDI 注入、Shiro-550、Fastjson autoType、Struts2 S2-045、Weblogic XMLDecoder），payload 全部亲手发出；扫描器告警的手工验证（D09 手验 5 条，全为真）。
- **能写**：布尔盲注二分提取脚本（32 字符 242 请求）、纯 Python murmur3 的指纹脚本（免第三方库）、Linux 基线核查脚本 `check.sh`（骨架和前 3 项亲手写，其余 12 项由陪练补）；能按 Low / Impossible 对照写出具体修复代码。
- **能讲**：每篇都有「卡点与失败记录」，能说清当时卡在哪、报错长什么样、最后怎么出来的；反序列化和沙箱绕过的原理问答整理在 `notes/`，答错的题连同「当时错在哪」一起留着。

## 内容概览

| 类别 | 目录 | 内容 | 规模 |
|---|---|---|---|
| 靶场复现 | [dvwa/](dvwa/) | SQL 注入 / XSS / CSRF / 文件包含 / 文件上传 / 命令注入 / 暴力破解 | 14 篇，16 关 |
| 靶场复现 | [pikachu/](pikachu/) | SSRF / PHP 反序列化 / 文件包含 | 2 篇 |
| 靶场复现 | [portswigger/](portswigger/) | CSRF 8 个 + SQL 注入 17 个 Lab 的通关复盘 | 9 篇，25 个 Lab |
| 靶场复现 | [vulhub/](vulhub/) | 中间件 RCE：Log4j2 / Shiro / Fastjson / Struts2 / Weblogic | 5 篇，各带 `raw/` 证据 |
| 报告与证据 | [scan/](scan/) | 扫描原始结果归档（D08 / D09 / D10）+ 误报分析 | 3 个证据目录 + 1 篇 |
| 报告与证据 | [reports/](reports/) | 靶场扫描报告：范围 / 方法 / 统计 / 详情 / 修复 | 1 篇，10 条详情 + 误报剔除表 |
| 报告与证据 | [baseline/](baseline/) | 基线核查：Linux / Windows / 中间件 50 项核查表 + `check.sh` v1 | 3 份表 + 1 个脚本 |
| 方法论 | [ops/](ops/) | 应急响应：发现 → 隔离 → 取证 → 清除 → 加固 | 1 篇，命令清单可直接照做 |
| 方法论 | [code-audit/](code-audit/) | PHP 白盒审计：sink → source 流程、报告模板、修复代码对比 | 2 篇，11 类漏洞 before / after |
| 过程记录 | [log/](log/) | 每日记录：产出 / 卡点 / 明天第一件事 | 每天一篇 |
| 过程记录 | [notes/](notes/) | 技术笔记：环境踩坑、原理问答 | 6 篇 |
| 过程记录 | [matrix/](matrix/) | 25 篇库盘点与取舍（D2） | 1 篇 |
| 计划与工具 | [plan/](plan/) | 8 周执行表、AI 教练规则、每日开工提示词、skill 原版 | 3 份文档 |
| 计划与工具 | [env/](env/) | 靶场环境清单与踩坑 | 1 篇 |
| 计划与工具 | [scripts/](scripts/) | 可直接运行的小工具，纯标准库 | 4 个 |

## 目录结构

```text
.
├── README.md                # 本页：仓库总览
├── PROGRESS.md              # 8 周进度表 + 周历 + 每日 log 索引（进度的唯一真源）
├── AGENTS.md                # 给 AI 编码工具的入口与规则
├── LICENSE
│
├── dvwa/                    # DVWA 靶场，按漏洞类型命名（14 篇）
├── pikachu/                 # Pikachu 靶场（2 篇）
├── portswigger/             # PortSwigger Academy 7 天通关复盘 + 速查表（9 篇）
├── vulhub/                  # 中间件漏洞复现（5 篇），每篇一个目录：README + raw/ 证据
├── images/                  # dvwa / pikachu 文档里引用的截图
│
├── scan/                    # 扫描原始结果归档：D08 / D09 / D10 各一个目录 + 误报分析
├── reports/                 # 扫描报告（证据来自 scan/）
├── baseline/                # 基线核查：50 项核查表 + check.sh + raw/ 证据
│
├── ops/                     # 应急响应排查 SOP（Linux 主机）
├── code-audit/              # 代码审计流程 + 修复代码对照表
├── scripts/                 # 可直接运行的小工具（4 个）
├── matrix/                  # 25 篇库盘点与取舍
│
├── log/                     # 每日记录：产出 / 卡点 / 明天第一件事
├── notes/                   # 技术笔记：环境踩坑 + 原理问答
├── plan/                    # 8 周执行表、AI 教练规则、每日提示词、skill 原版
├── env/                     # 靶场环境清单与踩坑（网段、账号、端口）
│
├── .agents/skills/          # 陪练 skill（生效版，ZCode / MiniMax Code 自动加载）
└── .zcode/agents/           # ZCode 的 subagent 配置
```

`dvwa/`、`pikachu/` 的文件按 `漏洞-难度.md` 命名（如 `sqli-blind-low.md`），按文件名排序即按漏洞类型分组，同类漏洞的 Low / Medium 会挨在一起。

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

## 中间件漏洞复现（vulhub/）

靶场来自 [Vulhub](https://github.com/vulhub/vulhub)，在本机 Docker 里起。目录叫 `vulhub/` 是因为靶场来源——里面只有本仓库自己写的复现文档，Vulhub 工具本体不在仓库里。

每篇固定五段——**环境 → 指纹 → 利用 → 修复 → 检测**——后面跟复现时间线；原始证据（请求 / 响应原文、容器日志、白盒源码、`javap` 输出）按字节原样存进各自的 `raw/`，索引在 `raw/evidence.md`。

| 天 | 组件 · CVE | 文档 | 关键点 | 结果 |
|---|---|---|---|---|
| D15 | Log4j2 · CVE-2021-44228 | [log4j2/README.md](vulhub/log4j2/README.md) | `${jndi:` 注入，LDAP + HTTP 双服务下发 class；修复用 `formatMsgNoLookups` 实测 | RCE 打通（`/tmp/success` 落地） |
| D16 | Shiro-550 · CVE-2016-4437 | [shiro/README.md](vulhub/shiro/README.md) | 默认密钥 + CommonsBeanutils1 链；密钥对照实验：默认 key 落地、错 key 无落地且带 `deleteMe` | RCE（root） |
| D17 | Fastjson 1.2.24 · CVE-2017-18349 | [fastjson/README.md](vulhub/fastjson/README.md) | 根位置的 `@type` 被 `expectClass` 拦死，换到字段位置打通；JNDI 下半场复用 D15 的工具 | RCE（root） |
| D18 | Struts2 S2-045 · CVE-2017-5638 | [s2-045/README.md](vulhub/s2-045/README.md) | `Content-Type` 里的 `%{}` 被求值；2.3.30 的访问检查规则逐条白盒核实，清名单换门卫后拿到回显 | RCE（root，回显 + 落地） |
| D19 | Weblogic · CVE-2017-10271 | [weblogic/README.md](vulhub/weblogic/README.md) | `wls-wsat` 的 XMLDecoder，四发对照；指纹三层。同机的 CVE-2018-2628（T3）没打通，死因已白盒查清 | RCE（root）；T3 待续 |

> 五篇 README 由 AI 陪练按当天的原始证据起草，payload 都是本人亲手发的；审读状态见各篇开头（D19 的还没读）。

## 扫描、报告与基线

第二周的两条线：一条是**扫描器的输出 → 手工验证 → 报告**，一条是**基线核查**。

- **证据归档** [`scan/`](scan/)：[D08/](scan/D08/README.md) 是 DVWA / DC-1 / Pikachu 三份扫描的原始结果，[D09/](scan/D09/README.md) 是手工验证的证据，[D10/](scan/D10/README.md) 是报告引用的「请求 + 响应」原文和白盒核对输出。`raw/` 里的文件按字节原样保存、不改动，每个目录的 README 只做索引
- **误报分析** [scan/误报分析.md](scan/误报分析.md)：D08 的告警手验 5 条全为真（`.DS_Store`、`install.php` 坐实），归纳扫描器为什么误报、怎么判断
- **扫描报告** [reports/扫描报告-v1.md](reports/扫描报告-v1.md)：范围 / 方法 / 统计 / 10 条详情 / 误报剔除表
- **基线核查** [`baseline/`](baseline/)：[os.md](baseline/os.md)（Linux 25 + Windows 10）、[middleware.md](baseline/middleware.md)（Nginx / MySQL / Redis / Tomcat 15）、[CHECKLIST.md](baseline/CHECKLIST.md)（50 项总表）；[check.sh](baseline/check.sh) 查 Linux 15 项，出彩色表、可导出 JSON，在 Kali、dvwa 两台机器上跑通（两台各 PASS 5 / FAIL 10）

> 起草情况：扫描报告、基线三份表、`scan/D10/` 由 AI 陪练起草，本人还没审读（基线只读了 Linux 那张表）；`check.sh` 的骨架和前 3 项本人写，其余 12 项陪练补、还没逐行读。`scan/误报分析.md` 是本人手验时写的，12-16 由陪练审稿更正过一轮。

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

Web 漏洞每个固定五段，方便当 checklist 复用：

1. **漏洞概述** —— 这个漏洞是什么，触发条件是什么
2. **源码分析** —— 贴出后端关键代码，指出哪一行把用户输入当成了代码/命令
3. **手工复现** —— 每一步的输入、返回、为什么这么试，含 Burp 原始请求
4. **绕过与对比** —— Low 与 Medium 的过滤差异，以及绕过为什么成立
5. **成因与修复** —— 落到具体代码的修复方案，不是"加强过滤"这种空话

中间件五篇换一套：环境 / 指纹 / 利用 / 修复 / 检测，证据进 `raw/`，判断错的地方单独写更正记录。

## 过程记录

- [`log/`](log/) —— 每天一篇 `Dxx.md`，三段：产出 / 卡点 / 明天第一件事
- [`notes/`](notes/) —— 技术笔记，按 `日期-主题.md` 命名：环境踩坑两篇（环境总装、Kali 断网排查），原理问答四篇（Shiro-550、Fastjson autoType、Struts2 S2-045、Weblogic）
- [`matrix/triage.md`](matrix/triage.md) —— 开工前对 25 篇的盘点与取舍，逐篇过三问：源码为什么成立、能不能不看文档拿出 payload、能不能写出具体修复
- [`plan/`](plan/) —— 8 周每日执行表、AI 教练规则、每日开工提示词

## 环境

- **虚拟机**：VirtualBox 7.2.22——Kali 2026.3（攻击机，`192.168.56.103`）、dvwa（Debian 13，`.101`）、DC-1（VulnHub 黑盒，`.102`），全部在 Host-Only 网段 `192.168.56.0/24`，不接物理网卡
- **容器**：Docker Desktop——Pikachu（8082）、Shiro（8081）和 Vulhub 的中间件靶场
- **代理与抓包**：Burp Suite Community Edition + Chrome + FoxyProxy
- **辅助**：sqlmap（仅用于验证手工结论）、Python（盲注与爆破脚本，标准库即可）

账号、端口转发和踩过的坑见 [env/README.md](env/README.md)。

## 进度

这个仓库同时是一份 **8 周学习计划**（2026-12-07 ~ 2027-01-31）的执行记录，计划列了 8 个交付物：库修补、扫描 + 基线、中间件 6 个、内网闭环、应急 2 篇、完整渗透报告、代码审计报告、SRC。已完成哪几项、哪天欠了什么，只在下面两处维护，本页不重复：

- [PROGRESS.md](PROGRESS.md) —— 进度表、周历、交付物勾选、每日 log 索引（进度的唯一真源）
- [plan/8周每日执行表.md](plan/8周每日执行表.md) —— 8 周每天的四块任务

## 免责声明

本仓库所有内容仅用于个人学习与**已获授权的测试环境**。请勿将其中任何技术用于未授权的真实目标，否则后果自负。

## 关于

目前求职方向：**渗透测试 / 安全服务工程师**。

如果这些记录对你有帮助，欢迎 Star；发现问题也欢迎开 Issue 指正。

## 许可

- 文档内容：[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
- 脚本代码：[MIT](LICENSE)
