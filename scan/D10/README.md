# D10 证据归档

> 抓取时间：2026-12-16 15:35–15:43（UTC；宿主机时间是 23:35–23:43）｜ 操作机：Kali `192.168.56.103`（Host-Only）
> 用途：给 [`reports/扫描报告-v1.md`](../../reports/扫描报告-v1.md) 补「请求 + 响应」的原始证据，顺带把 D9 的待定项验掉
> `raw/` 按字节原样保存，**内容不改**；本页只做索引。过程见 [`log/D10.md`](../../log/D10.md)。
> 状态：陪练抓的、陪练写的，**用户还没看**。

## 1. 怎么抓的

三个脚本，都在 Kali 里跑，只发 GET / HEAD。**没有 POST**：Pikachu 的 `install.php` 收到带 `submit` 的 POST 会先 drop database（报告里的 V-01）。

| 脚本 | 为什么有这一轮 | 文件数 |
|---|---|---|
| [`capture.sh`](capture.sh) | 第一轮：D9 没入库的响应、DVWA 三个目录的列表、404 对照、`.DS_Store` 的派生输出、nikto 规则原文 | 16 |
| [`capture2.sh`](capture2.sh) | 第二轮：看了第一轮的目录列表，才知道有哪些文件；`.DS_Store` 的 `Content-Type` 用 HEAD 复核；nikto 的 `-Tuning` 帮助 | 6 |
| [`capture3.sh`](capture3.sh) | 第三轮：`.DS_Store` 泄露的 6 个目录逐个访问、子目录里的 `.DS_Store`、`test/` 里的两个文件、`server-status` | 16 |
| `whitebox/`（4 个文件） | 宿主机 `docker exec` 进 Pikachu 容器、`VBoxManage guestcontrol` 进 dvwa 虚拟机的只读输出，见 §4 | 4 |

**每个 `raw/*.txt` 是一次完整的往返**，格式来自 `curl -v`：

```
> GET /install.php HTTP/1.1        ← 我们发出的请求（> 开头）
< HTTP/1.1 200 OK                  ← 对方回的响应头（< 开头）
< Content-Type: text/html          ← 响应头之后直接跟正文
<!DOCTYPE html>
* Connection #0 … left intact      ← curl 自己的说明（* 开头）
# 时间 / 命令 / 退出码             ← 脚本加的（# 开头）
```

- 文件名带 `-headers` 的只有请求和响应头：正文用 `-o /dev/null` 丢了。这些正文在 D08、D09 已经归档过，不存第二份。
- 时间戳一律用 UTC（`date -u`）。Kali 的时钟是美东时间，Kali 里 `ls` 看到的 `Dec 16 10:35` 不是宿主机时间。
- 搬运用的是 `VBoxManage guestcontrol copyfrom --recursive /home/kali/pt/D10/raw D:/Dev/PT/scan/D10/raw`。Kali 里的原件还在 `~/pt/D10/raw/`。
- 重跑：把脚本拷进 Kali 后 `sh ~/pt/D10/capture.sh`。新文件的 `Date` 和会话 ID 会变，和 §3 的 MD5 对不上是正常的。

## 2. 文件清单（`raw/`，38 个，共 132,033 字节）

「报告」一列是 `reports/扫描报告-v1.md` 里的编号；「对照」指报告 §3.5 里验证过、不成立的几条。

### Pikachu（23 个）

