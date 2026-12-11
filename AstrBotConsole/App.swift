// AstrBot Console iOS — App 入口
// 对标 App Store「DeepHarness」(id6834809690) 的结构：
//   原生连接管理（多连接/备注/探测/钥匙串/每连接独立网站数据）
//   + 全屏 WKWebView 承载 PWA（/m/）+ 外观双向同步 + 安全区保留。
import SwiftUI

@main
struct AstrBotConsoleApp: App {
    @StateObject private var store = ConnectionStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(store.appearance.colorScheme)
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: ConnectionStore

    var body: some View {
        Group {
            if store.connections.isEmpty {
                ConnectionListView()
            } else {
                ConsoleWebView(connection: store.active)
                    .ignoresSafeArea(.container, edges: .bottom)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Menu {
                                ForEach(store.connections) { conn in
                                    Button {
                                        store.active = conn
                                    } label: {
                                        Label(conn.name, systemImage:
                                            store.active.id == conn.id ? "checkmark" : "circle")
                                    }
                                }
                                Divider()
                                Button("连接管理…", systemImage: "gearshape") {
                                    store.showConnections = true
                                }
                            } label: {
                                Image(systemName: "ellipsis.circle")
                            }
                        }
                    }
                    .sheet(isPresented: $store.showConnections) {
                        ConnectionListView()
                    }
            }
        }
        .task { store.load() }
    }
}