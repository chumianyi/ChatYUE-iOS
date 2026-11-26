# ChatYUE iOS

ChatYUE 3.1 的 iOS 客户端。Dart / Flutter 编写，最低 iOS 15，iOS 26 及以上启用液态玻璃；默认 Material 3，可在设置中切换 Miuix 风格。

## 功能

- ChatYUE TCP 主链路：注册、账号密码登录、Cookie 恢复、退出登录
- 登录后自动同步云端会话，30 天 Cookie
- 会话列表、搜索、新建、重命名、删除、滑动删除
- 流式对话、思考过程折叠、停止生成、重新生成、错误重试
- `thinking` / `fast` 双模式，Bing 联网搜索
- 全局/单轮系统提示词，4000 字上限
- 图片本机预览；TCP 通道只传附件名，不上传图片
- M3 / Miuix 双主题、强调色、字号、浅色/深色/跟随系统
- iOS 26+ 原生 `UIGlassEffect`（运行时反射），低版本回退 `UIBlurEffect`
- 原生 PHPicker 选图、原生打开链接、原生触感反馈

## 环境

- Flutter 3.50.1 / Dart 3.14.0
- Xcode 16.4 或更高
- iOS Deployment Target 15.0
- Bundle ID `com.chatyue.app`

工程刻意保持零第三方 pub 依赖，网络层直接使用 `dart:io` 的 `WebSocket` 和 `HttpClient`，避免 CocoaPods 与插件带来的构建变量。

## 构建

本仓库不在本地编译 iOS；由 GitHub Actions 的 macOS runner 构建未签名 IPA。

```bash
flutter pub get
flutter analyze
flutter build ios --release --no-codesign
mkdir -p Payload
cp -R build/ios/iphoneos/Runner.app Payload/
zip -r ChatYUE-3.1-unsigned.ipa Payload
```

产物是未签名 IPA，需要自行用 ESign、AltStore、企业证书或开发者证书签名后安装。

## 目录

```
lib/
  main.dart            启动、错误捕获、原生玻璃
  app.dart             根壳与三 Tab 玻璃底栏
  models.dart          设置、认证、消息、会话模型
  store.dart           原生桥、本地 JSON 持久化、AppState
  net.dart             TCP WebSocket 客户端
  theme.dart           M3 / Miuix 主题
  widgets.dart         玻璃卡片、背景、通用组件
  markdown.dart        轻量 Markdown 渲染
  home_page.dart       会话列表
  chat_page.dart       聊天页
  message_bubble.dart  消息气泡
  account_page.dart    登录 / 注册 / 同步 / 诊断
  settings_page.dart   设置
  about_page.dart      关于
ios/Runner/
  AppDelegate.swift    原生桥、液态玻璃、PHPicker
  Info.plist           ATS、权限、显示名
docs/TCP-PROTOCOL.md   TCP 协议
```

## 协议

见 [docs/TCP-PROTOCOL.md](docs/TCP-PROTOCOL.md)。

## 已知边界

- Cookie 为明文 JSON，未接入 Keychain。
- 暂未实现 Android 版的第三方 OpenAI-compatible Provider 管理、Agent/反思、全局画像/技能/知识库；TCP 模式下 Android 本身也会关闭 Agent 与反思。
- iOS 26 液态玻璃走运行时反射，真实观感受系统版本与“减弱透明度”设置影响。

## License

MIT
