# ChatYUE TCP 协议 v1

ChatYUE 3.1 的 iOS 客户端与 Android 3.1 共用同一套 TCP 网关。传输层是 WebSocket 文本帧，地址：

- 主链路：`ws://103.236.99.177:24512/chatyue`
- 健康检查：`http://103.236.99.177:24512/chatyue/health`

服务端在 24514 内部端口运行 Python 网关，由 nginx 在 24512 的 `/chatyue` 路径反向代理。普通 HTTP 客户端仍可访问旧版 OpenAI 兼容接口；TCP 客户端只使用本协议。

## 信封格式

每帧是一个 JSON 对象，字段允许嵌套：

```json
{"v":1,"id":"客户端生成的请求 id","type":"请求或事件类型","data":{}}
```

服务端回包沿用同一个 `id`。请求的回执类型通常是 `xxx.ok`，流式对话使用 `chat.*` 事件，错误统一为 `error` 或 `chat.error`。

## 请求类型

| type | 作用 |
|---|---|
| `register` | 注册并直接登录 |
| `login` | 账号密码登录，签发 Cookie，并同步云端会话 |
| `resume` | 用已有 Cookie 恢复登录，并同步云端会话 |
| `logout` | 注销当前 Cookie |
| `history` | 拉取会话列表，或拉取单个会话的消息 |
| `conversation.create` | 新建会话 |
| `conversation.rename` | 重命名会话 |
| `conversation.delete` | 删除会话 |
| `chat` | 发送消息，流式返回；`regen=true` 表示重新生成 |
| `ping` | 心跳，服务端回 `pong` |

## 注册与登录

```json
{"v":1,"id":"1","type":"register","data":{
  "username":"chumian","password":"123456","nickname":"初眠"
}}
```

- 用户名 3–32 位，支持中英文、数字、`_`、`.`、`-`
- 密码 6–64 位
- 注册成功后账号密码可直接登录

成功回执：

```json
{"v":1,"id":"1","type":"auth.ok","data":{
  "cookie":"<48 位十六进制令牌>",
  "user":{"id":1,"username":"chumian","nickname":"初眠","created_at":1790000000},
  "expires_in":2592000,
  "is_new":true
}}
```

`register`、`login`、`resume` 成功后，服务端紧接着推送云端会话：

```json
{"type":"sync.conversation","data":{
  "conversation":{"id":"...","title":"...","created_at":...,"updated_at":...},
  "messages":[{"id":"...","role":"user","content":"...","reasoning":null,"meta":null,"created_at":...}]
}}
{"type":"sync.done","data":{"conversations":3,"messages":57}}
```

Cookie 有效期 30 天，服务端存 SQLite，多端可同时在线。图片只回显附件名和数量，不写入数据库。

## 对话

```json
{"v":1,"id":"7","type":"chat","data":{
  "cookie":"...",
  "conversation_id":"可空，空则自动新建",
  "content":"帮我总结一下今天的科技新闻",
  "mode":"thinking",
  "search":true,
  "search_query":"可选，默认用 content 检索",
  "system":"可选，最多 4000 字，作为本轮系统提示词",
  "regen":false,
  "attachments":[{"type":"image","name":"a.jpg"}]
}}
```

- `mode=thinking` → `GLM-4.1V-Thinking-Flash`
- `mode=fast` → `glm-4.7-flash`
- `search=true` 时先调用 Bing，再把搜索结果作为参考资料交给模型
- `system` 只影响本轮，不写入历史消息正文
- `regen=true` 时复用上一条用户消息，不新增用户气泡

流式事件顺序：

1. `chat.search`：仅联网时出现，返回 Bing 结果
2. `chat.start`：`{conversation_id,user_message_id,model,mode,search,attachments}`
3. `chat.reasoning`：思考增量，仅 thinking 模式
4. `chat.delta`：正文增量
5. `chat.done`：`{conversation_id,message_id,content,reasoning,search,title}`

失败示例：

```json
{"v":1,"id":"7","type":"chat.error","data":{"code":"llm_error","message":"模型调用失败"}}
```

Bing 结果结构：

```json
{"type":"chat.search","data":{"results":[
  {"title":"标题","url":"https://...","snippet":"摘要"}
],"error":"可选"}}
```

## 错误码

| code | 含义 |
|---|---|
| `bad_json` | JSON 解析失败 |
| `unknown_type` | 未知请求类型 |
| `bad_request` | 参数不合法 |
| `auth` | Cookie 失效或账号密码错误 |
| `llm_error` | 上游模型失败 |
| `server_error` | 服务内部错误 |
| `too_large` | 单帧超过 1 MB |

## iOS 客户端约定

- 连接时 `User-Agent` 为 `ChatYUE-iOS/3.1 (iOS <版本>; <机型>)`，服务端 nginx 日志据此识别设备。
- Cookie 保存在 Application Support/ChatYUE/auth.json；当前版本为明文 JSON，未使用 Keychain。
- 图片通过 PHPicker 选择后仅在本机预览，TCP 通道只发送附件名，不上传字节。
- 断线后由客户端重连，重连成功后用 Cookie 发送 `resume`。
- 流式事件按 60ms 节流刷新 UI，`chat.done` 后落盘。
