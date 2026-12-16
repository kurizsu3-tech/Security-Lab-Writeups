# D09 手工验证的证据归档

> 时间：2026-12-15 ｜ 操作机：Kali `192.168.56.103`（Host-Only）
> `raw/` 按字节原样保存，**内容不改**；本页只做索引。结论见 [`scan/误报分析.md`](../误报分析.md)，过程见 [`log/D09.md`](../../log/D09.md)。
> 终端输出的截图没有入库，关键字段抄在 `scan/误报分析.md` 里。

## 1. 文件清单（3 个）

| 文件 | 怎么来的 | 内容 |
|---|---|---|
| `raw/pikachu-DS_Store.bin` | `curl -s -o ~/pt/D9/raw/pikachu-DS_Store.bin http://192.168.56.1:8082/.DS_Store` | Pikachu 网站根目录下真的 `.DS_Store`，8196 字节；`file` 认定为 Apple Desktop Services Store |
| `clickjack.html` | 手写 | 「攻击者页面」，用 iframe 嵌入 DVWA 登录页，嵌入成功 |
| `clickjack2.html` | 手写 | 同上，换成要登录才能看的 `/dvwa/vulnerabilities/xss_r/`；登录状态下 iframe 里是登录表单 |

## 2. 搬运校验

12-15 从 Kali 的 `~/pt/D9/` 经 `VBoxManage guestcontrol copyfrom` 搬回。两边 MD5 一致：

```
24c8f93f6eac671145d48c7056da5bda  pikachu-DS_Store.bin
78e3f9a9c65e7a262800d6ad2e7f58b4  clickjack.html
1bdd1a8cbe399bfe311a1e3560fabf14  clickjack2.html
```

`copyfrom` 要带 `--username` 和 `--password`，漏了会报 `The specified user was not able to logon on guest`，和密码错不好区分。

## 3. 读之前先知道

1. **`pikachu-DS_Store.bin` 是二进制文件。** 终端直接看只有十几个字符，那是空字节画不出来。用 `xxd` 看字节，用 `strings -e b -n 3` 抽名字。
2. **两个 `clickjack*.html` 是本地演示页**，要用 `firefox` 打开，地址是 `file:///home/kali/pt/D9/clickjack.html` 这种形式。第二个要配合「同一浏览器里已登录 DVWA」才有意义。
3. **没有入库的输出：** 规则原文那一行（`grep` 的结果）、`xxd` 前 4 行、`file` 的输出、`strings` 的 18 行、DVWA `login.php` 的响应头、Pikachu `install.php` 和 `Dockerfile` 的响应。都在 `scan/误报分析.md` §5 里抄录了关键字段。**12-16 已补进 `scan/D10/raw/`**（索引见 `scan/D10/README.md`）；其中 `.DS_Store` 的 `Content-Type` 那一行抄错了，更正见 `scan/误报分析.md` §9.1。
