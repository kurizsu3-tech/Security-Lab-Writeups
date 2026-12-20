# 中间件基线核查表（15 项）

> 建立：2026-12-19（周六，补做 D12 · 原定 12-18）· Nginx 5 + MySQL 5 + Redis 3 + Tomcat 2
> 状态：**陪练起草，用户还没逐条读**。每项的「验证」一行写着有没有在机器上跑过，没写「已验」的都是只写没跑
> 读法和 `os.md` §0 一样：命令 / 通过 / 风险 / 说明 / 验证。风险等级的定法也相同

## 0. 在哪儿跑

中间件项分两头查，缺一头都会判错：

- **机器里**：问进程「现在生效的配置是什么」。`nginx -T`、`redis-cli CONFIG GET`、`SHOW VARIABLES` 都是这个意思，不看配置文件的文本，因为有些值来自默认值和启动参数
- **机器外**：用 `curl` 从外面打一下。配置写了不等于外面看到的就是它，有反向代理、有多个 server 块的时候尤其如此

**实验室现状**

| 中间件 | 在哪台机 | 状态 | 哪几项已验 |
|---|---|---|---|
| MariaDB 11.8.9 | dvwa | 在跑 | M01–M05 |
| nginx 1.30.4 | Kali | 装了，没在跑 | 无 |
| MariaDB 11.8 | Kali | 装了，没在跑 | 无 |
| Redis 8.0.6 | Kali | 装了，没在跑 | 无 |
| Tomcat | 无 | 实验室里没有 | 无 |

---

## 1. Nginx（5 项）

#### N01 · 隐藏版本号　【低】

- 命令：`curl -sI http://目标/ | grep -i '^server:'`；再看配置 `sudo nginx -T 2>/dev/null | grep -n 'server_tokens'`
- 通过：响应头是 `Server: nginx`，后面不带版本号；配置的 `http` 块里有 `server_tokens off;`
- 风险：版本号是攻击者查 CVE 的索引，拿着它就能对出这个版本修过什么、没修什么。D10 里 nikto 判 Pikachu 的 Apache 版本，依据就是这个头
- 说明：`nginx -T` 和 `sshd -T` 一样，打的是最终生效的整份配置。`server_tokens off` 只去掉 Server 头和错误页上的版本号。有的发行版默认就不带版本号，所以外面的 `curl` 要先看一眼，别两头都查一遍才发现
- 验证：未验

#### N02 · 目录浏览关闭　【中】

- 命令：`sudo nginx -T 2>/dev/null | grep -n 'autoindex'`
- 通过：没有 `autoindex on;`。不写就是关
- 风险：开着目录浏览，攻击者不用猜文件名，目录结构、备份包、源码文件直接列出来，挑一个下载就行
- 说明：没输出就是过。看到 `autoindex on`，再往上看它在哪个 `server` 或 `location` 块里
- 验证：未验

#### N03 · 只用 TLS 1.2 和 1.3　【中】

- 命令：`sudo nginx -T 2>/dev/null | grep -nE 'listen|ssl_protocols'`
- 通过：`ssl_protocols` 只有 `TLSv1.2 TLSv1.3`；80 端口只做跳转到 443
- 风险：明文 HTTP 传输，同一网段能嗅探也能篡改。TLS 1.0 和 1.1 有已知弱点，扫描器会直接报
- 说明：`listen` 那行只写了 `80`、没有 `ssl`，这个站点就是明文的。`ssl_protocols` 没写时走默认值，新版 nginx 的默认已经是 1.2 和 1.3，旧版还带着 1.0 和 1.1，所以基线要求写出来，不赌版本
- 验证：未验

#### N04 · 安全响应头　【低】

- 命令：`curl -sI http://目标/ | grep -iE 'strict-transport|x-frame-options|x-content-type-options|content-security-policy'`
- 通过：四个头都有
- 风险：`X-Frame-Options` 缺了，页面能被嵌进别人的网页，就是点击劫持，D9 手验里有这一条。`X-Content-Type-Options: nosniff` 缺了，浏览器会自己猜类型，是 MIME 嗅探类 XSS 的条件之一。HSTS 缺了，第一次访问可以被降级到 HTTP。CSP 是 XSS 的最后一道兜底
- 说明：头要从外面看，别只翻配置。中间有反向代理的时候，后端加的头可能被代理吃掉，也可能是代理加上去的
- 验证：未验

#### N05 · 敏感文件禁止访问　【高】

- 命令：`curl -s -o /dev/null -w '%{http_code}\n' http://目标/.git/config http://目标/.env http://目标/config.inc.php.bak`
- 通过：三个都是 `403` 或 `404`。出现 `200` 就是文件能下
- 风险：`.git/` 整个能下，就是源码和提交历史全泄露，里面常带着写死的密钥。`.DS_Store` 把目录里的文件名列出来。`.bak`、`.sql.bak` 这种备份文件里常有数据库口令。后两种实验室里都真有过：Pikachu 的 4 个 `.DS_Store`、DVWA 的 `config.inc.php.bak`
- 说明：判状态码，别看到返回了页面就以为能下。很多站点对任何路径都返回 200 的首页，单页应用尤其如此，要再看响应体里有没有真实内容。配置里的写法是 `location ~ /\. { deny all; }`
- 验证：未验。同类证据已在库里，不用重跑：`scan/D09/raw/`、`scan/D10/raw/` 里有当时 Pikachu 的 `.DS_Store` 和 DVWA 的 `config.inc.php.bak` 的原始往返

