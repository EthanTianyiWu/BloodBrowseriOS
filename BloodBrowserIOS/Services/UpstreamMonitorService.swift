import Foundation

@MainActor
final class UpstreamMonitorService: ObservableObject {
    @Published var frequency: UpdateFrequency {
        didSet { UserDefaults.standard.set(frequency.rawValue, forKey: "ios.update.freq") }
    }
    @Published var latestTag: String = "未检查"
    @Published var statusText: String = "尚未检查 GitHub 更新"
    @Published var lastCheck: Date?
    @Published var releaseURL: URL?
    @Published var isChecking = false

    private let apiURL = URL(string: "https://api.github.com/repos/context-dot-dev/blood-browser/releases/latest")!

    init() {
        let saved = UserDefaults.standard.string(forKey: "ios.update.freq") ?? UpdateFrequency.daily.rawValue
        self.frequency = UpdateFrequency(rawValue: saved) ?? .daily
        let ts = UserDefaults.standard.double(forKey: "ios.update.lastCheck")
        self.lastCheck = ts > 0 ? Date(timeIntervalSince1970: ts) : nil
    }

    func checkIfDue() {
        let interval: TimeInterval? = {
            switch frequency {
            case .daily: return 24 * 60 * 60
            case .weekly: return 7 * 24 * 60 * 60
            case .manual: return nil
            }
        }()
        guard let interval else { return }
        if let last = lastCheck, Date().timeIntervalSince(last) < interval { return }
        Task { await checkNow() }
    }

    func checkNow() async {
        guard !isChecking else { return }
        isChecking = true
        defer { isChecking = false }

        var req = URLRequest(url: apiURL)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.timeoutInterval = 12

        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
                statusText = "GitHub 返回异常状态"
                return
            }
            let info = try JSONDecoder().decode(GitHubReleaseInfo.self, from: data)
            if let candidate = URL(string: info.htmlURL),
               candidate.scheme?.lowercased() == "https",
               let host = candidate.host?.lowercased(),
               host == "github.com" || host == "api.github.com" {
                releaseURL = candidate
            }
            latestTag = info.tagName
            lastCheck = Date()
            UserDefaults.standard.set(lastCheck!.timeIntervalSince1970, forKey: "ios.update.lastCheck")
            statusText = "上游最新 Release：\(info.tagName)"
        } catch {
            statusText = "检查失败：\(error.localizedDescription)"
        }
    }
}
