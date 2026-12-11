// AstrBot Console iOS — 连接模型 / 存储 / 钥匙串
// 对标 DeepHarness：地址+备注+令牌进系统钥匙串；每连接独立网站数据。
import Foundation
import Security
import Combine
import SwiftUI

struct Connection: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var note: String = ""
    var url: String          // 例：http://103.149.93.127:6185/m/
    var token: String = ""   // 可选：拼进 ?token= 供 PWA 自存
    var createdAt = Date()

    var urlWithToken: URL? {
        guard var c = URLComponents(string: url) else { return nil }
        if !token.isEmpty {
            var items = c.queryItems ?? []
            items.removeAll { $0.name == "token" }
            items.append(URLQueryItem(name: "token", value: token))
            c.queryItems = items
        }
        return c.url
    }
}

enum Appearance: String, Codable, CaseIterable {
    case auto, light, dark
    var colorScheme: ColorScheme? {
        switch self { case .auto: return nil; case .light: return .light; case .dark: return .dark }
    }
}

@MainActor
final class ConnectionStore: ObservableObject {
    @Published var connections: [Connection] = []
    @Published var active: Connection
    @Published var appearance: Appearance = .auto
    @Published var showConnections = false

    private let keychainService = "com.shaobo.astrbot-console"
    private let defaults = UserDefaults.standard

    init() {
        // 对标 DeepHarness：App 直接全屏承载完整网页工作区（直控），
        // 另预置一个快速控制台连接可选切换。
        let full = Connection(name: "完整控制面板", note: "全屏直控（默认）",
                              url: "http://103.149.93.127:6185/")
        let quick = Connection(name: "快速控制台", note: "聊天/会话/服务器",
                               url: "http://103.149.93.127:6185/m/")
        connections = [full, quick]
        active = full
    }

    func load() {
        if let data = KeychainStore.read(service: keychainService, account: "connections"),
           let list = try? JSONDecoder().decode([Connection].self, from: data) {
            connections = list
            if let idx = defaults.object(forKey: "activeIndex") as? Int, idx < list.count {
                active = list[idx]
            } else { active = list[0] }
        }
        appearance = Appearance(rawValue: defaults.string(forKey: "appearance") ?? "auto") ?? .auto
    }

    func save() {
        guard let data = try? JSONEncoder().encode(connections) else { return }
        KeychainStore.write(service: keychainService, account: "connections", data: data)
        if let idx = connections.firstIndex(where: { $0.id == active.id }) {
            defaults.set(idx, forKey: "activeIndex")
        }
        defaults.set(appearance.rawValue, forKey: "appearance")
    }

    func upsert(_ conn: Connection) {
        if let idx = connections.firstIndex(where: { $0.id == conn.id }) {
            connections[idx] = conn
        } else {
            connections.append(conn)
        }
        active = conn
        save()
    }

    func remove(_ conn: Connection) {
        connections.removeAll { $0.id == conn.id }
        if active.id == conn.id { active = connections.first ?? Connection(name: "示例", url: "http://localhost:6185/m/") }
        save()
    }

    /// 连接前探测：端口可达 + PWA 首页 200（对标 DeepHarness「分别测试端口和网页响应」）
    func probe(_ conn: Connection) async -> (port: Bool, web: Bool, ms: Int) {
        let start = Date()
        var port = false, web = false
        if let u = conn.urlWithToken, let host = u.host, let portNum = u.port {
            port = await withCheckedContinuation { cont in
                var reached = false
                let hostEp = NWEndpoint.Host(host)
                let portEp = NWEndpoint.Port(rawValue: UInt16(portNum) ?? 443)
                    ?? NWEndpoint.Port(integerLiteral: 443)
                let s = NWConnection(host: hostEp, port: portEp, using: .tcp)
                s.stateUpdateHandler = { st in
                    if st == NWConnection.State.ready { reached = true; s.cancel() }
                    if st == NWConnection.State.failed { s.cancel() }
                }
                s.start(queue: .global())
                DispatchQueue.global().asyncAfter(deadline: .now() + 3) {
                    cont.resume(returning: reached)
                }
            }
        }
        if port, let u = conn.urlWithToken {
            web = await withCheckedContinuation { cont in
                var ok = false
                var req = URLRequest(url: u)
                req.timeoutInterval = 6
                URLSession.shared.dataTask(with: req) { _, resp, _ in
                    if let http = resp as? HTTPURLResponse { ok = (200...399).contains(http.statusCode) }
                    cont.resume(returning: ok)
                }.resume()
            }
        }
        return (port, web, Int(Date().timeIntervalSince(start) * 1000))
    }
}

import Network

enum KeychainStore {
    static func write(service: String, account: String, data: Data) {
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(q as CFDictionary)
        var add = q
        add[kSecValueData as String] = data
        SecItemAdd(add as CFDictionary, nil)
    }

    static func read(service: String, account: String) -> Data? {
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var out: CFTypeRef?
        SecItemCopyMatching(q as CFDictionary, &out)
        return out as? Data
    }
}