| 文件 | 怎么来的 | 内容 | 报告 |
|---|---|---|---|
| `pikachu-install.php.txt` | `GET /install.php` | 200。正文第 914–915 行是 `<form method="post">` 和「安装/初始化」按钮；响应头第 14–16 行是 `Server`、`X-Powered-By`、`Set-Cookie` | V-01、V-07、V-08 |
| `pikachu-index.txt` | `GET /` | 200。首页，响应头第 14–16 行同上 | V-07、V-08、V-10 |
| `pikachu-Dockerfile.txt` | `GET /Dockerfile` | 200，1365 字节。内容是源码目录自带的那份（第 21 行 `FROM mattrayner/lamp:latest-2004-php7`） | V-06 |
| `pikachu-README.txt` | `GET /README.md` | 200，3723 字节，`text/markdown`。上游项目自述，第 45 行起列了漏洞类型 | V-06 |
| `pikachu-test-phpinfo.txt` | `GET /test/phpinfo.txt` | 200，93 字节，`text/plain`。一段 `phpinfo();` 脚本，按文本返回 | V-06 |
| `pikachu-test-yijuhua.txt` | `GET /test/yijuhua.txt` | 200，194 字节，`text/plain`。一段写 webshell 的脚本，按文本返回 | V-06 |
| `pikachu-gitattributes.txt` | `GET /.gitattributes` | 200，66 字节。`* text=auto` | V-06 |
| `pikachu-DS_Store-headers.txt` | `GET /.DS_Store`，只留头 | 200，8196 字节，没有 `Content-Type` | V-05 |
| `pikachu-DS_Store-HEAD.txt` | `HEAD /.DS_Store` | 同上。用来更正 D9 的抄录 | V-05 |
| `pikachu-DS_Store-derived.txt` | 对 `~/pt/D9/raw/pikachu-DS_Store.bin` 跑 `md5sum`、`file`、`wc -c`、`xxd`、`strings` | `strings` 输出 28 行，去重后 13 个名字。`xxd` 那段末尾的 `Broken pipe` 是 `head` 提前关管道造成的，不是错误 | V-05 |
| `pikachu-DS_Store-subdirs.txt` | 逐个 `GET /<目录>/.DS_Store` | `test`、`vul`、`wiki` 三个回 200；`assets`、`inc`、`pkxss` 回 404。附每个文件的 `strings` 去重结果 | V-05 |
| `pikachu-DS_Store-test.bin`、`pikachu-DS_Store-vul.bin`、`pikachu-DS_Store-wiki.bin` | 同上，回 200 的那三个的正文 | 各 6148 字节 | V-05 |
| `pikachu-dir-assets.txt`、`pikachu-dir-inc.txt`、`pikachu-dir-test.txt`、`pikachu-dir-vul.txt`、`pikachu-dir-wiki.txt` | `GET /<目录>/` | 都是 403：目录存在，不可列 | 对照 |
| `pikachu-dir-pkxss.txt` | `GET /pkxss/` | 200，因为它有 `index.php` | 对照 |
| `pikachu-control-404.txt` | `GET /d10-no-such-file.txt` | 真 404 | 对照 |
| `pikachu-server-status.txt`、`pikachu-server-info.txt` | `GET /server-status`、`GET /server-info` | 403、404 | 对照 |

### DVWA（13 个）

| 文件 | 怎么来的 | 内容 | 报告 |
|---|---|---|---|
| `dvwa-login-headers.txt` | `GET /dvwa/login.php`，只留头 | 200。没有 `X-Frame-Options`、`Content-Security-Policy`。第 15 行 `security=impossible`；第 16、20 行是两个 `PHPSESSID`，都带 `HttpOnly; SameSite=Strict` | V-08、V-10 |
| `dvwa-config-index-headers.txt` | `GET /dvwa/config/`，只留头 | 200，1438 字节。正文在 `scan/D08/raw/dvwa-config-index.html` | V-04 |
| `dvwa-config-bak-headers.txt` | `GET /dvwa/config/config.inc.php.bak`，只留头 | 200，2437 字节，`Content-Type: application/x-trash`，`Last-Modified` 是 11-22 12:06:57 GMT。正文在 `scan/D08/raw/dvwa-config.bak.txt` | V-04 |
| `dvwa-tests-index.txt` | `GET /dvwa/tests/` | 200。目录列表：`README.md`、`test_url.py` | V-03 |
| `dvwa-database-index.txt` | `GET /dvwa/database/` | 200。目录列表：5 个建表脚本、`sqli.db`、`sqli.db.dist` | V-03 |
| `dvwa-database-sqlite-schema.txt` | `GET /dvwa/database/create_sqlite_db.sql` | 200，945 字节，`application/sql`。`users`、`guestbook` 的建表语句和 5 个账号的明文口令 | V-03 |
| `dvwa-database-sqli-db-headers.txt` | `GET /dvwa/database/sqli.db`，只留头 | 200，20480 字节 | V-03 |
| `dvwa-tests-test_url-headers.txt` | `GET /dvwa/tests/test_url.py`，只留头 | 200，3662 字节，`text/x-python` | V-03 |
| `dvwa-docs-index.txt` | `GET /dvwa/docs/` | 200。目录列表：`DVWA_v1.3.pdf`、`graphics/`、`pdf.html` | V-03 |
| `dvwa-docs-pdf-headers.txt` | `GET /dvwa/docs/DVWA_v1.3.pdf`，只留头 | 200，422011 字节 | V-03 |
| `dvwa-dockerignore.txt` | `GET /dvwa/.dockerignore` | 200，80 字节，6 行。DVWA 仓库的忽略清单 | V-03 |
| `dvwa-control-404.txt` | `GET /dvwa/d10-no-such-file.txt` | 真 404 | 对照 |
| `dvwa-server-status.txt` | `GET /server-status` | 403 | 对照 |

