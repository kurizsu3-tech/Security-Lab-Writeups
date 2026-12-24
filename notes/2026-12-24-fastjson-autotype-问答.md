# Fastjson autoType 陪练问答 · 2026-12-24（D17）

> 打 Fastjson 1.2.24 时的原理问答，精简版；提问来自当天辅助会话，细节展开在会话里。

## 1. 「回显 JSON 就能确认用的是 Fastjson 吗？」——确认不了，这句说过头了

- **响应方向的 JSON 和解析方向是两个东西**：响应里那段 JSON 是 Web 层序列化器输出的——本应用是 Spring Boot，默认用 Jackson 序列化，跟「请求体用什么解析器」没有任何关系
- 单看「解析并回显字段」，Jackson、Gson、org.json 都能做到，分不出来
- **基线 POST 真正证明的**：这个端点收 JSON、结构化地解析了（字段被读进去又吐出来）、可控数据进入服务端处理逻辑——攻击面在这，这就够了
- **真正确认 Fastjson 靠 `@type` 探针**：`"@type":"类名"` 是 Fastjson 独有的扩展语法，开着 autoType 会**真的按名字加载并实例化类**。发一个不存在的类名：Fastjson 报它的特征错（`type not match`）；Jackson/Gson 把 `@type` 当普通字段名忽略，绝不会去加载类
- 三步分工：**基线 = 证明攻击面，`@type` 探针 = 确认解析器 + autoType，JdbcRowSetImpl = 利用**。基线不能跳——没有「正常长什么样」，后面的报错分不清是解析器特征还是别的故障

## 2. 「为什么这边解析的方式和官方不同？」（根位置 `@type` 被拒、嵌套位置能通）

- **先纠正前提：解析器没有「不同」——两边都是同一个 fastjson 1.2.24，不同的是 JSON 落进哪条解析分支**
- **证据链（白盒拆 jar + 实测）**：入口是**类型化解析**——`FastjsondemoApplication` 注册 `FastJsonHttpMessageConverter`，`JSONController.setUser(@RequestBody User)`，请求体按 `User.class` 固定类型解析
- **顶层平铺 `@type` → 被拒**：这条分支带着「必须是 User」的预期（expectClass），`JdbcRowSetImpl ≠ User` → 抛 `type not match`，**连实例化都没发生**（1389 监听无任何连接进来），setter 根本没执行
- **嵌进字段值 → setter 真的触发**：未知字段 `"b"`（官方 README 的真实形状）的值没法套类型，丢给**通用解析分支**——等价于 `JSON.parse(text)`，没有 expectClass 限制，1.2.24 也没有黑名单，写什么类就实例化什么类。`"b"` 这个随意字段名其实是**给 typed 入口留的逃生门**：字段名任意（只要不是 name/age），要紧的是把 gadget 塞进「值」的位置
- 附带实测：已知字段 `"name":{...}`（String 类型）嵌套同样能通——字段值位置的 `@type` 都到不了那个检查。「为什么 String 字段也不拦」没逐行验完，**待验证**
- **「官方」和「这边」的关系是反的**：官方 README 的 payload 不是理想化的标准形——它**本来就长成适配这个入口的样子**（`"b"` 嵌套 + marshalsec RMI）。很多教程只抄平铺写法，换个应用就失效，原因全在这

## 3. 和 D15 同一条工程教训的两面

| | 引擎 | 入口决定的事 |
|---|---|---|
| Log4j2 | `${...}` lookup 引擎 | 嵌套 lookup 必须写在**会被重扫的位置**（内层自身闭合），写错位置就是死 payload |
| Fastjson | autoType 实例化引擎 | `@type` 必须落在**走通用分支的位置**（字段值里），放顶层就被 expectClass 拦死 |

一句话总结（面试能用）：**CVE 描述的是库的缺陷，PoC 描述的是"某个入口怎么把这个缺陷喂出来"——同一个 CVE 换个应用，payload 形状就要跟着入口的解析路径重排。**
