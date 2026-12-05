import Foundation

/// The old hidden WKWebView IndexedDB migrator is retired.
/// Bring web data across with **More → Import web JSON** (native document picker).
/// Do not load GitHub Pages or any website from the app for ledger access.
enum BookMigrator {
    @available(*, deprecated, message: "Use Book.importWebJSONData — native file import only")
    static func importWebBook(done: @escaping ([String: Any]?) -> Void) {
        done(nil)
    }
}
