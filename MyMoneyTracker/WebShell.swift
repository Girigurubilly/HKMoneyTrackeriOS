import SwiftUI
import WebKit

enum AppSite {
    /// Live site. Records stay in this app's WebKit store, not in Safari.
    static let home = URL(string: "https://girigurubilly.github.io/MoneyTracker/")!
}

/// Full-screen host. On iPhone Duo the page draws the tab bar in the side
/// inset; this view only tells the page how wide that inset is.
final class DuoSafeHost: UIView {
    let web: WKWebView
    private var appliedSide = ""

    init(web: WKWebView) {
        self.web = web
        super.init(frame: .zero)
        backgroundColor = .clear
        addSubview(web)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard let scene = window?.windowScene, AppDelegate.onExternalDisplay(window) else { return }
        if #available(iOS 16.0, *) {
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait)) { _ in }
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        web.frame = bounds
        publishSideNav(force: false)
    }

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        setNeedsLayout()
    }

    func resetSideToken() {
        appliedSide = ""
    }

    /// A side inset this wide is the Duo toolbar, not an iPhone notch.
    func publishSideNav(force: Bool) {
        let insets = safeAreaInsets
        let side = max(insets.left, insets.right)
        let on = bounds.width > 0 && side >= 64
        let edge = insets.right >= insets.left ? "right" : "left"
        let token = on ? "\(edge):\(Int(side.rounded()))" : "off"
        if !force && token == appliedSide { return }
        appliedSide = token
        let js: String
        if on {
            js = "document.documentElement.dataset.sideNav='\(edge)';document.documentElement.style.setProperty('--side-nav-w','\(side)px');"
        } else {
            js = "delete document.documentElement.dataset.sideNav;document.documentElement.style.removeProperty('--side-nav-w');"
        }
        web.evaluateJavaScript(js, completionHandler: nil)
    }
}

struct WebShell: UIViewRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> DuoSafeHost {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        // Lets the page's service worker run (iOS 16.4+) so a later open works with no signal.
        config.limitsNavigationsToAppBoundDomains = true
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.allowsInlineMediaPlayback = true
        let native = WKUserScript(
            source: "document.documentElement.dataset.native='ios';",
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
        config.userContentController.addUserScript(native)
        config.userContentController.add(context.coordinator, name: "money")

        let web = WKWebView(frame: .zero, configuration: config)
        web.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 MyMoneyTracker/1"
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.allowsBackForwardNavigationGestures = true
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        if #available(iOS 16.4, *) {
            web.isInspectable = true
        }

        let refresh = UIRefreshControl()
        refresh.addTarget(context.coordinator, action: #selector(Coordinator.reload(_:)), for: .valueChanged)
        web.scrollView.refreshControl = refresh
        context.coordinator.web = web
        context.coordinator.refresh = refresh
        web.load(URLRequest(url: url))
        return DuoSafeHost(web: web)
    }