### nikto（2 个，读 Kali 本机的规则库，不发请求）

| 文件 | 怎么来的 | 内容 | 报告 |
|---|---|---|---|
| `nikto-rules.txt` | `grep -rn -i` 查 `/usr/share/nikto/databases/` | 20 行命中。含三条规则的原文：`.DS_Store`（`003335`，条件 `BODY:Bud1`）、`install.php`（`003572`，条件只有 `CODE:200`）、`X-Frame-Options`（`007342`，条件 `!HEADER:x-frame-options`） | §3.3、V-01、V-05、V-08 |
| `nikto-notes.txt` | `nikto -Help`、`grep plugins/`、`ls databases/` | `-Tuning` 的 16 个分类码；`Suggested security header missing` 这句话出自 `plugins/nikto_headers.plugin` 第 640 行 | §3.3、V-10 |

## 3. 搬运校验

12-16 从 Kali 的 `~/pt/D10/raw/` 经 `VBoxManage guestcontrol copyfrom` 搬回。宿主机与 Kali 内的 MD5 逐个比对，38 个全部一致：

```
1e6f41a520386be67fc3395c2c9fbe50  dvwa-config-bak-headers.txt
b4f5f8751e79caf27132b7bb0003576c  dvwa-config-index-headers.txt
6ecf8e0c5957753aac12d46d32973df6  dvwa-control-404.txt
4dcf768f4151ea8f1deacc48298f5917  dvwa-database-index.txt
457abbe28d6bebc0cdb0b4158b0a4f1e  dvwa-database-sqli-db-headers.txt
97804219448f2b927704077b6977962c  dvwa-database-sqlite-schema.txt
758a45a4e07cf33f1c0a57fd9ad80ca3  dvwa-dockerignore.txt
37421e5639b060d00f65fd5a0ebd62c0  dvwa-docs-index.txt
dfeb64052e3b05beba70d7961fc3c0e4  dvwa-docs-pdf-headers.txt
9de6f87f7129749dcc1fbfefa74ae29d  dvwa-login-headers.txt
ab8c0eacc6e4d558eb2480e06cf2900c  dvwa-server-status.txt
d965943b16879388dc98c636b56c03b5  dvwa-tests-index.txt
aeb178b4cdc32774d7f75c26179c4f66  dvwa-tests-test_url-headers.txt
e5d8bdfbac5ca172950432895c8d9574  nikto-notes.txt
b5428ce49558a834163a46c512f29685  nikto-rules.txt
91cae96e7c8ce4104be214bdb90494cf  pikachu-DS_Store-HEAD.txt
2dfe0739492bbd387a0070cd6e4e9b67  pikachu-DS_Store-derived.txt
3dc91ec136d611605e1eb6cc4db6615f  pikachu-DS_Store-headers.txt
26693861baa26a98fd4a94f05988201a  pikachu-DS_Store-subdirs.txt
231549d956f95040b4fd9726efb5a003  pikachu-DS_Store-test.bin
ab68def9b618b6e6c6652293f0df3eaf  pikachu-DS_Store-vul.bin
40888bc062e69c8ec94b4310db63dbff  pikachu-DS_Store-wiki.bin
7b9a1d13c8dc964bb744212285e249ca  pikachu-Dockerfile.txt
292924dcc6bc60b4999e224d39728ba4  pikachu-README.txt
66e261443a4d62d897c60b22fda417fb  pikachu-control-404.txt
7adf3eb1719a6eae3a0fff79eafd3f96  pikachu-dir-assets.txt
5ec1f0a4a14fa61fadef5ddaffe0fe10  pikachu-dir-inc.txt
948351cbed5f05ab744002c80af808ab  pikachu-dir-pkxss.txt
b0421c2d3929f3fc6e870e6bcda19743  pikachu-dir-test.txt
46807599750b5a431844e4762279574e  pikachu-dir-vul.txt
1e37c027c7a96da80afd96eac36dd77a  pikachu-dir-wiki.txt
157c2243ef55f92239fbc89450ea2398  pikachu-gitattributes.txt
3cd5e7871016da00044e8a60f116358d  pikachu-index.txt
1975647dc8b8bcb88333a0ed3d931bf9  pikachu-install.php.txt
ca6f0965ee3343a649db6ad320fdd1c4  pikachu-server-info.txt
0b37f990bbace28ad658a3f1bcf5bdcc  pikachu-server-status.txt
3319f6ad5288ddf4a715de3e5d8a689d  pikachu-test-phpinfo.txt
8f65f8afc1390baebcb7b00781b04c9f  pikachu-test-yijuhua.txt
```

