# 25 篇库盘点（D2）

> 盘点日：2026-12-05 建表 · 2026-12-12 收口（隔 7 天后按"全绿"确认）
> 客观列（行数 / 图 / 卡点段 / 修复代码）由脚本统计；`自评` 由本人确认。

## 判定口径

严格版三问：**源码为什么成立 / 能不能不看文档敲出 payload / 能不能写出具体修复**。
本次跳过抽检——隔了 7 天，抽检成本高于收益，直接按本人确认的"全绿"落表。**代价写在下面"全绿不等于没问题"那一段。**

## 盘点表

| # | 文档 | 主题 | 行数 | 卡点段 | 修复代码 | 自评 |
|--:|---|---|--:|:--:|:--:|:--:|
| 1 | [dvwa/sqli-low.md](../dvwa/sqli-low.md) | SQL 注入 Low | 108 | ❌ | 有 | 🟢 |
| 2 | [dvwa/sqli-medium.md](../dvwa/sqli-medium.md) | SQL 注入 Medium | 166 | ❌ | 有 | 🟢 |
| 3 | [dvwa/sqli-blind-low.md](../dvwa/sqli-blind-low.md) | SQL 布尔/时间盲注 | 453 | ❌ | 有 | 🟢 |
| 4 | [dvwa/xss-reflected-low.md](../dvwa/xss-reflected-low.md) | XSS 反射型 | 197 | ❌ | 有 | 🟢 |
| 5 | [dvwa/xss-stored-low.md](../dvwa/xss-stored-low.md) | XSS 存储型 | 263 | ❌ | 有 | 🟢 |
| 6 | [dvwa/xss-dom-low.md](../dvwa/xss-dom-low.md) | XSS DOM 型 | 186 | ❌ | **本次补齐** | 🟢 |
| 7 | [dvwa/xss-dom-medium.md](../dvwa/xss-dom-medium.md) | XSS DOM 型 Medium | 159 | ❌ | **本次补齐** | 🟢 |
| 8 | [dvwa/csrf-low.md](../dvwa/csrf-low.md) | CSRF Low | 157 | ❌ | **本次补齐** | 🟢 |
| 9 | [dvwa/csrf-medium.md](../dvwa/csrf-medium.md) | CSRF Medium | 234 | ❌ | **本次补齐** | 🟢 |
| 10 | [dvwa/file-inclusion-low.md](../dvwa/file-inclusion-low.md) | 文件包含 Low | 221 | ❌ | 有 | 🟢 |
| 11 | [dvwa/file-inclusion-medium.md](../dvwa/file-inclusion-medium.md) | 文件包含 Medium | 253 | ❌ | 有 | 🟢 |
| 12 | [dvwa/file-upload-low-medium.md](../dvwa/file-upload-low-medium.md) | 文件上传 Low + Medium | 350 | ❌ | 有 | 🟢 |
| 13 | [dvwa/command-injection-low-medium.md](../dvwa/command-injection-low-medium.md) | 命令注入 Low + Medium | 328 | ❌ | 有 | 🟢 |
| 14 | [dvwa/brute-force-low.md](../dvwa/brute-force-low.md) | 暴力破解 | 244 | ❌ | **本次补齐** | 🟢 |
| 15 | [pikachu/ssrf.md](../pikachu/ssrf.md) | SSRF | 373 | ❌ | 有 | 🟢 |
| 16 | [pikachu/deserialization-and-file-inclusion.md](../pikachu/deserialization-and-file-inclusion.md) | 反序列化 + 文件包含 | 407 | ❌ | 有 | 🟢 |
| 17 | [portswigger/day1.md](../portswigger/day1.md) | CSRF Lab 1–4 | 237 | **本次补齐** | 不要求 | 🟢 |
| 18 | [portswigger/day2.md](../portswigger/day2.md) | CSRF Lab 5–8 | 279 | **本次补齐** | 不要求 | 🟢 |
| 19 | [portswigger/day3.md](../portswigger/day3.md) | SQLi Lab 9–12 | 250 | **本次补齐** | 不要求 | 🟢 |
| 20 | [portswigger/day4.md](../portswigger/day4.md) | SQLi Lab 13–16 | 254 | **本次补齐** | 不要求 | 🟢 |
| 21 | [portswigger/day5.md](../portswigger/day5.md) | SQLi Lab 17–20 | 238 | **本次补齐** | 不要求 | 🟢 |
| 22 | [portswigger/day6.md](../portswigger/day6.md) | SQLi Lab 21–24 | 241 | **本次补齐** | 不要求 | 🟢 |
| 23 | [portswigger/day7.md](../portswigger/day7.md) | Lab 25 + 全局复盘 | 185 | **本次补齐** | 不要求 | 🟢 |
| 24 | [portswigger/cheatsheet.md](../portswigger/cheatsheet.md) | 跨 DBMS 语法速查 | 169 | ❌（索引类，不补） | 不要求 | 🟢 |
| 25 | [portswigger/README.md](../portswigger/README.md) | PortSwigger 索引 | — | ❌（索引类，不补） | 不要求 | 🟢 |

## 本轮处置（2026-12-12）

| 项 | 决定 | 状态 |
|---|---|---|
| 卡点段 | **只补 PortSwigger 7 篇**（day1–day7）；DVWA 16 篇不补 | ✅ 完成 |
| 修复代码 | 5 篇缺真代码的补齐（csrf-low/medium、brute-force、xss-dom-low/medium）；其余已达标 | ✅ 完成 |
| 修复代码对比表 | 单独一份，11 类漏洞 before/after | ✅ [`code-audit/fix-diff.md`](../code-audit/fix-diff.md) |
| 配图 | 不做 | ⏭ 跳过 |
| 请求/响应原文 | 不做 | ⏭ 跳过 |

## 全绿不等于没问题

按"全绿"落表后，这张表就不能再当"复习优先级"用了。它现在只有两个用途：

1. **面试前自查**：随机抽 3 篇，闭卷讲一遍，讲不出来就回来把这一格改回 🟡。
2. **防自欺**：全绿是"我记得",不是"我刚做过"。隔 7 天，记忆会美化。

> 真正能证明"会"的，是 D5/D6 那两个脚本（盲注 + 指纹）跑得起来，和 W3 六个中间件能口述。这两件事做完之前，全绿的含金量有限。

## 遗留

- D5：`scripts/blind_sqli.py` —— 未开始
- D6：指纹脚本 + `env/docker-compose.yml` —— 未开始
- 交付物① 的"2 个脚本"是唯一还没落地的硬指标