    func updateUIView(_ host: DuoSafeHost, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        weak var web: WKWebView?
        weak var refresh: UIRefreshControl?

        @objc func reload(_ sender: UIRefreshControl) {
            web?.reload()
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "money",
                  let body = message.body as? [String: Any],
                  let id = body["id"] as? String,
                  let action = body["action"] as? String else { return }
            let payload = body["payload"] as? String ?? ""
            let wantCloud = (body["icloud"] as? Bool) ?? true
            DispatchQueue.global(qos: .userInitiated).async {
                let result: LedgerStore.Result
                if action == "save" {
                    result = LedgerStore.save(payload: payload, icloud: wantCloud)
                } else {
                    result = LedgerStore.load()
                }
                DispatchQueue.main.async { [weak self] in
                    self?.reply(id: id, result: result)
                }
            }
        }

        private func reply(id: String, result: LedgerStore.Result) {
            guard let web else { return }
            var body: [String: Any] = [
                "ok": result.ok,
                "icloud": result.icloud,
                "editedAt": result.editedAt,
            ]
            if let snapshot = result.snapshot {
                body["snapshot"] = snapshot
            }
            guard let data = try? JSONSerialization.data(withJSONObject: body),
                  let json = String(data: data, encoding: .utf8),
                  let idData = try? JSONSerialization.data(withJSONObject: [id]),
                  let idJson = String(data: idData, encoding: .utf8),
                  idJson.count >= 2 else { return }
            let idLiteral = String(idJson.dropFirst().dropLast())
            web.evaluateJavaScript("window.__moneyNativeDone && window.__moneyNativeDone(\(idLiteral), \(json))")
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            (webView.superview as? DuoSafeHost)?.resetSideToken()
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            refresh?.endRefreshing()
            (webView.superview as? DuoSafeHost)?.publishSideNav(force: true)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            refresh?.endRefreshing()
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            refresh?.endRefreshing()
            let code = (error as NSError).code
            if code == NSURLErrorCancelled { return }
            // A failed first paint still leaves the cached copy if the service worker has one.
            if webView.url == nil {
                webView.loadHTMLString(AppSite.offlineHTML, baseURL: AppSite.home)
            }
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }
    }
}

extension AppSite {
    static let offlineHTML = """
    <!doctype html>
    <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
    <title>我的錢途</title>
    <body style="margin:0;min-height:100vh;display:grid;place-items:center;background:#f6f1e7;color:#133a36;font-family:-apple-system,PingFang HK,sans-serif;text-align:center;padding:32px">
      <div>
        <h1 style="font-size:28px;margin:0 0 8px">我的錢途</h1>
        <p style="margin:0;line-height:1.5">暫時連唔到。用有網絡開一次之後，之後冇訊號都開到。</p>
      </div>
    </body>
    """
}

enum LedgerStore {
    struct Result {
        var ok: Bool
        var icloud: Bool
        var editedAt: String
        var snapshot: Any?
    }

    private static func localURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MyMoneyTracker", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("ledger.json")
    }

    private static func icloudURL() -> URL? {
        guard let root = FileManager.default.url(forUbiquityContainerIdentifier: nil) else { return nil }
        let docs = root.appendingPathComponent("Documents", isDirectory: true)
        try? FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
        return docs.appendingPathComponent("ledger.json")
    }

    private static func readFile(_ url: URL) -> (editedAt: String, snapshot: Any)? {
        if let values = try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]),
           values.ubiquitousItemDownloadingStatus != URLUbiquitousItemDownloadingStatus.current {
            try? FileManager.default.startDownloadingUbiquitousItem(at: url)
        }
        guard let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let snapshot = obj["snapshot"] else { return nil }
        let edited = obj["editedAt"] as? String ?? ""
        return (edited, snapshot)
    }

    static func load() -> Result {
        let local = readFile(localURL())
        let cloudURL = icloudURL()
        let cloud = cloudURL.flatMap { readFile($0) }
        let pick = [local, cloud].compactMap { $0 }.max { $0.editedAt < $1.editedAt }
        return Result(ok: true, icloud: cloudURL != nil, editedAt: pick?.editedAt ?? "", snapshot: pick?.snapshot)
    }

    static func save(payload: String, icloud: Bool) -> Result {
        guard let data = payload.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return Result(ok: false, icloud: false, editedAt: "", snapshot: nil)
        }
        let edited = obj["editedAt"] as? String ?? ""
        do {
            try data.write(to: localURL(), options: .atomic)
        } catch {
            return Result(ok: false, icloud: false, editedAt: edited, snapshot: nil)
        }
        var copied = false
        if icloud, let dest = icloudURL() {
            do {
                if FileManager.default.fileExists(atPath: dest.path) {
                    try FileManager.default.removeItem(at: dest)
                }
                try data.write(to: dest, options: .atomic)
                copied = true
            } catch {
                copied = false
            }
        }
        return Result(ok: true, icloud: copied, editedAt: edited, snapshot: nil)
    }
}