---

## 2. MySQL / MariaDB（5 项）

命令按 MariaDB 写，MySQL 的差异写在说明里。表里的 `mysql.user` 在 MariaDB 10.4 以后是个视图，真正的数据在 `mysql.global_priv`。

#### M01 · 空口令账号　【高】

- 命令：`sudo mariadb -e 'SELECT user,host,plugin,JSON_VALUE(g.priv,"$.account_locked") AS locked FROM mysql.user u JOIN mysql.global_priv g USING (user,host) WHERE u.authentication_string=""'`
- 通过：没有输出。只有 `locked` 为 `1` 的系统账号也算过
- 风险：空口令账号，谁能连到 3306 谁就能进库
- 说明：**这条最容易误报。** dvwa 上查出 `mariadb.sys@localhost` 口令为空，它是 MariaDB 自带的系统账号，给 `sys` 库的视图当定义者用，`mysql.global_priv` 里记着 `"account_locked":true`、权限为 0，登不进来。所以判定要连锁定状态一起看，而 MariaDB 的锁定状态不在 `mysql.user` 里。MySQL 写法不同：`SELECT user,host,plugin,account_locked FROM mysql.user WHERE authentication_string=""`。另外用 `unix_socket` 认证的账号哈希也是空的，它的口令是「系统里那个账号的身份」，不算空口令
- 验证：已验 · dvwa（MariaDB 11.8.9）· **PASS**。1 个口令为空的账号，就是上面那个锁定的系统账号。证据 `baseline/raw/D12/dvwa-mariadb.txt`

#### M02 · root 不许远程　【高】

- 命令：`sudo mariadb -e 'SELECT user,host FROM mysql.user WHERE user="root"'`
- 通过：只有 `root@localhost`（或 `127.0.0.1`、`::1`），没有 `root@%`。再配一条 `ss -lntp | grep 3306`，3306 只听 `127.0.0.1` 或内网的指定地址
- 风险：`root@%` 就是 root 对着全网开放，爆破成功一次是整库
- 说明：账号表里的 `host` 决定从哪里来能登，`%` 是任何地方。监听地址由 `bind-address` 决定。两个要一起看：账号是 `root@%` 但只听 `127.0.0.1`，外面照样连不上
- 验证：已验 · dvwa · **PASS**。`root@localhost`；`bind-address = 127.0.0.1`，只听 `127.0.0.1:3306`

#### M03 · 没有 test 库和多余账号　【中】

- 命令：`sudo mariadb -e 'SHOW DATABASES; SELECT user,host FROM mysql.user'`
- 通过：没有 `test` 库；`mysql.user` 里只有业务需要的账号，业务用自己的账号，不拿 root 连
- 风险：`test` 库人人可写，是先进来落脚的地方。离职、调试留下的账号就是多出来的入口，还没人记得给它改口令
- 说明：`information_schema`、`mysql`、`performance_schema`、`sys` 是系统库，不算多余。MariaDB 自带 `mariadb.sys` 和 `mysql` 两个系统账号
- 验证：已验 · dvwa · **PASS**。库是 `dvwa` 加 4 个系统库；账号是 root、dvwa、mariadb.sys、mysql，都只许 localhost

#### M04 · 口令复杂度插件　【中】

- 命令：`sudo mariadb -e 'SHOW VARIABLES LIKE "validate_password%"; SHOW VARIABLES LIKE "simple_password_check%"'`
- 通过：有一组变量输出，长度要求 ≥ 8
- 风险：没有插件，DBA 建账号时可以设 `123456`。数据库口令往往是全网最弱的那一个，它不强制用户经常登录，泄露了也没人发现
- 说明：MySQL 用 `validate_password`，MariaDB 还有个自带的 `simple_password_check`。两个都没输出，就是都没装。dvwa 上还看到 `mysql_old_password` 插件是 ACTIVE，那是很老的哈希格式，CIS 要求关掉
- 验证：已验 · dvwa · **FAIL**。两组变量都没输出，没装任何口令复杂度插件

#### M05 · 禁止读本地文件、限制导出目录　【高】

