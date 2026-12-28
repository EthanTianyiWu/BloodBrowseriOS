import Foundation
import SwiftUI
import UIKit

enum NavigationDockState {
    case expanded
    case bubble
    case hidden
}

@MainActor
final class IOSBrowserStore: ObservableObject {
    @Published var tabs: [IOSTab] = []
    @Published var selectedTabID: UUID? {
        didSet {
            if let id = selectedTabID {
                UserDefaults.standard.set(id.uuidString, forKey: "ios.session.activeTabID")
            }
        }
    }
    @Published var bookmarks: [BookmarkItem] = []
    @Published var history: [HistoryEntry] = []
    @Published var extensions: [LocalExtension] = []

    @Published var engineMode: EngineMode = .localWebKit
    @Published var remoteBloodEndpoint: String = "http://127.0.0.1:9222"
    @Published var adBlockEnabled: Bool = true
    @Published var searchPreset: SearchEnginePreset {
        didSet {
            UserDefaults.standard.set(searchPreset.rawValue, forKey: "ios.search.preset")
        }
    }
    @Published var customSearchTemplate: String {
        didSet {
            UserDefaults.standard.set(customSearchTemplate, forKey: "ios.search.custom")
        }
    }

    // UI States
    @Published var showAddressSheet = false
    @Published var showTabSwitcher = false
    @Published var showBookmarks = false
    @Published var showHistory = false
    @Published var showExtensions = false
    @Published var showPasswords = false
    @Published var showSettings = false
    @Published var showFindBar = false
    @Published var dockState: NavigationDockState = .expanded
    @Published var findText = ""
    @Published var addressInput = ""
    @Published var toastMessage: String?

    let monitor = UpstreamMonitorService()
    let vault = PasswordVaultService()
    private let storage = StorageService.shared
    private let haptic = UIImpactFeedbackGenerator(style: .light)

    init() {
        let savedSearch = UserDefaults.standard.string(forKey: "ios.search.preset") ?? SearchEnginePreset.google.rawValue
        searchPreset = SearchEnginePreset(rawValue: savedSearch) ?? .google
        customSearchTemplate = UserDefaults.standard.string(forKey: "ios.search.custom") ?? "https://www.google.com/search?q=%s"

        bookmarks = storage.loadBookmarks()
        history = storage.loadHistory()
        extensions = storage.loadExtensions()
        let savedTabs = storage.loadTabs()
        if savedTabs.isEmpty {
            let initial = IOSTab(urlString: "blood://start", title: "起始页")
            tabs = [initial]
            selectedTabID = initial.id
        } else {
            tabs = savedTabs
            if let rawID = UserDefaults.standard.string(forKey: "ios.session.activeTabID"),
               let uuid = UUID(uuidString: rawID),
               savedTabs.contains(where: { $0.id == uuid }) {
                selectedTabID = uuid
            } else {
                selectedTabID = savedTabs.first?.id
            }
        }
        monitor.checkIfDue()
    }

    var activeTab: IOSTab? {
        guard let id = selectedTabID else { return tabs.first }
        return tabs.first { $0.id == id } ?? tabs.first
    }

    var activeIndex: Int? {
        guard let id = activeTab?.id else { return nil }
        return tabs.firstIndex { $0.id == id }
    }

    var isCurrentBookmarked: Bool {
        guard let tab = activeTab, !tab.isStartPage else { return false }
        return bookmarks.contains { $0.url == tab.urlString }
    }

