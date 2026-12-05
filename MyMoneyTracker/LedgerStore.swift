import Foundation

/// Local ledger plus an iCloud Drive copy. Uploads go through a file coordinator;
/// a plain atomic write in the ubiquity container never reaches iCloud.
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

    static func accessChoice() -> String? {
        UserDefaults.standard.string(forKey: accessKey)
    }

    static func setAccess(allowed: Bool) {
        UserDefaults.standard.set(allowed ? "allow" : "deny", forKey: accessKey)
    }

    static var cloudAllowed: Bool { accessChoice() == "allow" }

    private enum CloudAccess {
        case ready(URL)
        case signedOut
        case noContainer
        case skipped
    }

    static func warmUp() {
        guard cloudAllowed else { return }
        lock.lock()
        defer { lock.unlock() }
        _ = cloudFileURL()
    }

    static func localFileExists() -> Bool {
        FileManager.default.fileExists(atPath: localURL().path)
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
            do { try data.write(to: url) } catch { writeError = error }
        }
        if let coordError { throw coordError }
        if let writeError { throw writeError }
    }

    private static func code(of error: Error) -> String { String((error as NSError).code) }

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
            let cloud = readUbiquitous(url, appear: 2, download: 8)
            let pick = [local, cloud].compactMap { $0 }.max { $0.editedAt < $1.editedAt }
            let usedCloud = cloud != nil && pick?.editedAt == cloud?.editedAt
            return Result(ok: true, icloud: true, editedAt: pick?.editedAt ?? "", snapshot: pick?.snapshot, reason: usedCloud ? "ok" : "empty", detail: nil)
        }
    }

    /// Write the wrapper `{ editedAt, snapshot }`. iCloud is skipped until the user allows it.
    static func save(snapshot: [String: Any], icloud: Bool) -> Result {
        lock.lock()
        defer { lock.unlock() }
        let edited = ISO8601DateFormatter().string(from: Date())
        var body = snapshot
        body["exportedAt"] = edited
        let wrapper: [String: Any] = ["editedAt": edited, "snapshot": body]
        guard let data = try? JSONSerialization.data(withJSONObject: wrapper) else {
            return Result(ok: false, icloud: false, editedAt: edited, snapshot: nil, reason: "bad-payload", detail: nil)
        }
        do {
            try data.write(to: localURL(), options: .atomic)
        } catch {
            return Result(ok: false, icloud: false, editedAt: edited, snapshot: nil, reason: "local-failed", detail: code(of: error))
        }
        guard icloud, cloudAllowed else {
            return Result(ok: true, icloud: false, editedAt: edited, snapshot: nil, reason: cloudAllowed ? "skipped" : "needs-access", detail: nil)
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
