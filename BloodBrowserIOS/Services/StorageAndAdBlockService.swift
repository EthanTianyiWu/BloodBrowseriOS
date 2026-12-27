import Foundation
import WebKit

final class StorageService {
    static let shared = StorageService()

    private let docsURL: URL
    private let bookmarksURL: URL
    private let historyURL: URL
    private let extensionsURL: URL
    private let tabsURL: URL

    private init() {
        docsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        bookmarksURL = docsURL.appendingPathComponent("bookmarks.json")
        historyURL = docsURL.appendingPathComponent("history.json")
        extensionsURL = docsURL.appendingPathComponent("extensions.json")
        tabsURL = docsURL.appendingPathComponent("tabs.json")
    }

    func loadBookmarks() -> [BookmarkItem] {
        load(bookmarksURL, defaultValue: [
            BookmarkItem(title: "GitHub", url: "https://github.com", showOnStartPage: true),
            BookmarkItem(title: "Apple", url: "https://www.apple.com", showOnStartPage: true),
            BookmarkItem(title: "DuckDuckGo", url: "https://duckduckgo.com", showOnStartPage: true),
            BookmarkItem(title: "Blood Browser", url: "https://github.com/context-dot-dev/blood-browser", showOnStartPage: true)
        ])
    }

    func saveBookmarks(_ items: [BookmarkItem]) { save(items, to: bookmarksURL) }

    func loadHistory() -> [HistoryEntry] {
        load(historyURL, defaultValue: [])
    }

    func saveHistory(_ items: [HistoryEntry]) {
        save(Array(items.prefix(400)), to: historyURL)
    }

    func loadTabs() -> [IOSTab] {
        let saved: [IOSTab] = load(tabsURL, defaultValue: [])
        return saved.filter { !$0.isPrivate }
    }

    func saveTabs(_ tabs: [IOSTab]) {
        save(tabs.filter { !$0.isPrivate }, to: tabsURL)
    }

    func loadExtensions() -> [LocalExtension] {
        load(extensionsURL, defaultValue: [
            LocalExtension(
                id: "clean-cookie-banners",
                name: "自动隐藏 Cookie 弹窗",
                version: "1.0.0",
                description: "轻量 CSS 规则，减少常见同意横幅遮挡。",
                isEnabled: true,
                matches: ["<all_urls>"],
                cssCode: "[class*='cookie-banner'], [id*='cookie-banner'], [class*='consent-overlay'], [id*='consent-banner'] { display: none !important; }",
                jsCode: ""
            ),
            LocalExtension(
                id: "simple-dark-reader",
                name: "护眼暗色样式",
                version: "1.0.0",
                description: "全局低饱和暗色阅读主题（默认关闭，可按需开启）。",
                isEnabled: false,
                matches: ["<all_urls>"],
                cssCode: "html, body { background-color: #16181c !important; color: #e5e7eb !important; } a { color: #7cb7ff !important; }",
                jsCode: ""
            ),
            LocalExtension(
                id: "remove-sticky-ads",
                name: "清爽排版去浮层",
                version: "1.0.0",
                description: "隐藏常见的底部/顶部推广浮层条。",
                isEnabled: false,
                matches: ["<all_urls>"],
                cssCode: "[class*='app-banner'], [class*='promo-bar'], [id*='smartbanner'] { display: none !important; }",
                jsCode: ""
            )
        ])
    }

    func saveExtensions(_ items: [LocalExtension]) { save(items, to: extensionsURL) }