    func showToast(_ message: String) {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
            toastMessage = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            if self?.toastMessage == message {
                withAnimation(.easeOut(duration: 0.2)) {
                    self?.toastMessage = nil
                }
            }
        }
    }

    func selectTab(_ id: UUID) {
        selectedTabID = id
        showFindBar = false
        if let tab = tabs.first(where: { $0.id == id }) {
            setDockState(tab.isStartPage ? .expanded : .bubble)
        }
    }

    func stepTab(by delta: Int) {
        guard let idx = activeIndex, tabs.count > 1 else { return }
        haptic.impactOccurred()
        let next = (idx + delta + tabs.count) % tabs.count
        selectedTabID = tabs[next].id
        showFindBar = false
    }

    func newTab(url: String = "blood://start", isPrivate: Bool = false) {
        let title = (url == "blood://start") ? (isPrivate ? "无痕起始页" : "起始页") : "新标签页"
        let tab = IOSTab(urlString: url, title: title, isPrivate: isPrivate)
        tabs.append(tab)
        selectedTabID = tab.id
        showFindBar = false
        setDockState(url == "blood://start" ? .expanded : .bubble)
        storage.saveTabs(tabs)
    }

    func closeTab(_ id: UUID) {
        haptic.impactOccurred()
        guard tabs.count > 1 else {
            if let idx = tabs.firstIndex(where: { $0.id == id }) {
                tabs[idx].urlString = "blood://start"
                tabs[idx].title = "起始页"
                tabs[idx].reloadNonce += 1
            }
            storage.saveTabs(tabs)
            return
        }
        guard let idx = tabs.firstIndex(where: { $0.id == id }) else { return }
        tabs.remove(at: idx)
        if selectedTabID == id {
            selectedTabID = tabs[max(0, idx - 1)].id
        }
        storage.saveTabs(tabs)
    }


    func goHome() {
        guard let idx = activeIndex else { return }
        haptic.impactOccurred()
        tabs[idx].urlString = "blood://start"
        tabs[idx].title = tabs[idx].isPrivate ? "无痕起始页" : "起始页"
        tabs[idx].isReaderMode = false
        tabs[idx].isLoading = false
        tabs[idx].progress = 0
        tabs[idx].navigateAction = nil
        tabs[idx].reloadNonce += 1
        showFindBar = false
        withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
            dockState = .expanded
        }
        storage.saveTabs(tabs)
    }

    func setDockState(_ next: NavigationDockState, animated: Bool = true) {
        guard dockState != next else { return }
        if animated {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                dockState = next
            }
        } else {
            dockState = next
        }
    }

    func togglePin(_ id: UUID) {
        guard let idx = tabs.firstIndex(where: { $0.id == id }) else { return }
        tabs[idx].isPinned.toggle()
        tabs.sort { $0.isPinned && !$1.isPinned }
        storage.saveTabs(tabs)
    }

    func toggleReaderMode() {
        guard let idx = activeIndex else { return }
        haptic.impactOccurred()
        tabs[idx].isReaderMode.toggle()
        showToast(tabs[idx].isReaderMode ? "已开启阅读模式" : "已退出阅读模式")
    }

    func toggleDesktopMode() {
        guard let idx = activeIndex else { return }
        haptic.impactOccurred()
        tabs[idx].isDesktopMode.toggle()
        tabs[idx].navigateAction = "reload"
        tabs[idx].reloadNonce += 1
        showToast(tabs[idx].isDesktopMode ? "已切换为桌面版网页" : "已切换为移动版网页")
    }

    func navigateActive(rawInput: String) {
        let target = normalizeInput(rawInput)
        guard let idx = activeIndex else { return }
        tabs[idx].urlString = target
        tabs[idx].isReaderMode = false
        tabs[idx].navigateAction = nil
        tabs[idx].reloadNonce += 1
        showFindBar = false
        setDockState(target == "blood://start" ? .expanded : .bubble)
        storage.saveTabs(tabs)
    }

    func triggerAction(_ action: String) {
        guard let idx = activeIndex else { return }
        tabs[idx].navigateAction = action
        tabs[idx].reloadNonce += 1
    }

    func runFind(forward: Bool) {
        guard let idx = activeIndex else { return }
        tabs[idx].findQuery = findText
        tabs[idx].navigateAction = forward ? "find_next" : "find_prev"
        tabs[idx].reloadNonce += 1
    }

    func closeFindBar() {
        showFindBar = false
        findText = ""
        triggerAction("find_clear")
    }

    func copyCurrentURL() {
        guard let url = activeTab?.urlString, !url.hasPrefix("blood://") else { return }
        UIPasteboard.general.string = url
        haptic.impactOccurred()
        showToast("已复制链接")
    }

    func openInSafari() {
        guard let raw = activeTab?.urlString, let url = URL(string: raw), !raw.hasPrefix("blood://") else { return }
        UIApplication.shared.open(url)
    }

    func updateActiveMetadata(
        title: String?,
        url: String?,
        canBack: Bool,
        canForward: Bool,
        isLoading: Bool,
        progress: Double
    ) {
        guard let idx = activeIndex else { return }
        if tabs[idx].isStartPage { return }
        if let title, !title.isEmpty { tabs[idx].title = title }
        if let url, !url.isEmpty, url != "about:blank" { tabs[idx].urlString = url }
        tabs[idx].canGoBack = canBack
        tabs[idx].canGoForward = canForward
        tabs[idx].isLoading = isLoading
        tabs[idx].progress = progress

        if !isLoading, let finalURL = url, finalURL.hasPrefix("http"), !tabs[idx].isPrivate {
            let finalTitle = tabs[idx].title
            if history.first?.url != finalURL {
                history.insert(HistoryEntry(title: finalTitle, url: finalURL), at: 0)
                storage.saveHistory(history)
            }
            storage.saveTabs(tabs)
        }
    }

    func toggleBookmarkCurrent() {
        guard let tab = activeTab, !tab.isStartPage else { return }
        haptic.impactOccurred()
        if let existing = bookmarks.firstIndex(where: { $0.url == tab.urlString }) {
            bookmarks.remove(at: existing)
            showToast("已取消收藏")
        } else {
            bookmarks.insert(BookmarkItem(title: tab.title, url: tab.urlString, showOnStartPage: true), at: 0)
            showToast("已加入收藏")
        }
        storage.saveBookmarks(bookmarks)
    }

    func updateBookmark(_ item: BookmarkItem) {
        guard let idx = bookmarks.firstIndex(where: { $0.id == item.id }) else { return }
        bookmarks[idx] = item
        storage.saveBookmarks(bookmarks)
    }

    func removeBookmark(_ id: UUID) {
        bookmarks.removeAll { $0.id == id }
        storage.saveBookmarks(bookmarks)
    }

    func removeHistoryEntry(_ id: UUID) {
        history.removeAll { $0.id == id }
        storage.saveHistory(history)
    }

    func clearHistory() {
        history.removeAll()
        storage.saveHistory(history)
        showToast("已清空历史记录")
    }

    func toggleExtension(_ id: String) {
        guard let idx = extensions.firstIndex(where: { $0.id == id }) else { return }
        extensions[idx].isEnabled.toggle()
        storage.saveExtensions(extensions)
        triggerAction("reload")
    }

    func importExtensionFile(from url: URL) {
        do {
            let item = try storage.parseImportedExtension(from: url)
            extensions.insert(item, at: 0)
            storage.saveExtensions(extensions)
            triggerAction("reload")
            showToast("已安装插件：\(item.name)")
        } catch {
            showToast("导入失败：\(error.localizedDescription)")
        }
    }

    func addCustomExtension(name: String, css: String, js: String, matches: String) {
        let ext = LocalExtension(
            id: UUID().uuidString,
            name: name,
            version: "1.0.0",
            description: "自定义本地脚本 / 样式插件",
            isEnabled: true,
            matches: matches.isEmpty ? ["<all_urls>"] : [matches],
            cssCode: css,
            jsCode: js
        )
        extensions.insert(ext, at: 0)
        storage.saveExtensions(extensions)
        triggerAction("reload")
        showToast("已添加：\(ext.name)")
    }

    func removeExtension(_ id: String) {
        extensions.removeAll { $0.id == id }
        storage.saveExtensions(extensions)
        triggerAction("reload")
    }

    func injectionPayload(for url: String) -> (css: String, js: String) {
        var css = ""
        var js = ""
        for ext in extensions where ext.isEnabled {
            let matched = ext.matches.contains { p in
                if p == "<all_urls>" || p == "*" { return true }
                let clean = p.replacingOccurrences(of: "*://", with: "")
                    .replacingOccurrences(of: "/*", with: "")
                    .replacingOccurrences(of: "*", with: "")
                return !clean.isEmpty && url.localizedCaseInsensitiveContains(clean)
            }
            if matched {
                if !ext.cssCode.isEmpty { css += "\n" + ext.cssCode }
                if !ext.jsCode.isEmpty { js += "\n" + ext.jsCode }
            }
        }
        return (css, js)
    }

    private func normalizeInput(_ raw: String) -> String {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return "blood://start" }
        if s.hasPrefix("http://") || s.hasPrefix("https://") { return s }
        if !s.contains(" ") && s.contains(".") { return "https://\(s)" }
        let enc = s.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? s
        let tpl = searchPreset.template ?? {
            let trimmed = customSearchTemplate.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "https://www.google.com/search?q=%s" : trimmed
        }()
        return tpl.replacingOccurrences(of: "%s", with: enc)
    }
}
