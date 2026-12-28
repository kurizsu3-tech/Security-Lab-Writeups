# 证据索引（D18，Struts2 S2-045）

时间一律 UTC，北京时间加 8 小时。`01`–`09` 是 Kali 上 `~/pt/D18/` 里用 `tee` 存的原件，经 `VBoxManage guestcontrol copyfrom` 原样取回，两边字节数核对一致。

## Kali 侧：用户亲手发的请求

| 文件 | 字节 | 谁发的 | 时间 | 内容 |
|---|---|---|---|---|
| [01-baseline.txt](01-baseline.txt) | 1330 | **陪练经通道补取** | 08:54:56 | `GET /`：200，上传表单页，`Server: Jetty(9.2.11.v20150529)`。用户 06:18 首跑的文件是 0 字节（哪条命令清空它的没查明），内容只留在对话里：`Content-Length: 1078` |
| [03-poc-ognl.txt](03-poc-ognl.txt) | 757 | 用户 | 07:19:09 | 官方 PoC：响应头 `vulhub: 54289`，响应体变成「上传结果」页（495 字节） |
| [04-runtime-direct.txt](04-runtime-direct.txt) | 742 | 用户 | 08:52:25 | 第 4 步直接调 `Runtime`：没有 `x` 头，200，结果页 |
| [05-rce-echo.txt](05-rce-echo.txt) | 742 | 用户 | 09:54:09 | 第 5 步只清名单：无回显，200，结果页 |
| [06-rce.txt](06-rce.txt) | 156 | 用户 | 10:19:30 | 第 6 步：响应头只剩 `Date / Server / Transfer-Encoding: chunked`，响应体 `uid=0(root) gid=0(root) groups=0(root)`。curl 报 `(18)` |
| [07-fingerprint-404.txt](07-fingerprint-404.txt) | 1330 | 用户 | 10:36:47 | `GET /notexist.action`：200，表单页 |
| [08-fingerprint-other-ext.txt](08-fingerprint-other-ext.txt) | 508 | 用户 | 10:57:38 | `GET /notexist.txt`：404，`Powered by Jetty://` |
| [09-get-doUpload-action.txt](09-get-doUpload-action.txt) | 1330 | 用户 | 11:08:51 | `GET /doUpload.action`：200，表单页 |

没有 `02`：HEAD 对照那一步没存文件，内容只在对话里（只有头，`Content-Length: 1077`）。

## 容器侧：陪练经 `docker exec` / `docker logs` 取

| 文件 | 时间 | 内容 |
|---|---|---|
| [container-landing.txt](container-landing.txt) | 10:25:16 | `/tmp/d18-success` 的 `ls`、`stat`、`cat`；容器内 `id`、`date`；1 号进程的 `/proc/1/status` 前六行 |
| [container-logs.txt](container-logs.txt) | 约 10:25 | `docker logs` 全文，967 行。**取于 RCE 之后、B 块之前**，不含 B 块三次 GET。关键行：123、220、381、414、543 五条 `is excluded`；189、609 等解析异常（每条末尾是 payload 原文）；640–967 `Response is committed` |
| [container-jars.txt](container-jars.txt) | RCE 后 | 相关 jar 的位置（struts2-core 2.3.30、xwork-core 2.3.30、ognl 3.0.19、commons-fileupload 1.3.2、commons-io 2.2）和 1 号进程命令行 |
| [struts-default-excluded-classes.txt](struts-default-excluded-classes.txt) | RCE 后 | 从 `struts2-core-2.3.30.jar` 解出的 `struts-default.xml` 第 38–64 行：`struts.excludedClasses`、`struts.excludedPackageNames` |
| [app-struts-xml.txt](app-struts-xml.txt) | B 块 | 应用自己的 `struts.xml`（源码和 `target` 下两份，内容相同）与 `WEB-INF/web.xml` |
| [app-FileUploadAction-java.txt](app-FileUploadAction-java.txt) | B 块 | 应用的 action 源码：`input()`、`upload()` 都无条件返回 `SUCCESS` |
| [struts-default-properties-and-webapp.txt](struts-default-properties-and-webapp.txt) | B 块 | 框架 `default.properties` 里和今天有关的几项（第 69、85、109、140、205、208 行）和 webapp 文件清单（只有三个文件，没有校验文件） |

## 陪练的宿主侧探测

[coach-probes.md](coach-probes.md)。这些探测不是证据轮，请求原文都留在 `container-logs.txt` 的 `InvalidContentTypeException … content type header is %{…}` 行里。

## 仓库外的文件

- `D:\Dev\vulhub\struts2\s2-045\docker-compose.override.yml`：端口覆盖，8091 → 8080。
- `C:\Users\NoVirus_1\AppData\Local\Temp\d18-whitebox\`：拷出来的 `struts2-core-2.3.30.jar`、`xwork-core-2.3.30.jar` 和解出的两个文件。临时目录，不在仓库里。
