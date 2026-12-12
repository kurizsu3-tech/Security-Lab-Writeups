# 修复代码对比表（Low vs Impossible）

> 来源：靶机 `dvwa` 上的 `/var/www/html/dvwa/vulnerabilities/<模块>/source/{low,impossible}.php`，逐行对照抄下来的，不是网上搜的模板。Pikachu 两项靶场是 Docker 容器，标了「通用写法」。
> 用途：写报告时的「修复建议」直接从这张表取，别写「加强过滤」这种空话。

## 一眼结论

| # | 漏洞 | 错误写法一句话 | 正确写法一句话 | 常见"假修复" |
|--:|---|---|---|---|
| 1 | SQL 注入 | 字符串拼接 `WHERE id = '$id'` | 预处理 + `bindParam`，整数再 `intval` | 只 `mysqli_real_escape_string` |
| 2 | XSS 反射型 | 原样输出 `$_GET['name']` | 输出侧 `htmlspecialchars` | 只过滤 `<script` |
| 3 | XSS 存储型 | 只转义 SQL，不转义 HTML | **入库前**转义 SQL + **输出前**转义 HTML | 入库时 `addslashes` 就当防了 XSS |
| 4 | XSS DOM 型 | `document.write` 拼 HTML | 白名单 + `textContent` / `createElement` | 在 PHP 端过滤（数据流根本没经过 PHP） |
| 5 | CSRF | 改密走 GET，无 token | token + 校验原密码 + SameSite | 只查 Referer 是否存在 |
| 6 | 文件包含 | `include $_GET['page']` | `in_array` 白名单 | `str_replace('../')` 删一次 |
| 7 | 文件上传 | `basename()` 后直接 `move_uploaded_file` | 扩展名白名单 + `getimagesize` + 随机名 + 重编码 | 只查 `Content-Type` |
| 8 | 命令注入 | `shell_exec('ping ' . $ip)` | 拆 4 段 `is_numeric` 重组；或 `escapeshellarg` | 黑名单过滤 `;` `\|` |
| 9 | 暴力破解 | 无失败计数、无延迟 | 失败计数 + 锁定 + `sleep` + POST | 只加图形验证码 |
| 10 | SSRF | 用户可直接给 URL | 协议/域名/端口白名单 + 禁内网段 | 只查 URL 里有没有 `127.0.0.1` |
| 11 | 反序列化 | `unserialize($_COOKIE)` | 不反序列化用户数据；必须用则签名校验 | 只黑名单 `__destruct` |

---

## 1. SQL 注入

**错误（`sqli/low.php`）**

```php
$id = $_REQUEST[ 'id' ];
$query  = "SELECT first_name, last_name FROM users WHERE user_id = '$id';";
$result = mysqli_query($GLOBALS["___mysqli_ston"], $query) or die('<pre>' . mysqli_error(...) . '</pre>');
```

两处问题：拼接、以及把 `mysqli_error` 直接吐给用户（报错注入的燃料）。

**正确（`sqli/impossible.php`）**

```php
$id = $_GET[ 'id' ];
if( is_numeric( $id )) {
    $id = intval ($id);
    $data = $db->prepare( 'SELECT first_name, last_name FROM users WHERE user_id = (:id) LIMIT 1;' );
    $data->bindParam( ':id', $id, PDO::PARAM_INT );
    $data->execute();
    $row = $data->fetch();
    if( $data->rowCount() == 1 ) { ... }
}
```

**为什么这样够**：占位符让 `$id` 永远只能是"值"，不参与 SQL 语法解析；`PARAM_INT` 再兜一层类型；`is_numeric` 拦住 `1 or 1=1` 这种字符串。

**为什么 `mysqli_real_escape_string` 不够**：它只在"被引号包裹"的上下文里安全。一旦 SQL 里没引号（`LIMIT $n`、`ORDER BY $col`）、或连接字符集不是预期（宽字节），照样能注。

---

## 2. XSS 反射型

**错误（`xss_r/low.php`）**

```php
$html .= '<pre>Hello ' . $_GET[ 'name' ] . '</pre>';
```

**正确（`xss_r/impossible.php`）**

```php
$name = htmlspecialchars( $_GET[ 'name' ] );
$html .= "<pre>Hello {$name}</pre>";
```

**要点**：`htmlspecialchars` 的第二个参数用默认 `ENT_QUOTES | ENT_SUBSTITUTE | ENT_HTML401` 即可，别用 `ENT_NOQUOTES`——属性上下文里单引号能闭合。

**假修复**：`str_replace('<script', '', $x)`。`<ScRiPt`、`<img onerror>`、`<svg onload>` 全绕过去。

---

## 3. XSS 存储型

**错误（`xss_s/low.php`）**

