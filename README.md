# AstrBot Console iOS（对标 App Store「DeepHarness」id6834809690 的薄壳结构）

把 **AstrBot 移动控制台 PWA**（`http://<host>:6185/m/`）包进原生 iOS 壳：
原生连接管理 + 全屏 WKWebView + 钥匙串 + 每连接独立网站数据 + 外观双向同步。
PWA 负责全部业务界面（微信风四 Tab），壳只管"连接与承载"——与 DeepHarness 同一分工。

## 文件
| 文件 | 职责 |
|---|---|
| `App.swift` | 入口；无连接→连接管理页；有连接→全屏 WebView + 顶栏 ⋮ 切换连接 |
| `Store.swift` | Connection 模型 / ConnectionStore / KeychainStore / 端口+网页探测 |
| `ConnectionListView.swift` | 多连接列表、备注、切换、滑动删除/编辑、粘贴带令牌启动链接导入、外观分段选择 |
| `ConsoleWebView.swift` | WKWebView 容器：每连接独立 `WKWebsiteDataStore`、安全区、外观注入脚本 `__amoApplyNativeTheme` |
| `project.yml` | XcodeGen 工程（iOS 17、NSAppTransportSecurity 允许局域网 http） |
| `build.sh` | xcodegen + xcodebuild archive/export 一键出 IPA |
| `.github/workflows/ios.yml` | GitHub Actions macOS runner 出**未签名 IPA**（侧载/AltStore 用） |

## 出包
```bash
# Mac 本地（有开发者证书）
brew install xcodegen && ./build.sh
# 或推上去让 GitHub Actions 出未签名包（Actions 页下载 artifact）
```
未签名 IPA 侧载：AltStore / Sideloadly / 爱思助手 拖入即可；上架走 Xcode → Archive → Distribute。

## 与 PWA 的桥（已约定）
- `?token=` 启动链接：壳拼进 URL，PWA 自存 localStorage 并抹掉参数
- 外观：壳写 `localStorage["amo-theme-native"]` + 派发 `amo-native-theme` 事件，PWA 优先采用
- 每连接独立数据store：令牌/主题/缓存互不串味（对标 DeepHarness「独立网站数据」）

## 连接指南（App 内文案源）
1. 电脑端确认 AstrBot 在跑：`docker ps | grep DeepSeek-Amo`
2. 同一 Wi-Fi：完整控制面板 `http://<服务器IP>:6185/`（默认连接）；快速控制台 `/m/`；Tailscale 用其分配地址
3. 粘贴带令牌链接免登录：`http://<host>:6185/?token=<dashboard token>`（仪表盘壳支持 ?token= 直存）
   （token 在仪表盘 localStorage 或 cmd_config dashboard 配置里）