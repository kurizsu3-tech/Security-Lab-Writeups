# 25 篇库盘点（D2）

> 盘点日：2026-12-05（提前于计划 D2 = 12-08）· 标准：**严格口径**
> 客观列（行数 / 图 / 卡点段 / 修复代码）由脚本统计；`自评` 列必须本人填，填的时候**不许翻文档**。

## 判定口径（严格版）

每篇只问 3 个问题，**全 yes 才配 🟢**：

1. 不看文档，能说清这个漏洞在**这个靶场**里为什么成立（源码哪一行、哪个函数）？
2. 不看文档，能**独立把 payload 构造出来并打通**（不是"记得大概"，是能直接敲）？
3. 被追问"怎么修 / 还能怎么绕"时，能给出**具体写法**（`prepare()`、`escapeshellarg()`、白名单正则），不是"加强过滤"？

- 挂 1 条 → 🟡：照着文档能做
- 挂 2 条及以上 → 🔴：照着文档也得翻半天

> 为什么用这个口径：面试官不会让你"照着笔记说"，只会让你"现在说"。🟢 越多越好是假的，这里要的是真实分布。

## 盘点表

| # | 文档 | 主题 | 行数 | 图 | 卡点段 | 修复代码 | 自评 |
|--:|---|---|--:|--:|:--:|:--:|:--:|
| 1 | [dvwa/sqli-low.md](../dvwa/sqli-low.md) | SQL 注入 Low | 108 | 3 | ❌ | 有（`prepare` 提到 1 次） | |
| 2 | [dvwa/sqli-medium.md](../dvwa/sqli-medium.md) | SQL 注入 Medium（十六进制绕过） | 166 | 0 | ❌ | 有（2 次） | |
| 3 | [dvwa/sqli-blind-low.md](../dvwa/sqli-blind-low.md) | SQL 布尔/时间盲注 | 453 | 0 | ❌ | 有（2 次） | |
| 4 | [dvwa/xss-reflected-low.md](../dvwa/xss-reflected-low.md) | XSS 反射型 | 197 | 0 | ❌ | 有（`htmlspecialchars` 2 次） | |
| 5 | [dvwa/xss-stored-low.md](../dvwa/xss-stored-low.md) | XSS 存储型 | 263 | 0 | ❌ | 有（3 次） | |
| 6 | [dvwa/xss-dom-low.md](../dvwa/xss-dom-low.md) | XSS DOM 型 | 186 | 0 | ❌ | **无** | |
| 7 | [dvwa/xss-dom-medium.md](../dvwa/xss-dom-medium.md) | XSS DOM 型 Medium | 159 | 0 | ❌ | **无** | |
| 8 | [dvwa/csrf-low.md](../dvwa/csrf-low.md) | CSRF Low | 157 | 0 | ❌ | **无** | |
| 9 | [dvwa/csrf-medium.md](../dvwa/csrf-medium.md) | CSRF Medium（Referer 子串绕过） | 234 | 3 | ❌ | **无** | |
| 10 | [dvwa/file-inclusion-low.md](../dvwa/file-inclusion-low.md) | 文件包含 Low（LFI/RFI） | 221 | 0 | ❌ | 有（白名单/转义 6 次） | |
| 11 | [dvwa/file-inclusion-medium.md](../dvwa/file-inclusion-medium.md) | 文件包含 Medium（三种绕过） | 253 | 0 | ❌ | 有（5 次） | |
| 12 | [dvwa/file-upload-low-medium.md](../dvwa/file-upload-low-medium.md) | 文件上传 Low + Medium | 350 | 0 | ❌ | 有（3 次） | |
| 13 | [dvwa/command-injection-low-medium.md](../dvwa/command-injection-low-medium.md) | 命令注入 Low + Medium | 328 | 0 | ❌ | 有（`escapeshellarg` 等 6 次） | |
| 14 | [dvwa/brute-force-low.md](../dvwa/brute-force-low.md) | 暴力破解 + Intruder | 244 | 0 | ❌ | **无** | |
| 15 | [pikachu/ssrf.md](../pikachu/ssrf.md) | SSRF（两个入口 + gopher） | 373 | 3 | ❌ | 有（6 次） | |
| 16 | [pikachu/deserialization-and-file-inclusion.md](../pikachu/deserialization-and-file-inclusion.md) | PHP 反序列化 + 文件包含 | 407 | 0 | ❌ | 有（4 次） | |
| 17 | [portswigger/day1.md](../portswigger/day1.md) | CSRF Lab 1–4 | 237 | 0 | ❌ | 不要求（Lab 复盘） | |
| 18 | [portswigger/day2.md](../portswigger/day2.md) | CSRF Lab 5–8（token 绑定缺陷） | 279 | 0 | ❌ | 不要求 | |
| 19 | [portswigger/day3.md](../portswigger/day3.md) | SQLi Lab 9–12 | 250 | 0 | ❌ | 不要求 | |
| 20 | [portswigger/day4.md](../portswigger/day4.md) | SQLi Lab 13–16（UNION 起步） | 254 | 0 | ❌ | 不要求 | |
| 21 | [portswigger/day5.md](../portswigger/day5.md) | SQLi Lab 17–20 | 238 | 0 | ❌ | 不要求 | |
| 22 | [portswigger/day6.md](../portswigger/day6.md) | SQLi Lab 21–24（时间盲注/OAST） | 241 | 0 | ❌ | 不要求 | |
| 23 | [portswigger/day7.md](../portswigger/day7.md) | Lab 25 + 全局复盘 | 185 | 0 | ❌ | 不要求 | |
| 24 | [portswigger/cheatsheet.md](../portswigger/cheatsheet.md) | 跨 DBMS 语法速查 | 169 | 0 | ❌ | 不要求 | |
| 25 | [portswigger/README.md](../portswigger/README.md) | PortSwigger 索引（非复盘） | — | 0 | ❌ | 不要求 | |