```php
$message = mysqli_real_escape_string($GLOBALS["___mysqli_ston"], $message);  // 只防了 SQL
$query  = "INSERT INTO guestbook ( comment, name ) VALUES ( '$message', '$name' );";
```

入库是安全的，但**取出来渲染时是原样输出**，所以存储型 XSS 成立。

**正确（`xss_s/impossible.php`）**

```php
$message = mysqli_real_escape_string($GLOBALS["___mysqli_ston"], $message);
$message = htmlspecialchars( $message );
$data = $db->prepare( 'INSERT INTO guestbook ( comment, name ) VALUES ( :message, :name );' );
$data->bindParam( ':message', $message, PDO::PARAM_STR );
$data->bindParam( ':name', $name, PDO::PARAM_STR );
$data->execute();
```

**两种正确姿势要分清**：

| 姿势 | 做法 | 代价 |
|---|---|---|
| 入库时转义（DVWA 用这种） | 存进库的已经是 `&lt;script&gt;` | 数据被污染，导出/二次加工要反转义 |
| 输出时转义（更推荐） | 库存原文，渲染时 `htmlspecialchars` | 每个输出点都得记得写，漏一个就破防 |

> 面试点：**"存储型 XSS 应该在入库还是输出时转义？"** 标准答案是输出时——因为同一份数据可能出现在 HTML、JS、属性、URL 四种上下文里，编码方式不同；入库时转义等于把"上下文"提前钉死。

---

## 4. XSS DOM 型

**错误（`xss_d` 的 `document.write`）**

```javascript
var lang = document.location.href.substring(document.location.href.indexOf("default=") + 8);
document.write("<option value='" + lang + "'>" + decodeURI(lang) + "</option>");
```

**正确（白名单 + DOM API）**

```javascript
// 1) 服务端/客户端都维护一份允许值
var langs = ['English', 'French', 'German', 'Spanish'];
var lang = decodeURI(...);
if (langs.indexOf(lang) === -1) { lang = 'English'; }

// 2) 用 DOM API 写，不用 document.write / innerHTML
var option = document.createElement('option');
option.value = lang;
option.textContent = lang;          // 关键：文本节点，不解析 HTML
document.getElementById('langSelect').appendChild(option);
```

**为什么 PHP 端过滤没用**：数据流是 `location.href → document.write`，压根没经过服务器。DVWA 的 `xss_d/impossible.php` 就一行注释：*"Don't need to do anything, protection handled on the client side"*。

**注意 `decodeURI` 不等于安全**：它只还原百分号编码，`<` `>` 照样还原成字符，所以必须在**写入 sink 的那一步**做安全处理。

---

## 5. CSRF

**错误（`csrf/low.php`）**

```php
if( isset( $_GET[ 'Change' ] ) ) {          // GET 就能改状态
    $pass_new  = $_GET[ 'password_new' ];   // 无 token、无原密码、无 Referer 校验
    ...
    $insert = "UPDATE `users` SET password = '$pass_new' WHERE user = '" . dvwaCurrentUser() . "';";
```

**正确（`csrf/impossible.php`）**

```php
if( isset( $_GET[ 'Change' ] ) ) {
    checkToken( $_REQUEST[ 'user_token' ], $_SESSION[ 'session_token' ], 'index.php' );  // 1) token

    $pass_curr = $_GET[ 'password_current' ];                                            // 2) 原密码
    $data = $db->prepare( 'SELECT password FROM users WHERE user = (:user) AND password = (:password) LIMIT 1;' );
    ...
    if( ( $pass_new == $pass_conf ) && ( $data->rowCount() == 1 ) ) {
        $data = $db->prepare( 'UPDATE users SET password = (:password) WHERE user = (:user);' );  // 3) 预处理
    }
}

generateSessionToken();                                                                  // 4) 每页发新 token
```

**四层要一起上，缺一层都能被绕**：

| 层 | 挡住的攻击 | 单独用的漏洞 |
|---|---|---|
| CSRF Token | 跨站伪造请求 | token 不绑会话（Lab 4）、双提交（Lab 6）都绕得掉 |
| 校验原密码 | 会话被借用 | 用户体验差，不能只靠它 |
| `SameSite=Lax/Strict` | 跨站带 Cookie | 老浏览器不认；同站子域仍可 |
| 改用 POST | `<a href>`、`<img>` 触发 | 同站 XSS 仍可发 POST |

**假修复**：只判断 `if (isset($_SERVER['HTTP_REFERER']))`。Referer 缺失即放行，Lab 7 就是这么打的。

---

## 6. 文件包含

**错误（`fi/low.php`）**

```php
$file = $_GET[ 'page' ];
include( $file );    // ../../../etc/passwd、php://filter、http://evil/x.txt
```

**正确（`fi/impossible.php`）**

```php
$configFileNames = [ 'include.php', 'file1.php', 'file2.php', 'file3.php' ];
if( !in_array($file, $configFileNames) ) {
    echo "ERROR: File not found!";
    exit;
}
```

