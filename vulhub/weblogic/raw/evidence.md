# 证据索引（D19，Weblogic）

时间一律 UTC，北京时间加 8 小时。`01`–`08` 是 Kali 上 `~/pt/D19/` 里用 `tee` 存的原件，经 `VBoxManage guestcontrol copyfrom` 原样取回。

## Kali 侧：用户亲手发的请求

| 文件 | 字节 | 时间 | 内容 |
|---|---|---|---|
| [01-baseline.txt](01-baseline.txt) | 1324 | 05:18:24 | `GET /`：404，Weblogic 默认错误页（`Error 404--Not Found`、引 RFC 2068），`X-Powered-By: Servlet/2.5 JSP/2.1`，**无 `Server:` 头** |
| [02-t3hello.txt](02-t3hello.txt) | 49 | 约 05:2x | T3 握手：`RECV: b'HELO:10.3.6.0.false\nAS:2048\nHL:19\n\n'`——服务端自报版本。脚本 [scripts/t3hello.py](scripts/t3hello.py) |
| [03-exploit-jrmpclient.txt](03-exploit-jrmpclient.txt) | 778 | 09:38 | T3 第 1 发（裸 ysoserial `JRMPClient`，exploit-db 44553 骨架）：`handshake successful` → `recv length:1691` → payload hex → `response:` 为空。脚本 [scripts/exploit-44553-py3.py](scripts/exploit-44553-py3.py) |
| [04-payload3-hex.txt](04-payload3-hex.txt) | 814 | 09:4x | tdy218 fork 生成的 `JRMPClient3` payload（hex），`StreamMessageImpl` 开头，回连地址 `192.168.56.103:1099` 已嵌。**陪练经 flash-mech 生成**，不是用户亲手 |
| [05-exploit-jrmpclient3.txt](05-exploit-jrmpclient3.txt) | 88 | 09:50 | T3 第 2 发：握手成功后 poc 在 `checkVulResult` 崩（移植 bug），response 为空=服务端没回话。脚本 [scripts/wls-2628-poc-py3.py](scripts/wls-2628-poc-py3.py) |
| [06-wls-wsat.txt](06-wls-wsat.txt) | 993 | 10:25:34 | `GET /wls-wsat/CoordinatorPortType`：200 服务信息页，入口在 |
| [07-xmldecoder-payload.xml](07-xmldecoder-payload.xml) | 685 | 10:51 | 10271 第 4 发的 XML（打通的那版，`<void class=…>`）。前 3 发的 XML 没单独存，结构见 README 3.1 表 |
| [07-wls-wsat-post.txt](07-wls-wsat-post.txt) | 5564 | 10:51:05 | 第 4 发的 HTTP 应答：500 + SOAP Fault，`ArrayIndexOutOfBoundsException`，堆栈 `ObjectHandler.dequeueResult → XMLDecoder.readObject → WorkContextXmlInputAdapter.readUTF:111`。**同文件名被四发依次覆盖，只留下最后一发**；第 3 发的 `ClassCastException` Fault 只在对话里 |
| [08-console-login.txt](08-console-login.txt) | 1200 | 11:08:41 | `GET /console/login/LoginForm.jsp`：200，头里**无 `Server:`**，前 1200 字节无版本号 |

## 容器侧：陪练经 `docker exec` / `docker logs` 取

| 文件 | 时间 | 内容 |
|---|---|---|
| [container-landing.txt](container-landing.txt) | 11:13:48 | `/tmp/` 列表（`d19-success` 0 字节 `root:root`）、`stat`（mtime `10:51:05.912926403`）、容器内 `id`（`uid=0(root)`）、1 号进程（`startWebLogic.sh`）、JDK 版本（1.6.0_45） |
| [container-logs.txt](container-logs.txt) | 约 11:13 | `docker logs` 全文，280 行。关键行：228、238 T3 第 1 发 CCE；258、268 T3 第 2 发 unread block data；277 10271 第 1 发；279 10271 第 2 发。**10271 打通的那一发不在里面**（这个端点把异常回给客户端、不写容器日志） |

## 白盒：字节码（陪练派 flash-mech 从容器 jar 解出、Kali 上 javap、取回）

| 文件 | 大小 | 内容 |
|---|---|---|
| [03-msgabbrev-javap.txt](03-msgabbrev-javap.txt) | 108 KB | `wlthint3client.jar` 里的 `MsgAbbrevInputStream`（+内部类）、`ChunkedObjectInputStream`（+内部类）。`readClassDescriptor` 在第 740 行起 |
| [05-inbound-javap.txt](05-inbound-javap.txt) | 83 KB | `InboundMsgAbbrev`（+内部类）、运行时那份 `MsgAbbrevInputStream`。`getAbbrev` 在第 124 行 |
| [05-outbound-javap.txt](05-outbound-javap.txt) | 72 KB | `MsgAbbrevOutputStream`（+内部类）。`writeClassDescriptor` 第 346 行起，`writeImmutable` 第 1151 行起 |
| [05-streammessageimpl-javap.txt](05-streammessageimpl-javap.txt) | 120 KB | 容器里的 `weblogic.jms.common.StreamMessageImpl`，`serialVersionUID = 7748687583664395357` |

两个 jar（`wlthint3client.jar` 和 `com.bea.core.weblogic.rmi.client_1.11.0.0.jar`）里同名类 md5 一致，javap 的就是运行时那份字节码。

## 脚本

| 文件 | 说明 |
|---|---|
| [scripts/t3hello.py](scripts/t3hello.py) | T3 握手探测，用户亲手写的第一版原样 |
| [scripts/env.sh](scripts/env.sh) | `JAVA_TOOL_OPTIONS`，等号形式，java 25 实测可用 |
| [scripts/exploit-44553-py3.py](scripts/exploit-44553-py3.py) | exploit-db 44553 的 py3 移植，三处改动记在文件头。**没打通** |
| [scripts/wls-2628-poc-py3.py](scripts/wls-2628-poc-py3.py) | tdy218 poc 的 py3 移植，payload 从文件读。**没打通**；`checkVulResult` 里对 str 调 `.decode` 的 bug 没修 |

## 工具版本（不进仓库，只在 Kali）

- `~/pt/D19/yso-pribeta.jar`：brianwrf fork `0.0.6-pri-beta`，50667530 字节，md5 `78f1eabc08feacb342426617cbceb5ed`
- `~/pt/D19/yso-tdy218.jar`：tdy218 fork v0.1，7319465 字节，md5 `669bc6d47522fc77d777daff6d7e7e4c`