`copyfrom` 要带 `--username` 和 `--password`，漏了会报 `The specified user was not able to logon on guest`，和密码错不好区分。

## 4. 白盒文件（`whitebox/`，4 个）

黑盒从外面答不了的问题（包的修订号、源码里有没有登录检查、Cookie 属性在哪设的），用只读命令进靶机看。这 4 个文件按字节原样入库（`.gitattributes` 里把 `whitebox/` 标成了 `-text`），换行符混着 LF 和 CRLF：脚本自己 `echo` 的行是 LF，两条通道吐出来的行是 CRLF。MD5 在本节末尾。输出里没有口令：dvwa 虚拟机的账号密码在命令行里，文件里只写了「见 `env/README.md`」。

| 文件 | 怎么来的 | 内容 | 报告 |
|---|---|---|---|
| `pikachu-container.txt` | 宿主机 `docker exec pikachu-web` | Debian 11；`apache2 2.4.54-1~deb11u1`；PHP 7.4.33；`expose_php On`；启用的模块里没有 proxy、headers；`/var/www/` 是 `Options -Indexes`；`/server-status` 是 `Require local`；网站根目录的文件列表和三个文件的 MD5 | V-01、V-05、V-06、V-07 |
| `pikachu-build-vs-upstream.txt` | 宿主机文件系统 | 实际构建用的 `D:\Dev\pikachu\Dockerfile`（`FROM php:7.4-apache`，MD5 `8ec70e67…`）和源码自带的 `src\Dockerfile`（`FROM mattrayner/lamp:…`，MD5 `a0f39073…`）不是同一份；`install.php` 第 17、25、30 行 | V-01、V-06 |
| `dvwa-session.txt` | `VBoxManage guestcontrol run`，dvwa 虚拟机 | 网站根目录是 `/var/www/html/dvwa`；`SameSite=Strict` 在 `dvwa/includes/dvwaPage.inc.php` 第 52 行；`php.ini` 里 `session.cookie_samesite` 是空的；Apache 的 `security.conf` 第 58 行有一行被注释掉的 CSP | V-08 |
| `dvwa-session-code.txt` | 同上 | `dvwa_start_session()` 第 30–114 行的源码：impossible 级别才加 `HttpOnly` 和 `SameSite=Strict`，并 `session_regenerate_id()`；`status.conf` 的内容 | V-08 |

4 个文件的 MD5：

```
000e7f83ae04be82ce5b4501b74cc539  dvwa-session-code.txt
47d1ad96aedac70b0e3ab1b2abf9fd5e  dvwa-session.txt
fc905bcd0158b609ae906b2bbcc0d5e2  pikachu-build-vs-upstream.txt
2f35f53ba6ac1d80920e35c52fe0b8ba  pikachu-container.txt
```

## 5. 读之前先知道的五件事

1. **Pikachu 有几个响应没有 `Content-Type` 头**：`.DS_Store`、`Dockerfile`、`.gitattributes`。前者的扩展名在 `mime.types` 里查不到，后两者没有扩展名，Apache 就不给这个头。D9 抄的 `application/octet-stream` 是错的，更正见 `scan/误报分析.md` §9.1。
2. **宿主机 Git Bash 的 `md5sum` 输出，文件名前多一个 `*`**（二进制模式的标记），Kali 里没有。比对两边时先把这个 `*` 去掉，不然 `diff` 会把每一行都报成不同。
3. **Pikachu 的 `Set-Cookie` 里是抓取当时新发的会话 ID**，没有价值，不算泄露。
4. **`dvwa-config-bak-headers.txt` 里的 `Last-Modified` 是 GMT**：12:06:57 GMT 就是宿主机时间的 20:06:57，和 D9 在机器里 `stat` 看到的是同一个时间。
5. **三个脚本要用 LF 换行**，在 Windows 上被改成 CRLF 的话 Kali 的 `sh` 会报错。仓库的 `.gitattributes` 里已经给 `*.sh` 固定了 `eol=lf`。