**要点**：白名单比对的是**完整文件名**，不是后缀。`basename()` + 后缀白名单在 Windows 上会被 `file.php.` / `%00` / `php://filter` 绕过。

**假修复**：`$file = str_replace('../', '', $file);`。单次替换 → `....//` 变成 `../`；重复替换仍可被 `....//....//` 打穿。

---

## 7. 文件上传

**错误（`upload/low.php`）**

```php
$target_path  = DVWA_WEB_PAGE_TO_ROOT . "hackable/uploads/";
$target_path .= basename( $_FILES[ 'uploaded' ][ 'name' ] );   // 原名落地、无类型校验
move_uploaded_file( $_FILES[ 'uploaded' ][ 'tmp_name' ], $target_path );
```

**正确（`upload/impossible.php`，五道闸）**

```php
$uploaded_ext  = substr( $uploaded_name, strrpos( $uploaded_name, '.' ) + 1);
$uploaded_type = $_FILES[ 'uploaded' ][ 'type' ];
$random_name   = bin2hex( random_bytes(16) ) . '.' . $uploaded_ext;   // ① 随机名，不可预测

if( ( strtolower($uploaded_ext) == 'jpg' || strtolower($uploaded_ext) == 'jpeg' || strtolower($uploaded_ext) == 'png' ) &&  // ② 后缀白名单
    ( $uploaded_size < 100000 ) &&                                                                                          // ③ 大小
    ( $uploaded_type == 'image/jpeg' || $uploaded_type == 'image/png' ) &&                                                   // ④ MIME
    getimagesize( $uploaded_tmp ) ) {                                                                                        // ⑤ 真图片头

    // ⑥ 重编码，顺手把图片里夹带的 PHP/EXIF 一起洗掉
    $img = imagecreatefromjpeg( $uploaded_tmp );
    imagejpeg( $img, $temp_file, 100);
    imagedestroy( $img );
    rename( $temp_file, $target_path . $target_file );
}
```

**为什么 `getimagesize` 比 MIME 重要**：`Content-Type` 是客户端给的，随便改；`getimagesize` 读的是文件真实魔术字节。但**它也能被 polyglot 绕**（GIF89a + PHP 代码），所以还要配重编码。

**最容易被忘的一条**：上传目录 `/hackable/uploads/` 必须**禁止解析 PHP**。代码写得再严，目录能执行就等于白给（Nginx 里 `location ~ \.php$ { deny all; }` 或干脆放到 web root 之外）。

---

## 8. 命令注入

**错误（`exec/low.php`）**

```php
$target = $_REQUEST[ 'ip' ];
$cmd = shell_exec( 'ping  -c 4 ' . $target );   // 127.0.0.1;cat /etc/passwd
```

**正确（`exec/impossible.php`）**

```php
$target = stripslashes( $target );
$octet = explode( ".", $target );
if( ( is_numeric( $octet[0] ) ) && ( is_numeric( $octet[1] ) ) &&
    ( is_numeric( $octet[2] ) ) && ( is_numeric( $octet[3] ) ) && ( sizeof( $octet ) == 4 ) ) {
    $target = $octet[0] . '.' . $octet[1] . '.' . $octet[2] . '.' . $octet[3];
    $cmd = shell_exec( 'ping  -c 4 ' . $target );
}
```

**另一条路（更通用）**：

```php
$target = escapeshellarg( $_REQUEST['ip'] );   // 整体当一个参数，元字符全转义
$cmd = shell_exec( 'ping -c 4 ' . $target );
```

或者干脆不用 shell：`filter_var($ip, FILTER_VALIDATE_IP)` + `exec()` 传数组参数。

**假修复**：黑名单 `str_replace([';','|','&'], '', $ip)`。`$()`、反引号、换行 `%0a`、`&&` 双写、`%00` 全是绕过路径。

---

## 9. 暴力破解

**错误（`brute/low.php`）**

```php
$pass = md5( $pass );
$query  = "SELECT * FROM `users` WHERE user = '$user' AND password = '$pass';";
// 没有失败计数、没有延迟、GET 请求、无 token
```

**正确（`brute/impossible.php` 核心逻辑）**

```php
$total_failed_login = 3;
$lockout_time       = 15;                       // 分钟

$data = $db->prepare( 'SELECT failed_login, last_login FROM users WHERE user = (:user) LIMIT 1;' );
$data->bindParam( ':user', $user, PDO::PARAM_STR );
$data->execute();
$row = $data->fetch();

if( ( $data->rowCount() == 1 ) && ( $row['failed_login'] >= $total_failed_login ) ) {
    $timeout = strtotime( $row['last_login'] ) + ($lockout_time * 60);
    if( time() < $timeout ) { $account_locked = true; }
}

// 失败分支
sleep( rand( 2, 4 ) );                                               // 拖慢自动化
$db->prepare( 'UPDATE users SET failed_login = (failed_login + 1) WHERE user = (:user) LIMIT 1;' )->execute();
```

