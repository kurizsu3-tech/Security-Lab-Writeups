# D17 · Fastjson 1.2.24（CVE-2017-18349）原始证据索引

> 采集时间：2026-12-24（UTC 时间戳以文件内为准）。环境：宿主 Docker `1224-rce-web-1`（Spring Boot + fastjson-1.2.24.jar，JDK 1.8.0_102，root），攻击机 Kali `192.168.56.103`（HTTP 8000 + LDAP 1389，复用 D15 工具）。

## 文件清单

| 文件 | 内容 | 时间（UTC） |
|---|---|---|
| `baseline.json` | 正常 POST 的 200 回显（解析器工作正常的基线） | 06:15 前后 |
| `fingerprint-probe.json` | `{"@type":"com.nonexistent.Foo"}` → 500 `"type not match"`（Fastjson 特征指纹 + 信息泄露） | 06:22 |
| `rce-response.json` | 用户正式发字段位置 payload 的响应：500 `"set property error, autoCommit"`（事后残留异常） | 06:41 |
| `Exploit17.java` / `Exploit17.class` | 落地类（static 块 `touch /tmp/d17-success`；class 版本 52，`--release 8` 编译） | 12-24 编译 |
| `rce-verification.txt` | 容器内 `/tmp/d17-success` 存在、mtime `06:41:21`、`uid=0(root)` | 06:41 |
| `app-error-messages.txt` | 四次请求的应用日志错误行 + 容器内 jar 清单（`BOOT-INF/lib/fastjson-1.2.24.jar`） | 06:22~06:41 |

## 关键结论

1. **RCE**：06:41:21 UTC，字段位置 `@type` payload 触发 JNDI → LDAP Reference → 远程类加载 → static 块，root 落地
2. **根 vs 字段 `@type`**：根位置经 User 的 JavaBeanDeserializer 做**类型兼容检查**（非 User 子类 → `type not match`，实例化不发生）；字段位置走字段反序列化路径无此检查——官方 README 的根位置 PoC 在这套环境撞墙，字段位置才通
3. **报错≠没执行**：`set property error, autoCommit` 是对象塞回 String 字段的失败，此时命令已执行（同 Shiro 的 deleteMe 道理）
4. **版本证据**：容器白盒核实 fastjson-1.2.24.jar；报错文案可作版本预言机（type not match / autoType is not support / safeMode）

## 攻击机上保留的文件（Kali `~/pt/D17/`）

`Exploit17.java/.class`、`ldap_server.py`（复制自 D15）、`baseline.json`、`fingerprint-probe.json`、`rce-response.json`
