# PHP 代码审计：流程、模板与修复写法

Web 渗透是「从外面打进去」，代码审计是「从源码里把入口找出来」。两边用的是同一套漏洞认知，只是证据来源不同：一个看响应，一个看代码行。

这个目录放三样东西：审计流程、报告模板、修复 diff 的写法。首篇实操报告整理中，完成后在此登记。

---

## 1. 流程：先定 sink，再追 source

不要从第一行代码开始读。倒着来：

```
sink（危险函数） → 参数从哪来（source） → 中间有没有过滤 → 过滤能否绕过 → 能不能构造请求验证
```

### 常见 sink（PHP）

| 类型 | 函数 / 写法 | 关注点 |
|---|---|---|
| 命令执行 | `system` `exec` `shell_exec` `passthru` `popen` `proc_open` `` ` `` | 参数是否拼接了 `$_GET/$_POST` |
| 代码执行 | `eval` `assert` `create_function` `preg_replace` 带 `/e` | 是否存在可控字符串进入 |
| 文件包含 | `include` `require` `include_once` | 变量是否可控、`allow_url_include` 状态 |
| 文件操作 | `file_get_contents` `fopen` `unlink` `copy` `readfile` | 路径穿越、任意读/删 |
| 反序列化 | `unserialize` `__wakeup` `__destruct` `__toString` | 可控输入 + 可用 gadget 链 |
| SQL | 字符串拼接进 `mysqli_query` / `PDO::query` | 有没有用预处理 |
| 上传 | `move_uploaded_file` + `$_FILES['type']` | 是否信任客户端 MIME / 后缀黑名单 |
| SSRF | `curl_exec` `file_get_contents` 带 URL | 协议限制、跳转跟随、内网 IP 校验 |

### 工具怎么用

- **Semgrep**：按 sink 写规则先粗筛，人工确认。规则示例（`php-sinks.yaml`）：

```yaml
rules:
  - id: php-user-input-to-exec
    languages: [php]
    message: 用户输入进入命令执行函数
    severity: ERROR
    patterns:
      - pattern-either:
          - pattern: system(...)
          - pattern: exec(...)
          - pattern: shell_exec(...)
      - pattern-inside: |
          function $F(...) { ... }
```

- **CodeQL**：适合找「污点从 source 流到 sink」的链路，PHP 支持较弱，Java 项目更划算。
- **手工**：工具只负责缩小范围，能不能利用、怎么绕过，必须人看代码。

### 过滤为什么常失效（审计时的判断依据）

| 写法 | 问题 |
|---|---|
| `str_replace('../', '', $path)` | 可双写 `....//`、`..././` 绕过 |
| 只过滤 `<script>` | `<img onerror>`、大小写、事件属性全绕过 |
| `in_array($ext, $white)` 但取的是 `$_FILES['name']` | 后缀判断和真实落盘名不一致 |
| 黑名单后缀 | `.php5` `.phtml` `.php.jpg` + 解析漏洞 |
| `addslashes` 后拼进 SQL | 宽字节注入（GBK）、数字型不需要引号 |
| `stripos($referer, $_SERVER['SERVER_NAME'])` | 子串匹配，域名里带目标名即可绕过 |
| `intval` 只用在部分参数 | 漏掉的那个参数就是洞 |

---

## 2. 报告模板（五段式）

每篇报告固定这五段，和 `dvwa/` 目录的写法一致，方便当 checklist 复用：

````markdown
# <项目名> 代码审计报告

## 0. 概要
- 审计对象：项目 / 版本 / commit
- 代码规模：约 N 个 PHP 文件，M 行
- 结论：高危 x 个、中危 y 个、低危 z 个
- 审计方式：Semgrep 规则粗筛 + 手工回溯验证

## 1. 漏洞点（贴代码行）
`app/controller/User.php:87`
```php
$id = $_GET['id'];
$sql = "select * from users where id = $id";
$row = $db->query($sql);
```

## 2. 复现（请求 + 响应）
请求：`GET /user.php?id=1 union select 1,user(),3`
响应：页面回显 `root@localhost`

## 3. 成因
`$id` 直接拼进 SQL，未做类型转换或参数化；全局过滤器只处理了 `$_POST`，漏掉 `$_GET`。

## 4. 修复（diff）
```diff
- $sql = "select * from users where id = $id";
- $row = $db->query($sql);
+ $stmt = $db->prepare("select * from users where id = ?");
+ $stmt->execute([(int)$id]);
+ $row = $stmt->fetch();
```

## 5. 验证
改后同样请求返回空结果，注入不成立；回归测试通过。
````

> 外层用四个反引号，是因为模板内部还有 ```php 和 ```diff——外层若用三个反引号，会在第一段内层代码处提前闭合，后面的内容就变成正文了（标题、表格全乱）。

## 3. 修复写法对照

| 漏洞 | 错误写法 | 正确写法 |
|---|---|---|
| SQL 注入 | `"select * from t where id=$id"` | `prepare('... where id=?')` + `execute([(int)$id])` |
| 命令注入 | `system("ping -c 1 " . $_GET['ip'])` | `system('ping -c 1 ' . escapeshellarg($ip))`，或改用 `filter_var($ip, FILTER_VALIDATE_IP)` |
| 文件包含 | `include $_GET['page']` | 白名单映射：`$map = ['home'=>'home.php']`；`include $map[$page] ?? '404.php'` |
| 文件上传 | 校验 `$_FILES['type']` | 白名单后缀 + `finfo_file()` 验真实 MIME + 重命名 + 上传目录禁止解析 |
| 反序列化 | `unserialize($_COOKIE['data'])` | `unserialize($data, ['allowed_classes' => false])`，或改 JSON |
| SSRF | `curl_exec($url)` | 协议白名单 + 禁止跳转 + 解析后校验 IP 不在内网段 |
| XSS | `echo $_GET['q']` | `htmlspecialchars($q, ENT_QUOTES, 'UTF-8')` 或模板引擎自动转义 |

**修复要落到「哪一行改成什么」，不是「建议加强过滤」。** 面试官问「你怎么修」，答不出 diff 就等于没做过。

---

## 4. 进度

- [ ] 首篇：开源 PHP 项目白盒审计报告（选型中，倾向小体积 CMS）
- [ ] 第二篇：同一项目的「过滤可绕过」对照（补 Medium 难度思路）
