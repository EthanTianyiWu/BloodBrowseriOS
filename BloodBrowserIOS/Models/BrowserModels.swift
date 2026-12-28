import Foundation

enum EngineMode: String, Codable, CaseIterable, Identifiable {
    case localWebKit = "local_webkit"
    case remoteBlood = "remote_blood"

    var id: String { rawValue }
    var label: String {
        switch self {
        case .localWebKit: return "本机内置引擎 (WebKit)"
        case .remoteBlood: return "远程 Blood 节点"
        }
    }
}

enum SearchEnginePreset: String, Codable, CaseIterable, Identifiable {
    case google = "google"
    case duckduckgo = "duckduckgo"
    case bing = "bing"
    case baidu = "baidu"
    case custom = "custom"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .google: return "Google"
        case .duckduckgo: return "DuckDuckGo"
        case .bing: return "Bing"
        case .baidu: return "百度"
        case .custom: return "自定义"
        }
    }

    var template: String? {
        switch self {
        case .google: return "https://www.google.com/search?q=%s"
        case .duckduckgo: return "https://duckduckgo.com/?q=%s"
        case .bing: return "https://www.bing.com/search?q=%s"
        case .baidu: return "https://www.baidu.com/s?wd=%s"
        case .custom: return nil
        }
    }
}

enum UpdateFrequency: String, Codable, CaseIterable, Identifiable {
    case daily = "daily"
    case weekly = "weekly"
    case manual = "manual"

    var id: String { rawValue }
    var label: String {
        switch self {
        case .daily: return "每天检查一次"
        case .weekly: return "每周检查一次"
        case .manual: return "仅手动检查"
        }
    }
}

struct IOSTab: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var urlString: String
    var title: String
    var isPinned: Bool = false
    var isPrivate: Bool = false
    var isReaderMode: Bool = false
    var isDesktopMode: Bool = false
    var reloadNonce: Int = 0
    var navigateAction: String? = nil // "back", "forward", "reload", "find_next", "find_prev", "find_clear"
    var findQuery: String = ""
    var canGoBack: Bool = false
    var canGoForward: Bool = false
    var isLoading: Bool = false
    var progress: Double = 0.0

    var isStartPage: Bool {
        urlString.isEmpty || urlString == "about:blank" || urlString == "blood://start"
    }

    var isSecure: Bool {
        urlString.lowercased().hasPrefix("https://")
    }

    var displayHost: String {
        if isStartPage { return "搜索或输入网址" }
        guard let url = URL(string: urlString), let host = url.host else {
            return urlString
        }
        return host.replacingOccurrences(of: "www.", with: "")
    }
}

struct BookmarkItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var url: String
    var showOnStartPage: Bool = true
    var createdAt: Date = Date()

    var initial: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if let first = trimmed.first { return String(first).uppercased() }
        if let host = URL(string: url)?.host?.replacingOccurrences(of: "www.", with: ""),
           let f = host.first { return String(f).uppercased() }
        return "•"
    }

    var displayHost: String {
        URL(string: url)?.host?.replacingOccurrences(of: "www.", with: "") ?? url
    }
}

struct HistoryEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var url: String
    var visitedAt: Date = Date()

    var displayHost: String {
        URL(string: url)?.host?.replacingOccurrences(of: "www.", with: "") ?? url
    }
}

struct LocalExtension: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var version: String
    var description: String
    var isEnabled: Bool
    var matches: [String]
    var cssCode: String
    var jsCode: String
}

struct GitHubReleaseInfo: Codable {
    let tagName: String
    let htmlURL: String
    let publishedAt: String?

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case htmlURL = "html_url"
        case publishedAt = "published_at"
    }
}
