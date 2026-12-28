import SwiftUI
import UniformTypeIdentifiers

// MARK: - 地址 / 搜索输入面板
struct AddressInputSheet: View {
    @EnvironmentObject var store: IOSBrowserStore
    @Environment(\.dismiss) var dismiss
    @FocusState private var focused: Bool

    var matchingBookmarks: [BookmarkItem] {
        let q = store.addressInput.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return Array(store.bookmarks.prefix(4)) }
        return Array(store.bookmarks.filter {
            $0.title.localizedCaseInsensitiveContains(q) || $0.url.localizedCaseInsensitiveContains(q)
        }.prefix(4))
    }

    var matchingHistory: [HistoryEntry] {
        let q = store.addressInput.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return Array(store.history.prefix(6)) }
        return Array(store.history.filter {
            $0.title.localizedCaseInsensitiveContains(q) || $0.url.localizedCaseInsensitiveContains(q)
        }.prefix(6))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                    TextField("输入网址或使用 \(store.searchPreset.name) 搜索…", text: $store.addressInput)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .focused($focused)
                        .onSubmit {
                            store.navigateActive(rawInput: store.addressInput)
                            dismiss()
                        }
                    if !store.addressInput.isEmpty {
                        Button { store.addressInput = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                        }
                    }
                }
                .padding(12)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal)

                List {
                    if let tab = store.activeTab, !tab.isStartPage, let url = URL(string: tab.urlString) {
                        Section {
                            HStack(spacing: 18) {
                                Button {
                                    store.toggleBookmarkCurrent()
                                } label: {
                                    Label(store.isCurrentBookmarked ? "已收藏" : "收藏", systemImage: store.isCurrentBookmarked ? "star.fill" : "star")
                                }
                                .buttonStyle(.borderless)

                                Button {
                                    store.copyCurrentURL()
                                } label: {
                                    Label("复制", systemImage: "doc.on.doc")
                                }
                                .buttonStyle(.borderless)

                                ShareLink(item: url) {
                                    Label("分享", systemImage: "square.and.arrow.up")
                                }

                                Button {
                                    store.showFindBar = true
                                    dismiss()
                                } label: {
                                    Label("查找", systemImage: "text.magnifyingglass")
                                }
                                .buttonStyle(.borderless)
                            }
                            .font(.system(size: 13))
                        }
                    }

                    if !matchingBookmarks.isEmpty {
                        Section("收藏") {
                            ForEach(matchingBookmarks) { item in
                                Button {
                                    store.navigateActive(rawInput: item.url)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: "star.fill").font(.caption).foregroundColor(.orange)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.title).foregroundColor(.primary).lineLimit(1)
                                            Text(item.displayHost).font(.caption).foregroundColor(.secondary).lineLimit(1)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    if !matchingHistory.isEmpty {
                        Section("历史") {
                            ForEach(matchingHistory) { item in
                                Button {
                                    store.navigateActive(rawInput: item.url)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: "clock").font(.caption).foregroundColor(.secondary)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.title).foregroundColor(.primary).lineLimit(1)
                                            Text(item.displayHost).font(.caption).foregroundColor(.secondary).lineLimit(1)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
            .navigationTitle("前往")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
            }
            .onAppear { focused = true }
        }
    }
}

// MARK: - 标签页总览
struct TabSwitcherSheet: View {
    @EnvironmentObject var store: IOSBrowserStore
    @Environment(\.dismiss) var dismiss

    var pinned: [IOSTab] { store.tabs.filter(\.isPinned) }
    var regular: [IOSTab] { store.tabs.filter { !$0.isPinned } }

    var body: some View {
        NavigationStack {
            List {
                if !pinned.isEmpty {
                    Section("固定") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(pinned) { tab in
                                    Button {
                                        store.selectTab(tab.id)
                                        dismiss()
                                    } label: {
                                        VStack(spacing: 4) {
                                            Text(String(tab.title.prefix(1)).uppercased())
                                                .font(.headline)
                                                .frame(width: 50, height: 50)
                                                .background(
                                                    store.selectedTabID == tab.id ? Color.accentColor.opacity(0.22) : Color(.secondarySystemGroupedBackground),
                                                    in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                                                )
                                            Text(tab.title).font(.caption2).lineLimit(1).frame(width: 52)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                Section("标签页 (\(regular.count))") {
                    ForEach(regular) { tab in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 5) {
                                    if tab.isPrivate {
                                        Image(systemName: "eye.slash.fill").font(.caption2).foregroundColor(.purple)
                                    }
                                    Text(tab.title)
                                        .fontWeight(store.selectedTabID == tab.id ? .semibold : .regular)
                                        .lineLimit(1)
                                }
                                Text(tab.displayHost).font(.caption).foregroundColor(.secondary)
                            }
                            Spacer()
                            Button { store.togglePin(tab.id) } label: {
                                Image(systemName: "pin").foregroundColor(.secondary)
                            }
                            .buttonStyle(.borderless)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            store.selectTab(tab.id)
                            dismiss()
                        }
                        .swipeActions {
                            Button(role: .destructive) { store.closeTab(tab.id) } label: {
                                Label("关闭", systemImage: "xmark")
                            }
                        }
                    }
                }

                // 快捷入口行（无需记住长按菜单）
                Section {
                    HStack(spacing: 18) {
                        Button {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { store.showBookmarks = true }
                        } label: {
                            Label("收藏", systemImage: "book")
                        }
                        Button {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { store.showHistory = true }
                        } label: {
                            Label("历史", systemImage: "clock")
                        }
                        Button {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { store.showExtensions = true }
                        } label: {
                            Label("插件", systemImage: "puzzlepiece.extension")
                        }
                        Button {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { store.showSettings = true }
                        } label: {
                            Label("设置", systemImage: "gearshape")
                        }
                    }
                    .font(.system(size: 13, weight: .medium))
                    .buttonStyle(.borderless)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("标签页")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("完成") { dismiss() } }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button {
                        store.newTab(isPrivate: true)
                        dismiss()
                    } label: { Image(systemName: "eye.slash") }
                    Button {
                        store.newTab()
                        dismiss()
                    } label: { Image(systemName: "plus") }
                }
            }
        }
    }
}

// MARK: - 收藏夹（支持搜索、编辑、起始页开关）
struct BookmarksSheet: View {
    @EnvironmentObject var store: IOSBrowserStore
    @Environment(\.dismiss) var dismiss
    @State private var searchText = ""
    @State private var editingItem: BookmarkItem?

    var filtered: [BookmarkItem] {
        guard !searchText.isEmpty else { return store.bookmarks }
        return store.bookmarks.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.url.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if filtered.isEmpty {
                    ContentUnavailableView("暂无收藏", systemImage: "star", description: Text("打开网页后轻点地址栏或菜单即可收藏。"))
                } else {
                    ForEach(filtered) { item in
                        Button {
                            store.navigateActive(rawInput: item.url)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                Text(item.initial)
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .frame(width: 34, height: 34)
                                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).foregroundColor(.primary).lineLimit(1)
                                    Text(item.displayHost).font(.caption).foregroundColor(.secondary).lineLimit(1)
                                }
                                Spacer()
                                if item.showOnStartPage {
                                    Image(systemName: "house").font(.caption2).foregroundColor(.secondary)
                                }
                            }
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { store.removeBookmark(item.id) } label: {
                                Label("删除", systemImage: "trash")
                            }
                            Button { editingItem = item } label: {
                                Label("编辑", systemImage: "pencil")
                            }
                            .tint(.orange)
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "搜索收藏")
            .navigationTitle("收藏夹")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("关闭") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    if let tab = store.activeTab, !tab.isStartPage {
                        Button(store.isCurrentBookmarked ? "已收藏" : "收藏当前") {
                            store.toggleBookmarkCurrent()
                        }
                    }
                }
            }
            .sheet(item: $editingItem) { item in
                BookmarkEditSheet(item: item) { updated in
                    store.updateBookmark(updated)
                }
            }
        }
    }
}