    /// 解析从 iPhone「文件」导入的 .json / .js / .css 插件文件
    func parseImportedExtension(from fileURL: URL) throws -> LocalExtension {
        let accessed = fileURL.startAccessingSecurityScopedResource()
        defer { if accessed { fileURL.stopAccessingSecurityScopedResource() } }

        let ext = fileURL.pathExtension.lowercased()
        let baseName = fileURL.deletingPathExtension().lastPathComponent
        let content = try String(contentsOf: fileURL, encoding: .utf8)

        if ext == "json" {
            guard let data = content.data(using: .utf8),
                  let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw NSError(domain: "ExtensionImport", code: 1, userInfo: [NSLocalizedDescriptionKey: "JSON 格式无效"])
            }
            let name = (obj["name"] as? String) ?? baseName
            let version = (obj["version"] as? String) ?? "1.0.0"
            let desc = (obj["description"] as? String) ?? "从文件导入的插件配置"
            var matches: [String] = ["<all_urls>"]
            if let m = obj["matches"] as? [String], !m.isEmpty { matches = m }
            let css = (obj["css"] as? String) ?? (obj["cssCode"] as? String) ?? ""
            let js = (obj["js"] as? String) ?? (obj["jsCode"] as? String) ?? ""
            return LocalExtension(
                id: UUID().uuidString,
                name: name,
                version: version,
                description: desc,
                isEnabled: true,
                matches: matches,
                cssCode: css,
                jsCode: js
            )
        } else if ext == "css" {
            return LocalExtension(
                id: UUID().uuidString,
                name: baseName,
                version: "1.0.0",
                description: "导入的 CSS 样式插件",
                isEnabled: true,
                matches: ["<all_urls>"],
                cssCode: content,
                jsCode: ""
            )
        } else {
            // .js / .user.js：自动解析 @name / @match 元数据（如有）
            var name = baseName.replacingOccurrences(of: ".user", with: "")
            var matches: [String] = []
            for line in content.components(separatedBy: .newlines).prefix(40) {
                let t = line.trimmingCharacters(in: .whitespaces)
                if t.contains("@name ") {
                    if let r = t.range(of: "@name ") {
                        let parsed = String(t[r.upperBound...]).trimmingCharacters(in: .whitespaces)
                        if !parsed.isEmpty { name = parsed }
                    }
                } else if t.contains("@match ") {
                    if let r = t.range(of: "@match ") {
                        let parsed = String(t[r.upperBound...]).trimmingCharacters(in: .whitespaces)
                        if !parsed.isEmpty { matches.append(parsed) }
                    }
                }
            }
            return LocalExtension(
                id: UUID().uuidString,
                name: name,
                version: "1.0.0",
                description: "导入的用户脚本（.js / .user.js）",
                isEnabled: true,
                matches: matches.isEmpty ? ["<all_urls>"] : matches,
                cssCode: "",
                jsCode: content
            )
        }
    }

    private func load<T: Decodable>(_ url: URL, defaultValue: T) -> T {
        guard let data = try? Data(contentsOf: url),
              let val = try? JSONDecoder().decode(T.self, from: data) else {
            return defaultValue
        }
        return val
    }

    private func save<T: Encodable>(_ value: T, to url: URL) {
        if let data = try? JSONEncoder().encode(value) {
            try? data.write(to: url, options: .atomic)
        }
    }
}

/// 利用系统原生 WKContentRuleListStore 在网络层拦截常见广告与追踪器（零额外内存负担）
final class ContentBlockerService {
    static let shared = ContentBlockerService()
    private var cachedRuleList: WKContentRuleList?

    private let blockRulesJSON = """
    [
      {"trigger":{"url-filter":".*doubleclick\\\\.net.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*googlesyndication\\\\.com.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*google-analytics\\\\.com.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*googletagmanager\\\\.com.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*taboola\\\\.com.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*outbrain\\\\.com.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*adnxs\\\\.com.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*scorecardresearch\\\\.com.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*hotjar\\\\.com.*"},"action":{"type":"block"}}
    ]
    """

    func loadRuleList(completion: @escaping (WKContentRuleList?) -> Void) {
        if let cached = cachedRuleList {
            completion(cached)
            return
        }
        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "BloodBrowserDefaultAdBlockV2",
            encodedContentRuleList: blockRulesJSON
        ) { [weak self] ruleList, _ in
            self?.cachedRuleList = ruleList
            completion(ruleList)
        }
    }

    func clearWebsiteData(completion: @escaping () -> Void) {
        let store = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        store.fetchDataRecords(ofTypes: types) { records in
            store.removeData(ofTypes: types, for: records) {
                DispatchQueue.main.async { completion() }
            }
        }
    }
}