**还有三件没写在代码里但必须做**：

1. **密码算法换掉**：`md5()` 裸存，彩虹表 3 秒出原文。换 `password_hash($p, PASSWORD_ARGON2ID)`。
2. **失败提示统一**：`"用户名或密码错误"`，不要区分"用户不存在"。
3. **锁定要按 IP + 账号双维度**：只按账号锁 → 攻击者拿字典打 1000 个用户名，每个试 2 次，永不触发。

---

## 10. SSRF（Pikachu · 通用写法）

**错误**

```php
$url = $_GET['url'];
$content = file_get_contents($url);      // file:///etc/passwd、http://127.0.0.1:6379、gopher://...
```

**正确（三段式）**

```php
// ① 协议白名单
$allow = ['http', 'https'];
if (!in_array(parse_url($url, PHP_URL_SCHEME), $allow, true)) { exit('bad scheme'); }

// ② 解析后校验 IP，禁止内网段（必须在解析之后，防 DNS rebinding 的第一跳）
$host = parse_url($url, PHP_URL_HOST);
$ip   = gethostbyname($host);
$long = ip2long($ip);
$deny = [
    [ip2long('10.0.0.0'),    ip2long('10.255.255.255')],
    [ip2long('172.16.0.0'),  ip2long('172.31.255.255')],
    [ip2long('192.168.0.0'), ip2long('192.168.255.255')],
    [ip2long('127.0.0.0'),   ip2long('127.255.255.255')],
    [ip2long('169.254.0.0'), ip2long('169.254.255.255')],
];
foreach ($deny as [$s, $e]) { if ($long >= $s && $long <= $e) { exit('bad host'); } }

// ③ 端口白名单 + 禁用跟随跳转
if (!in_array(parse_url($url, PHP_URL_PORT) ?: 80, [80, 443], true)) { exit('bad port'); }
```

**为什么"只查字符串里有没有 127.0.0.1"不够**：`http://2130706433/`、`http://0x7f000001/`、`http://[::1]/`、`http://127.0.0.1.nip.io/` 全是同一个地址。

---

## 11. 反序列化（Pikachu · 通用写法）

**错误**

```php
$data = unserialize(base64_decode($_COOKIE['data']));   // 魔术方法链直接可控
```

**正确思路按优先级**：

1. **根本不要反序列化用户输入**。用 JSON：`json_decode($s, true, 512, JSON_THROW_ON_ERROR)`。
2. 必须反序列化时，**加签名**，别用 `unserialize` 的 `allowed_classes` 当唯一防线：

```php
$raw  = base64_decode($_COOKIE['data'], true);
$sig  = hash_hmac('sha256', $raw, $secret, true);
if (!hash_equals($sig, base64_decode($_COOKIE['sig']))) { exit('tampered'); }
$obj  = unserialize($raw, ['allowed_classes' => ['Cart', 'Item']]);   // 只允许白名单类
```

3. 单独用 `allowed_classes` 不够：白名单类里如果还有 `__destruct` 调 `file_put_contents`，链子照样成立——**白名单要按"行为"审一遍**。

---

## 五个"看着像修了、其实没修"的写法

| 写法 | 为什么不算修 |
|---|---|
| `addslashes()` 防 SQL 注 | 只转义 `'"\` 和 NUL，宽字节/无引号上下文照样打穿；`mysqli_real_escape_string` 也只在引号上下文有效 |
| `strip_tags()` 防 XSS | 去掉标签但保留文本，`onerror` 类属性、文字内容里的 HTML 实体仍可能被二次解析；且它是"删"不是"编码"，数据被破坏 |
| `htmlspecialchars()` 用在 `href="..."` 里 | 转义了 `<>&"` 但 `javascript:` 协议不受影响 → 需要另做协议白名单 |
| 只校验扩展名 | `.phtml`/`.php5`/`.php.`（Windows）/`%00`（老 PHP）都能绕；Apache 的 `AddHandler` 让 `.jpg` 也能执行 |
| 加验证码防爆破 | 只挡住人，挡不住"打 API 的脚本"；且验证码常被 OCR/打码平台干穿。要配失败计数 + 锁定 + 延迟 |

---

## 怎么用这张表

1. 写报告：`修复建议` 一栏直接抄"正确写法"那段，别自己造句。
2. 复测：打完补丁后按"错误写法"里的 payload 再打一遍，确认 400/500/无回显。
3. 面试：被问"你怎么修 XSS"，答"输入校验 + 输出编码 + CSP + HttpOnly，按上下文选编码"；被追问"为什么不在入库时转义"，答上面的四上下文。
