# D16 · Shiro-550（CVE-2016-4437）原始证据索引

> 采集时间：2026-12-23 ~ 12-24（UTC 时间戳以文件内为准）。环境：宿主 Docker `cve-2016-4437-web-1`（Shiro 1.2.4，Spring Boot，容器 root），攻击机 Kali `192.168.56.103`。

## 文件清单

| 文件 | 内容 | 时间（UTC） |
|---|---|---|
| `fingerprint.txt` | `rememberMe=1` → `Set-Cookie: rememberMe=deleteMe`（指纹：rememberMe 链启用） | 12-23 02:26 |
| `payload.ser` | A 块 RCE 用的 CB1 payload（`touch /tmp/success16`），Java 序列化流 2777 字节 | 12-23 02:58 |
| `rememberMe.txt` | A 块的 rememberMe Cookie（默认密钥加密，Base64 3736 字符） | 12-23 03:02 |
| `rce-response.txt` | A 块发 Cookie 的响应：`http=302`（无回显利用） | 12-23 03:05 |
| `rce-verification.txt` | 容器内 `/tmp/success16` 存在、mtime、`uid=0(root)` | 12-23（12-24 归档） |
| `payload17.ser` | 对照实验 payload（`touch /tmp/success17`），与 A 块同构 | 12-24 05:2x |
| `rememberMe17.txt` | 对照·正确密钥加密的 Cookie | 12-24 05:2x |
| `rememberMe17bad.txt` | 对照·错误密钥（16 个零字节）加密的 Cookie | 12-24 05:2x |
| `wrongkey-headers.txt` | 错误密钥请求的响应头：**`rememberMe=deleteMe`**（解密失败信号） | 12-24 05:23:37 |
| `key-oracle-verification.txt` | 容器内 `/tmp/success17` 存在（正确密钥所留）、mtime `05:23:37`、root | 12-24 |

## 关键结论

1. **RCE**：12-23 03:05（UTC），发正确密钥 Cookie 后容器出现 `/tmp/success16`，root 身份
2. **密钥是唯一闸门**：12-24 05:23 对照实验——同一 payload17.ser，正确密钥 → `success17` 落地；错误密钥 → 无落地 + `deleteMe`。「换 key」修复有效性的直接证据
3. **`deleteMe` 非漏洞信号**：正确密钥的成功利用同样可能伴随 `deleteMe`（gadget 执行后还原登录用户抛异常）；它只证明 rememberMe 链启用/解密失败

## 攻击机上保留的文件（Kali `~/pt/D16/`）

`ysoserial-all.jar`（v0.0.6，59 MB）、`yso.sh`（JDK 21 加 `--add-opens` 启动器）、`ShiroEncode.java/.class`、`payload.ser`、`payload17.ser`、`rememberMe*.txt`、`fingerprint.txt`、`rce-response.txt`、`wrongkey-headers.txt`