struct BookmarkEditSheet: View {
    @State var item: BookmarkItem
    var onSave: (BookmarkItem) -> Void
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField("标题", text: $item.title)
                TextField("网址", text: $item.url)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                Toggle("显示在起始页", isOn: $item.showOnStartPage)
            }
            .navigationTitle("编辑收藏")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        onSave(item)
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - 历史记录（按 今天 / 昨天 / 更早 分组 + 搜索 + 单条删除）
struct HistorySheet: View {
    @EnvironmentObject var store: IOSBrowserStore
    @Environment(\.dismiss) var dismiss
    @State private var searchText = ""

    private var filtered: [HistoryEntry] {
        guard !searchText.isEmpty else { return store.history }
        return store.history.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.url.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var grouped: [(String, [HistoryEntry])] {
        let cal = Calendar.current
        var today: [HistoryEntry] = []
        var yesterday: [HistoryEntry] = []
        var earlier: [HistoryEntry] = []
        for entry in filtered {
            if cal.isDateInToday(entry.visitedAt) {
                today.append(entry)
            } else if cal.isDateInYesterday(entry.visitedAt) {
                yesterday.append(entry)
            } else {
                earlier.append(entry)
            }
        }
        var result: [(String, [HistoryEntry])] = []
        if !today.isEmpty { result.append(("今天", today)) }
        if !yesterday.isEmpty { result.append(("昨天", yesterday)) }
        if !earlier.isEmpty { result.append(("更早", earlier)) }
        return result
    }

    var body: some View {
        NavigationStack {
            List {
                if grouped.isEmpty {
                    ContentUnavailableView("暂无历史记录", systemImage: "clock", description: Text("无痕标签页不会被记录。"))
                } else {
                    ForEach(grouped, id: \.0) { sectionTitle, items in
                        Section(sectionTitle) {
                            ForEach(items) { item in
                                Button {
                                    store.navigateActive(rawInput: item.url)
                                    dismiss()
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.title).foregroundColor(.primary).lineLimit(1)
                                            Text(item.displayHost).font(.caption).foregroundColor(.secondary).lineLimit(1)
                                        }
                                        Spacer()
                                        Text(item.visitedAt.formatted(date: .omitted, time: .shortened))
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .swipeActions {
                                    Button(role: .destructive) { store.removeHistoryEntry(item.id) } label: {
                                        Label("删除", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "搜索历史")
            .navigationTitle("历史记录")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("关闭") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button("清空") { store.clearHistory() }
                        .disabled(store.history.isEmpty)
                }
            }
        }
    }
}

// MARK: - 插件管理（支持从 iPhone「文件」导入 .json / .js / .user.js / .css）
struct ExtensionsSheet: View {
    @EnvironmentObject var store: IOSBrowserStore
    @Environment(\.dismiss) var dismiss
    @State private var showFileImporter = false
    @State private var showAdd = false
    @State private var newName = ""
    @State private var newMatches = "<all_urls>"
    @State private var newCSS = ""
    @State private var newJS = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        showFileImporter = true
                    } label: {
                        Label("从「文件」导入插件 (.js / .css / .json)", systemImage: "folder.badge.plus")
                    }
                    Button {
                        showAdd = true
                    } label: {
                        Label("手动编写脚本或样式", systemImage: "plus.square")
                    }
                }

                Section("已安装插件 (\(store.extensions.count))") {
                    ForEach(store.extensions) { ext in
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(ext.name).font(.system(size: 15, weight: .medium))
                                Text(ext.description).font(.caption).foregroundColor(.secondary).lineLimit(2)
                                Text("匹配：\(ext.matches.joined(separator: ", "))")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { ext.isEnabled },
                                set: { _ in store.toggleExtension(ext.id) }
                            ))
                            .labelsHidden()
                        }
                        .swipeActions {
                            Button(role: .destructive) { store.removeExtension(ext.id) } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .navigationTitle("插件与脚本")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("关闭") { dismiss() } }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.json, .javaScript, .plainText, UTType(filenameExtension: "css") ?? .plainText],
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result, let url = urls.first {
                    store.importExtensionFile(from: url)
                }
            }
            .sheet(isPresented: $showAdd) {
                NavigationStack {
                    Form {
                        TextField("插件名称", text: $newName)
                        TextField("匹配规则（如 <all_urls> 或 *github.com*）", text: $newMatches)
                            .textInputAutocapitalization(.never)
                        Section("注入 CSS") {
                            TextEditor(text: $newCSS).frame(height: 90).font(.system(.caption, design: .monospaced))
                        }
                        Section("注入 JavaScript") {
                            TextEditor(text: $newJS).frame(height: 90).font(.system(.caption, design: .monospaced))
                        }
                    }
                    .navigationTitle("新建插件")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("取消") { showAdd = false } }
                        ToolbarItem(placement: .primaryAction) {
                            Button("保存") {
                                store.addCustomExtension(
                                    name: newName.isEmpty ? "自定义插件" : newName,
                                    css: newCSS,
                                    js: newJS,
                                    matches: newMatches
                                )
                                newName = ""; newCSS = ""; newJS = ""
                                showAdd = false
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 设置（搜索引擎、广告拦截、清理缓存、远程 Blood 节点与版本监控）
struct SettingsSheet: View {
    @EnvironmentObject var store: IOSBrowserStore
    @Environment(\.dismiss) var dismiss
    @State private var clearedCache = false

    var body: some View {
        NavigationStack {
            Form {
                Section("浏览与隐私") {
                    Picker("默认搜索引擎", selection: $store.searchPreset) {
                        ForEach(SearchEnginePreset.allCases) { p in
                            Text(p.name).tag(p)
                        }
                    }
                    if store.searchPreset == .custom {
                        TextField("自定义搜索模板（%s 代替关键词）", text: $store.customSearchTemplate)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    Button {
                        store.showSettings = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            store.showPasswords = true
                        }
                    } label: {
                        LabeledContent("加密密码本（钥匙串）", value: "\(store.vault.credentials.count) 条")
                    }
                    Toggle("网络层广告与追踪拦截", isOn: $store.adBlockEnabled)
                    Button(role: .destructive) {
                        ContentBlockerService.shared.clearWebsiteData {
                            clearedCache = true
                            store.showToast("已清理缓存与站点数据")
                        }
                    } label: {
                        Text(clearedCache ? "已清理缓存与站点数据" : "清理缓存与 Cookie")
                    }
                }

                Section {
                    Picker("浏览引擎", selection: $store.engineMode) {
                        ForEach(EngineMode.allCases) { m in
                            Text(m.label).tag(m)
                        }
                    }
                    if store.engineMode == .remoteBlood {
                        TextField("远程 Blood 服务地址", text: $store.remoteBloodEndpoint)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                    }
                } header: {
                    Text("引擎模式")
                } footer: {
                    Text("默认使用 iOS 系统内置 WebKit 内核（零后台进程、最低内存占用）；如 Mac 上运行了 Hydrogen，可切换为远程节点进行联动。")
                }

                Section("Blood Browser 上游版本监控") {
                    Picker("检查频率", selection: Binding(
                        get: { store.monitor.frequency },
                        set: { store.monitor.frequency = $0 }
                    )) {
                        ForEach(UpdateFrequency.allCases) { f in
                            Text(f.label).tag(f)
                        }
                    }
                    LabeledContent("最新 Release", value: store.monitor.latestTag)
                    Text(store.monitor.statusText).font(.caption).foregroundColor(.secondary)
                    HStack {
                        Button(store.monitor.isChecking ? "正在检查…" : "立即检查") {
                            Task { await store.monitor.checkNow() }
                        }
                        .disabled(store.monitor.isChecking)
                        if let url = store.monitor.releaseURL {
                            Spacer()
                            Link("打开 Release", destination: url)
                        }
                    }
                }

                Section("关于") {
                    LabeledContent("版本", value: "2.5.0")
                    LabeledContent("设计语言", value: "Liquid Glass / Search-iOS 极简")
                }
            }
            .navigationTitle("设置")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } }
            }
        }
    }
}


// MARK: - 加密密码本（iOS Keychain）
struct PasswordsSheet: View {
    @EnvironmentObject var store: IOSBrowserStore
    @Environment(\.dismiss) var dismiss
    @State private var domain = ""
    @State private var username = ""
    @State private var password = ""
    @State private var revealedID: UUID?
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("添加账号密码") {
                    TextField("网站域名（如 github.com）", text: $domain)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("用户名 / 邮箱", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("密码", text: $password)
                    Button("硬件级加密保存") {
                        do {
                            try store.vault.saveCredential(domain: domain, username: username, password: password)
                            domain = ""; username = ""; password = ""; errorText = nil
                            store.showToast("已加密保存到系统钥匙串")
                        } catch {
                            errorText = error.localizedDescription
                        }
                    }
                    if let err = errorText {
                        Text(err).font(.caption).foregroundColor(.red)
                    }
                }

                Section("已保存 (\(store.vault.credentials.count))") {
                    if store.vault.credentials.isEmpty {
                        Text("尚未保存账号密码，所有密码仅经由 iOS 钥匙串加密存储。")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(store.vault.credentials) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.domain).font(.system(size: 15, weight: .semibold))
                                        Text(item.username).font(.caption).foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Button(revealedID == item.id ? "隐藏" : "显示") {
                                        revealedID = (revealedID == item.id) ? nil : item.id
                                    }
                                    .buttonStyle(.borderless)
                                    Button("复制") {
                                        if let pwd = store.vault.readPassword(for: item) {
                                            UIPasteboard.general.string = pwd
                                            store.showToast("已复制密码")
                                        }
                                    }
                                    .buttonStyle(.borderless)
                                }
                                if revealedID == item.id, let pwd = store.vault.readPassword(for: item) {
                                    Text(pwd)
                                        .font(.system(size: 13, design: .monospaced))
                                        .textSelection(.enabled)
                                }
                            }
                            .swipeActions {
                                Button(role: .destructive) { store.vault.deleteCredential(item) } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("加密密码本")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } }
            }
        }
    }
}