- 命令：`sudo mariadb -e 'SELECT @@local_infile, @@secure_file_priv'`
- 通过：`local_infile` 是 `0`；`secure_file_priv` 是一个受限目录或 NULL
- 风险：`local_infile=ON` 时，SQL 注入点可以变成读数据库客户端所在机器的文件：`LOAD DATA LOCAL INFILE '/etc/passwd' INTO TABLE …`。`secure_file_priv` 不限制时，`SELECT … INTO OUTFILE` 能往 Web 目录写文件，就是写 webshell
- 说明：`SHOW VARIABLES` 里 NULL 和空串都显示成空的一格，分不清，所以这条用 `SELECT @@secure_file_priv`。**实测和资料对不上**：dvwa 上它是 NULL，资料说 NULL 时读写文件全部禁用；但我只读地试了 `SELECT LOAD_FILE('/etc/hostname')`，读到了内容。要么 MariaDB 的 `LOAD_FILE` 不归这个变量管，要么 NULL 的含义和资料不一样。没测 `LOAD DATA` 和 `INTO OUTFILE`，那要写文件
- 验证：已验 · dvwa · **FAIL**（`local_infile=1`）。`secure_file_priv` 为 NULL 的那一半**待验证**，见上

---

## 3. Redis（3 项）

三项都未验。Kali 上装着 Redis 8.0.6，没在跑，明天起了服务再验。

#### R01 · 必须认证　【高】

- 命令：`redis-cli CONFIG GET requirepass`
- 通过：返回非空字符串。Redis 6 以后配了 ACL 的，看 `ACL LIST` 里 default 用户有密码或已停用
- 风险：未授权 Redis 等于直接拿 shell：`CONFIG SET dir` 指到计划任务目录或 `.ssh`，再 `SET` 一条键值，就是写计划任务或写 `authorized_keys`。Redis 4、5 还能用主从复制加载恶意模块执行任意命令
- 说明：没认证时这条命令照样能读。读到空字符串，就等于人人都能执行命令
- 验证：未验

#### R02 · 只听本机　【高】

- 命令：`ss -lntp | grep 6379`
- 通过：只出现 `127.0.0.1:6379`，没有 `0.0.0.0:6379` 或 `*:6379`
- 风险：Redis 开在 `0.0.0.0` 上，全内网都能连。再叠上没认证，就是一台人人可写的文件服务器
- 说明：`bind 127.0.0.1` 决定监听地址。`protected-mode yes` 是没设密码时的兜底，只听本机之外就拒绝外部连接；但它只在「没设密码、也没显式写 bind」时才生效，显式写了 `bind 0.0.0.0` 就不起作用
- 验证：未验

#### R03 · 危险命令禁用，非 root 运行　【高】

- 命令：`grep -nE '^\s*rename-command' /etc/redis/redis.conf; ps -o user,cmd -C redis-server`
- 通过：`CONFIG`、`FLUSHALL`、`FLUSHDB`、`KEYS` 被改名或禁用；进程属主不是 root
- 风险：写文件 getshell 的两步是 `CONFIG SET dir` 和 `CONFIG SET dbfilename`，禁掉 `CONFIG` 这条路就断了。以 root 跑的 Redis，写出去的文件落在哪都是 root 权限，cron 和 `authorized_keys` 这些目录只有 root 写得进去
- 说明：`rename-command CONFIG ""` 是禁用，写成别的名字是改名。RHEL 系的配置在 `/etc/redis.conf`
- 验证：未验

---

## 4. Tomcat（2 项）

两项都未验，实验室里没有 Tomcat。路径按默认安装写，`<tomcat>` 是安装目录。

#### T01 · 管理后台　【高】

- 命令：`curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8080/manager/html`
- 通过：`404`，应用已经删了。返回 `401` 说明还在，要接着查口令和访问限制
- 风险：manager 弱口令或默认口令进来，上传一个 WAR 包就是 webshell。这是内网里 Tomcat 最常见的入口
- 说明：留着 manager 的话，`conf/tomcat-users.xml` 里不能有配了弱口令的 `manager-gui` 账号，manager 应用的 `Context` 要加 `RemoteAddrValve` 只许本机访问
- 验证：未验

#### T02 · 示例应用和版本信息　【低】

- 命令：`ls <tomcat>/webapps/; curl -sI http://127.0.0.1:8080/ | grep -i '^server:'`
- 通过：`webapps` 下只有业务目录，没有 `docs`、`examples`、`host-manager`；`Server` 头里不带版本号
- 风险：示例应用带着历史漏洞。报错页把 Tomcat 版本和堆栈回给攻击者，等于直接对着 CVE 表查
- 说明：404、500 页面要自定义。`conf/web.xml` 里的 `ErrorReportValve` 加 `showReport="false" showServerInfo="false"`
- 验证：未验

---

## 5. 上机验证记录

| 编号 | 机器 | 结果 | 一句话结论 | 证据 |
|---|---|---|---|---|
| M01 | dvwa | PASS | 空口令账号 1 个，是锁定的系统账号 `mariadb.sys` | `baseline/raw/D12/dvwa-mariadb.txt` |
| M02 | dvwa | PASS | `root@localhost`；3306 只听 `127.0.0.1` | 同上 |
| M03 | dvwa | PASS | 无 test 库；4 个账号都只许 localhost | 同上 |
| M04 | dvwa | FAIL | 没装口令复杂度插件 | 同上 |
| M05 | dvwa | FAIL | `local_infile=1`；`secure_file_priv` 为 NULL 的那半条待验证 | 同上 |
