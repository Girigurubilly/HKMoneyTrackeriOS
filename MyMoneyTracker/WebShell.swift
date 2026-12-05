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
        guard let scene = window?.windowScene, AppDelegate.locksPortrait(window) else { return }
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
            let requestedCloud = Self.boolFlag(body["icloud"]) ?? true
            let explicitCloud = action == "cloud" || (action == "save" && requestedCloud)
            let run = {
                let allow = LedgerStore.cloudAllowed
                DispatchQueue.global(qos: .userInitiated).async {
                    let result: LedgerStore.Result
                    if action == "save" {
                        result = LedgerStore.save(payload: payload, icloud: requestedCloud && allow)
                    } else if action == "cloud" {
                        result = allow ? LedgerStore.loadCloud() : LedgerStore.load()
                    } else {
                        result = LedgerStore.load()
                    }
                    DispatchQueue.main.async { [weak self] in
                        self?.reply(id: id, result: result)
                    }
                }
            }
            if action == "cloud" && !LedgerStore.cloudAllowed, let host = topController() {
                ICloudPrompt.ask(from: host, force: true) { allowed in
                    if allowed { DispatchQueue.global(qos: .utility).async { LedgerStore.warmUp() } }
                    run()
                }
                return
            }
            if explicitCloud && LedgerStore.accessChoice() == nil, let host = topController() {
                ICloudPrompt.ask(from: host) { allowed in
                    if allowed { DispatchQueue.global(qos: .utility).async { LedgerStore.warmUp() } }
                    run()
                }
                return
            }
            run()
        }

        /// WKScriptMessage booleans arrive as NSNumber. `as? Bool` is not reliable.
        private static func boolFlag(_ value: Any?) -> Bool? {
            if let flag = value as? Bool { return flag }
            if let number = value as? NSNumber { return number.boolValue }
            return nil
        }

        private func reply(id: String, result: LedgerStore.Result) {
            guard let web else { return }
            var body: [String: Any] = [
                "ok": result.ok,
                "icloud": result.icloud,
                "editedAt": result.editedAt,
                "reason": result.reason,
            ]
            if let detail = result.detail, !detail.isEmpty { body["detail"] = detail }
            if let snapshot = result.snapshot { body["snapshot"] = snapshot }
            guard let data = try? JSONSerialization.data(withJSONObject: body),
                  let idData = try? JSONSerialization.data(withJSONObject: [id]),
                  let idJson = String(data: idData, encoding: .utf8),
                  idJson.count >= 2 else { return }
            let idLiteral = String(idJson.dropFirst().dropLast())
            // Base64 so a ledger note cannot break the JavaScript string.
            let b64 = data.base64EncodedString()
            let js = """
            (function(){
              var bin = atob('\(b64)');
              var bytes = new Uint8Array(bin.length);
              for (var i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
              var reply = JSON.parse(new TextDecoder().decode(bytes));
              if (window.__moneyNativeDone) window.__moneyNativeDone(\(idLiteral), reply);
            })()
            """
            web.evaluateJavaScript(js, completionHandler: nil)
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

/// iCloud Drive copy of the ledger. A plain atomic write inside the ubiquity
/// container is ignored by the sync daemon, so uploads go through a file coordinator.
enum LedgerStore {
    struct Result {
        var ok: Bool
        var icloud: Bool
        var editedAt: String
        var snapshot: Any?
        var reason: String
        var detail: String?
    }

    private static let containerID = "iCloud.hk.giriguru.mymoneytracker"
    private static let accessKey = "icloud.access"
    private static let lock = NSLock()

    private enum CloudAccess {
        case ready(URL)
        case signedOut
        case noContainer
        case skipped
    }

    static func accessChoice() -> String? { UserDefaults.standard.string(forKey: accessKey) }
    static func setAccess(allowed: Bool) { UserDefaults.standard.set(allowed ? "allow" : "deny", forKey: accessKey) }
    static var cloudAllowed: Bool { accessChoice() == "allow" }

    /// Call once the user has allowed iCloud, so the container exists before the first save.
    static func warmUp() {
        guard cloudAllowed else { return }
        lock.lock()
        defer { lock.unlock() }
        _ = cloudFileURL()
    }

    private static func localURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MyMoneyTracker", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("ledger.json")
    }

    private static func cloudFileURL() -> CloudAccess {
        guard cloudAllowed else { return .skipped }
        let fm = FileManager.default
        if fm.ubiquityIdentityToken == nil { return .signedOut }
        for attempt in 0..<6 {
            let root = fm.url(forUbiquityContainerIdentifier: containerID) ?? fm.url(forUbiquityContainerIdentifier: nil)
            if let root {
                let docs = root.appendingPathComponent("Documents", isDirectory: true)
                try? fm.createDirectory(at: docs, withIntermediateDirectories: true)
                return .ready(docs.appendingPathComponent("ledger.json"))
            }
            if attempt < 5 { Thread.sleep(forTimeInterval: 0.4) }
        }
        return .noContainer
    }

    private static func parseLedger(_ url: URL) -> (editedAt: String, snapshot: Any)? {
        guard let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let snapshot = obj["snapshot"] else { return nil }
        return (obj["editedAt"] as? String ?? "", snapshot)
    }

    /// Placeholder files exist before the bytes do. Wait, or a restore reads nothing.
    private static func readUbiquitous(_ url: URL, appear: TimeInterval, download: TimeInterval) -> (editedAt: String, snapshot: Any)? {
        let fm = FileManager.default
        let appearUntil = Date().addingTimeInterval(appear)
        while !fm.fileExists(atPath: url.path) && Date() < appearUntil {
            Thread.sleep(forTimeInterval: 0.25)
        }
        guard fm.fileExists(atPath: url.path) else { return nil }
        let downloadUntil = Date().addingTimeInterval(download)
        var asked = false
        while true {
            let status = (try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]))?.ubiquitousItemDownloadingStatus
            if status == nil || status == .current || status == .downloaded { break }
            if !asked {
                try? fm.startDownloadingUbiquitousItem(at: url)
                asked = true
            }
            if Date() >= downloadUntil { break }
            Thread.sleep(forTimeInterval: 0.25)
        }
        var parsed: (String, Any)?
        var coordError: NSError?
        NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [], error: &coordError) { readURL in
            parsed = parseLedger(readURL)
        }
        return parsed ?? parseLedger(url)
    }

    private static func writeUbiquitous(_ data: Data, to dest: URL) throws {
        var coordError: NSError?
        var writeError: Error?
        NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: dest, options: .forReplacing, error: &coordError) { url in
            do {
                try data.write(to: url)
            } catch {
                writeError = error
            }
        }
        if let coordError { throw coordError }
        if let writeError { throw writeError }
    }

    private static func code(of error: Error) -> String {
        String((error as NSError).code)
    }

    static func load() -> Result {
        lock.lock()
        defer { lock.unlock() }
        let local = parseLedger(localURL())
        switch cloudFileURL() {
        case .skipped:
            return Result(ok: true, icloud: false, editedAt: local?.editedAt ?? "", snapshot: local?.snapshot, reason: "needs-access", detail: nil)
        case .signedOut:
            return Result(ok: true, icloud: false, editedAt: local?.editedAt ?? "", snapshot: local?.snapshot, reason: "signed-out", detail: nil)
        case .noContainer:
            return Result(ok: true, icloud: false, editedAt: local?.editedAt ?? "", snapshot: local?.snapshot, reason: "no-container", detail: nil)
        case .ready(let url):
            let cloud = readUbiquitous(url, appear: 2, download: 6)
            let pick = [local, cloud].compactMap { $0 }.max { $0.editedAt < $1.editedAt }
            return Result(ok: true, icloud: true, editedAt: pick?.editedAt ?? "", snapshot: pick?.snapshot, reason: cloud == nil ? "empty" : "ok", detail: nil)
        }
    }

    static func loadCloud() -> Result {
        lock.lock()
        defer { lock.unlock() }
        switch cloudFileURL() {
        case .skipped:
            return Result(ok: true, icloud: false, editedAt: "", snapshot: nil, reason: "needs-access", detail: nil)
        case .signedOut:
            return Result(ok: true, icloud: false, editedAt: "", snapshot: nil, reason: "signed-out", detail: nil)
        case .noContainer:
            return Result(ok: true, icloud: false, editedAt: "", snapshot: nil, reason: "no-container", detail: nil)
        case .ready(let url):
            if let cloud = readUbiquitous(url, appear: 10, download: 12) {
                return Result(ok: true, icloud: true, editedAt: cloud.editedAt, snapshot: cloud.snapshot, reason: "ok", detail: nil)
            }
            return Result(ok: true, icloud: true, editedAt: "", snapshot: nil, reason: "empty", detail: nil)
        }
    }

    static func save(payload: String, icloud: Bool) -> Result {
        lock.lock()
        defer { lock.unlock() }
        guard let data = payload.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return Result(ok: false, icloud: false, editedAt: "", snapshot: nil, reason: "bad-payload", detail: nil)
        }
        let edited = obj["editedAt"] as? String ?? ""
        do {
            try data.write(to: localURL(), options: .atomic)
        } catch {
            return Result(ok: false, icloud: false, editedAt: edited, snapshot: nil, reason: "local-failed", detail: code(of: error))
        }
        guard icloud else {
            return Result(ok: true, icloud: false, editedAt: edited, snapshot: nil, reason: "skipped", detail: nil)
        }
        switch cloudFileURL() {
        case .skipped:
            return Result(ok: true, icloud: false, editedAt: edited, snapshot: nil, reason: "needs-access", detail: nil)
        case .signedOut:
            return Result(ok: true, icloud: false, editedAt: edited, snapshot: nil, reason: "signed-out", detail: nil)
        case .noContainer:
            return Result(ok: true, icloud: false, editedAt: edited, snapshot: nil, reason: "no-container", detail: nil)
        case .ready(let dest):
            do {
                try writeUbiquitous(data, to: dest)
                return Result(ok: true, icloud: true, editedAt: edited, snapshot: nil, reason: "ok", detail: nil)
            } catch {
                return Result(ok: true, icloud: false, editedAt: edited, snapshot: nil, reason: "write-failed", detail: code(of: error))
            }
        }
    }
}
