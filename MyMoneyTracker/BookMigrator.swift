import WebKit

/// One-time read of the old in-app web book (IndexedDB) so the native app
/// opens the same ledger. Runs only when there is no local ledger file yet.
enum BookMigrator {
    static func importWebBook(done: @escaping ([String: Any]?) -> Void) {
        DispatchQueue.main.async {
            let host = Migrator()
            host.finish = done
            host.start()
            // Keep the web view alive until it replies.
            holder = host
        }
    }

    private static var holder: Migrator?
    fileprivate static func release() { holder = nil }
}

private final class Migrator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    var finish: (([String: Any]?) -> Void)?
    private var web: WKWebView?
    private var replied = false

    func start() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.userContentController.add(self, name: "migrate")
        let js = """
        (function(){
          function send(obj){ try { window.webkit.messageHandlers.migrate.postMessage(obj); } catch (e) { window.webkit.messageHandlers.migrate.postMessage({empty:true}); } }
          var req = indexedDB.open('hk-life-money-v1');
          req.onerror = function(){ send({empty:true}); };
          req.onsuccess = function(){
            var db = req.result;
            var names = Array.prototype.slice.call(db.objectStoreNames);
            if (!names.length) { send({empty:true}); return; }
            var tx = db.transaction(names, 'readonly');
            var out = {};
            var left = names.length;
            names.forEach(function(name){
              var r = tx.objectStore(name).getAll();
              r.onsuccess = function(){ out[name] = r.result; left--; if (left === 0) send(out); };
              r.onerror = function(){ left--; if (left === 0) send(out); };
            });
          };
        })();
        """
        config.userContentController.addUserScript(WKUserScript(source: js, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        let view = WKWebView(frame: .zero, configuration: config)
        view.navigationDelegate = self
        web = view
        view.load(URLRequest(url: URL(string: "https://girigurubilly.github.io/MoneyTracker/")!))
        DispatchQueue.main.asyncAfter(deadline: .now() + 12) { [weak self] in self?.reply(nil) }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        let body = message.body as? [String: Any]
        if body?["empty"] as? Bool == true { reply(nil); return }
        reply(body)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        reply(nil)
    }

    private func reply(_ dump: [String: Any]?) {
        guard !replied else { return }
        replied = true
        web?.configuration.userContentController.removeScriptMessageHandler(forName: "migrate")
        finish?(dump)
        finish = nil
        web = nil
        BookMigrator.release()
    }
}
