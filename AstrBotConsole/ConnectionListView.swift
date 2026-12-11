// AstrBot Console iOS — 连接管理页
// 对标 DeepHarness：多连接保存/备注/切换、连接前测试端口与网页响应、粘贴带令牌启动链接导入。
import SwiftUI

struct ConnectionListView: View {
    @EnvironmentObject private var store: ConnectionStore
    @State private var editing: Connection?
    @State private var pasteText = ""
    @State private var probeResult: (port: Bool, web: Bool, ms: Int)?
    @State private var probing = false

    var body: some View {
        NavigationStack {
            List {
                Section("连接") {
                    ForEach(store.connections) { conn in
                        Button {
                            store.active = conn
                            store.save()
                            store.showConnections = false
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(conn.name).font(.headline)
                                    if store.active.id == conn.id {
                                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint)
                                    }
                                }
                                Text(conn.url).font(.caption).foregroundStyle(.secondary)
                                if !conn.note.isEmpty {
                                    Text(conn.note).font(.caption2).foregroundStyle(.tertiary)
                                }
                            }
                        }
                        .swipeActions {
                            Button(role: .destructive) { store.remove(conn) } label: { Label("删除", systemImage: "trash") }
                            Button { editing = conn } label: { Label("编辑", systemImage: "pencil") }
                        }
                    }
                }
                Section("粘贴启动链接（含令牌）") {
                    TextField("http://host:6185/m/?token=…", text: $pasteText)
                        .textInputAutocapitalization(.never).keyboardType(.URL)
                    Button("导入") { importLink() }.disabled(pasteText.isEmpty)
                }
                Section("外观") {
                    Picker("主题", selection: $store.appearance) {
                        ForEach(Appearance.allCases, id: \.self) { a in
                            Text(a == .auto ? "跟随系统" : a == .light ? "浅色" : "深色").tag(a)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: store.appearance) { _, v in store.save() }
                }
            }
            .navigationTitle("连接管理")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { editing = Connection(name: "新连接", url: "http://") } label: { Image(systemName: "plus") }
                }
            }
            .sheet(item: $editing) { conn in
                EditConnectionView(conn: conn).environmentObject(store)
            }
            .overlay {
                if probing { ProgressView("测试中…").padding().background(.regularMaterial, in: Capsule()) }
            }
        }
    }

    private func importLink() {
        guard let u = URL(string: pasteText.trimmingCharacters(in: .whitespaces)) else { return }
        var comp = URLComponents(url: u, resolvingAgainstBaseURL: false)
        var token = ""
        if let items = comp?.queryItems {
            token = items.first(where: { $0.name == "token" })?.value ?? ""
            comp?.queryItems = items.filter { $0.name != "token" }
        }
        var conn = Connection(name: "导入的连接", url: comp?.url?.absoluteString ?? u.absoluteString)
        conn.token = token
        store.upsert(conn)
        pasteText = ""
    }

    private func runProbe() {
        probing = true
        Task {
            let r = await store.probe(store.active)
            probeResult = r
            probing = false
        }
    }
}

struct EditConnectionView: View {
    @EnvironmentObject private var store: ConnectionStore
    @State var conn: Connection
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField("名称", text: $conn.name)
                TextField("备注", text: $conn.note)
                TextField("地址", text: $conn.url)
                    .textInputAutocapitalization(.never).keyboardType(.URL)
                TextField("令牌（可留空）", text: $conn.token)
                    .textInputAutocapitalization(.never)
            }
            .navigationTitle("编辑连接")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { store.upsert(conn); dismiss() }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
}