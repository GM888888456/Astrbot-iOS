// AstrBot Console iOS — 全屏 WKWebView 容器
// 对标 DeepHarness：全屏网页体验、保留系统安全区域、无多余工具栏；
// 每连接独立网站数据（WKWebsiteDataStore per connection identifier）；
// 外观双向同步（原生主题 → localStorage["amo-theme-native"] + 事件；PWA 侧读取）。
import SwiftUI
import WebKit

struct ConsoleWebView: UIViewRepresentable {
    let connection: Connection

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        // 每连接独立网站数据：令牌/主题/缓存互不串味
        config.websiteDataStore = WKWebsiteDataStore(
            forIdentifier: UUID(uuidString: connection.id.uuidString) ?? UUID()
        )
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")

        // 外观同步：原生主题变化时写入 PWA 约定键并派发事件
        let themeScript = """
        window.__amoApplyNativeTheme = function (mode) {
          try { localStorage.setItem('amo-theme-native', mode); } catch (e) {}
          window.dispatchEvent(new CustomEvent('amo-native-theme', { detail: mode }));
        };
        """
        // Uninstall leftover Service Worker / clear caches: stale cache slows loads
        let swScript = """
try { if (navigator.serviceWorker) { navigator.serviceWorker.getRegistrations().then(function (rs) { rs.forEach(function (r) { r.unregister(); }); }); } } catch (e) {}
try { if (window.caches) { caches.keys().then(function (ks) { ks.forEach(function (k) { caches.delete(k); }); }); } } catch (e) {}
"""
        let userScript = WKUserScript(source: themeScript + swScript,
                                      injectionTime: .atDocumentEnd,
                                      forMainFrameOnly: true)
        config.userContentController.addUserScript(userScript)

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never // 安全区由 SwiftUI 层控制
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        if #available(iOS 16.4, *) { webView.isInspectable = true }
        context.coordinator.webView = webView
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard let url = connection.urlWithToken else { return }
        if context.coordinator.loadedURL != url {
            context.coordinator.loadedURL = url
            var req = URLRequest(url: url)
            req.cachePolicy = .reloadIgnoringLocalCacheData   // 永远绕开本地缓存，改完即见
            webView.load(req)
        }
        context.coordinator.applyTheme(to: webView)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        var webView: WKWebView?
        var loadedURL: URL?

        @MainActor
        func applyTheme(to webView: WKWebView) {
            let scheme = UserDefaults.standard.string(forKey: "appearance") ?? "auto"
            let mode: String
            switch scheme {
            case "light": mode = "light"
            case "dark": mode = "dark"
            default:
                mode = UITraitCollection.current.userInterfaceStyle == .dark ? "dark" : "light"
            }
            let js = "window.__amoApplyNativeTheme && window.__amoApplyNativeTheme('\(mode)');"
            webView.evaluateJavaScript(js, completionHandler: nil)
        }
    }
}

// 根视图按连接切换时重建容器（数据store 随 identifier 走）
extension ConsoleWebView: Equatable {
    static func == (lhs: ConsoleWebView, rhs: ConsoleWebView) -> Bool {
        lhs.connection.id == rhs.connection.id
    }
}