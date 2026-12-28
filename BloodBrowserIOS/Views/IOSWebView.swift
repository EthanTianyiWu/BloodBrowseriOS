import SwiftUI
import WebKit
import UIKit

enum ScrollDirection {
    case down
    case up
}

struct IOSWebView: UIViewRepresentable {
    let tab: IOSTab
    let adBlockEnabled: Bool
    let engineMode: EngineMode
    let remoteEndpoint: String
    let injection: (css: String, js: String)
    var onUpdate: (String?, String?, Bool, Bool, Bool, Double) -> Void
    var onScrollDirection: (ScrollDirection) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = tab.isPrivate ? .nonPersistent() : .default()
        config.allowsInlineMediaPlayback = true
        // 安全加固：禁止脚本无手势自动弹窗、禁止跨文件访问
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.preferences.setValue(false, forKey: "allowFileAccessFromFileURLs")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.scrollView.delegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic
        webView.scrollView.alwaysBounceVertical = true

        // 原生下拉刷新
        let refresh = UIRefreshControl()
        refresh.addTarget(context.coordinator, action: #selector(Coordinator.handleRefresh(_:)), for: .valueChanged)
        webView.scrollView.refreshControl = refresh

        context.coordinator.observeProgress(on: webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.parent = self

        webView.customUserAgent = tab.isDesktopMode
            ? "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
            : nil

        let controller = webView.configuration.userContentController
        controller.removeAllUserScripts()
        controller.removeAllContentRuleLists()

        if adBlockEnabled {
            ContentBlockerService.shared.loadRuleList { list in
                if let list { controller.add(list) }
            }
        }

        if !injection.css.isEmpty {
            let escaped = injection.css
                .replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "`", with: "\\`")
            let script = "var s=document.createElement('style');s.innerHTML=`\(escaped)`;(document.head||document.documentElement).appendChild(s);"
            controller.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
        if !injection.js.isEmpty {
            controller.addUserScript(WKUserScript(source: injection.js, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }

        if tab.isReaderMode {
            let readerCSS = "body{max-width:680px!important;margin:28px auto 110px!important;padding:0 20px!important;font-family:-apple-system,Georgia,serif!important;font-size:18px!important;line-height:1.7!important;}header,footer,nav,aside,.sidebar,.ad,[class*='banner']{display:none!important;}"
            let script = "var r=document.createElement('style');r.innerHTML=`\(readerCSS)`;(document.head||document.documentElement).appendChild(r);"
            controller.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }

        if context.coordinator.lastNonce != tab.reloadNonce {
            context.coordinator.lastNonce = tab.reloadNonce
            if let action = tab.navigateAction {
                switch action {
                case "back":
                    if webView.canGoBack { webView.goBack() }
                    return
                case "forward":
                    if webView.canGoForward { webView.goForward() }
                    return
                case "reload":
                    webView.reload()
                    return
                case "find_next":
                    performFind(in: webView, query: tab.findQuery, backwards: false)
                    return
                case "find_prev":
                    performFind(in: webView, query: tab.findQuery, backwards: true)
                    return
                case "find_clear":
                    webView.evaluateJavaScript("window.getSelection().removeAllRanges();", completionHandler: nil)
                    return
                default:
                    break
                }
            }
            loadTarget(webView, coordinator: context.coordinator)
            return
        }

        if context.coordinator.lastLoadedURL != tab.urlString {
            loadTarget(webView, coordinator: context.coordinator)
        }
    }

    private func performFind(in webView: WKWebView, query: String, backwards: Bool) {
        guard !query.isEmpty else { return }
        let config = WKFindConfiguration()
        config.backwards = backwards
        config.caseSensitive = false
        config.wraps = true
        webView.find(query, configuration: config) { _ in }
    }

    private func loadTarget(_ webView: WKWebView, coordinator: Coordinator) {
        coordinator.lastLoadedURL = tab.urlString
        guard let targetURL = URL(string: tab.urlString), targetURL.scheme?.hasPrefix("http") == true else { return }

        if engineMode == .remoteBlood, let api = URL(string: "\(remoteEndpoint)/v1/html") {
            var req = URLRequest(url: api)
            req.httpMethod = "POST"
            req.timeoutInterval = 15
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try? JSONSerialization.data(withJSONObject: ["url": tab.urlString])

            URLSession.shared.dataTask(with: req) { data, resp, _ in
                if let data,
                   let http = resp as? HTTPURLResponse,
                   (200...299).contains(http.statusCode),
                   let html = String(data: data, encoding: .utf8),
                   !html.isEmpty {
                    DispatchQueue.main.async {
                        webView.loadHTMLString(html, baseURL: targetURL)
                    }
                } else {
                    DispatchQueue.main.async {
                        webView.load(URLRequest(url: targetURL))
                    }
                }
            }.resume()
        } else {
            webView.load(URLRequest(url: targetURL))
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate, UIScrollViewDelegate {
        var parent: IOSWebView
        var lastLoadedURL = ""
        var lastNonce = -1
        private var progressObservation: NSKeyValueObservation?
        private var lastOffsetY: CGFloat = 0

        init(_ parent: IOSWebView) {
            self.parent = parent
        }

        func observeProgress(on webView: WKWebView) {
            progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] wv, _ in
                guard let self else { return }
                DispatchQueue.main.async {
                    self.parent.onUpdate(
                        wv.title,
                        wv.url?.absoluteString,
                        wv.canGoBack,
                        wv.canGoForward,
                        wv.isLoading,
                        wv.estimatedProgress
                    )
                }
            }
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            let y = scrollView.contentOffset.y
            let delta = y - lastOffsetY
            if abs(delta) < 16 { return }
            // 忽略顶部弹性回弹
            if y < 10 {
                lastOffsetY = y
                return
            }
            if delta > 0 {
                parent.onScrollDirection(.down)
            } else {
                parent.onScrollDirection(.up)
            }
            lastOffsetY = y
        }

        @objc func handleRefresh(_ control: UIRefreshControl) {
            if let webView = control.superview?.superview as? WKWebView {
                webView.reload()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                control.endRefreshing()
            }
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            parent.onUpdate(nil, webView.url?.absoluteString, webView.canGoBack, webView.canGoForward, true, webView.estimatedProgress)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            webView.scrollView.refreshControl?.endRefreshing()
            parent.onUpdate(webView.title, webView.url?.absoluteString, webView.canGoBack, webView.canGoForward, false, 1.0)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            webView.scrollView.refreshControl?.endRefreshing()
            parent.onUpdate(nil, webView.url?.absoluteString, webView.canGoBack, webView.canGoForward, false, 1.0)
        }
    }
}