## 客观缺口速览（脚本统计，不用怀疑）

| 项 | 现状 | 计划要求 | 结论 |
|---|---|---|---|
| `## 卡点与失败记录` | **0 / 25** | 8 篇（D3） | 全缺，得从零写 |
| 配图 | 3 篇有图（sqli-low 3、csrf-medium 3、ssrf 3），**22 篇 0 图** | 选中 8 篇各 ≥2 张（D4） | 只有 3 篇够格 |
| 修复代码 | 11 篇能搜到具体写法；csrf-low / csrf-medium / brute-force / xss-dom-low / xss-dom-medium **只有"加强防御"级表述** | 每篇落到具体写法 | 这 5 篇必须补真代码 |
| 请求/响应原文 | day2 / day4 / day5 / xss-dom-medium / sqli-low 里搜不到 Burp 原始请求 | 每篇含原始请求 | 至少 5 篇要补 |

**额外发现（D3 之外也要处理）**：

- `portswigger/day4.md`、`portswigger/day5.md`：**全篇 0 个代码块、0 条请求包**，只有结论没有过程。这两篇按当前状态等于"读了别人的攻略"，面试一追问就露。重写优先级高于补 8 篇里的任何一篇。
- `dvwa/sqli-low.md` 只有 3 个 H2、108 行，是 25 篇里最薄的；`README.md` 却把它当招牌列在第 1 行。

## B 块：必补 8 篇（待定，等自评结果再填）

| 序 | 文档 | 为什么选 | 缺什么 | 补法 |
|--:|---|---|---|---|
| 1 | | | | |
| 2 | | | | |
| 3 | | | | |
| 4 | | | | |
| 5 | | | | |
| 6 | | | | |
| 7 | | | | |
| 8 | | | | |

> 选法：先按 🔴 全收，再用 🟡 补满 8 篇；同时**至少塞进 2 篇"面试必问"**（SQL 注入、文件上传/包含任选），哪怕它现在是 🟢 —— 因为这两类会被问到细节。
