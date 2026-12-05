import SwiftUI
import UIKit

extension Notification.Name {
    static let moneyTrackerOpenURL = Notification.Name("moneyTrackerOpenURL")
}

@main
struct MyMoneyTrackerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var book = Book()
    @ObservedObject private var settings = AppSettings.shared

    var body: some Scene {
        WindowGroup {
            AppShell()
                .environmentObject(book)
                .environmentObject(settings)
                .background(OrientationAnchor())
                .tint(Ink.accent)
                .id(settings.paintTick)
                .onOpenURL { url in
                    // Native URL handler for Wallet Shortcuts / Universal Links — does not open a webview.
                    book.applyOpenURL(url)
                }
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        NotificationCenter.default.post(name: .moneyTrackerOpenURL, object: url)
        return true
    }

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        NotificationCenter.default.addObserver(forName: UIDevice.orientationDidChangeNotification, object: nil, queue: .main) { _ in
            for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
                for window in scene.windows { Self.enforcePortrait(window) }
            }
        }
        return true
    }

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        Self.locksPortrait(window) ? .portrait : .allButUpsideDown
    }

    static func locksPortrait(_ window: UIWindow?) -> Bool {
        guard let scene = window?.windowScene else { return false }
        // External / Duo outer: allow landscape so the right-side toolbar can use the short-wide pose.
        let role = scene.session.role
        if role == .windowExternalDisplayNonInteractive { return false }
        if scene.screen != UIScreen.main { return false }
        let scale = max(scene.screen.scale, 1)
        let native = scene.screen.nativeBounds
        let w = min(native.width, native.height) / scale
        let h = max(native.width, native.height) / scale
        // Cover portrait pose stays locked upright; cover landscape is handled by size (outerRight chrome).
        return w >= 440 && w <= 520 && h >= 640 && h <= 740
    }

    static func enforcePortrait(_ window: UIWindow?) {
        guard locksPortrait(window), let scene = window?.windowScene else { return }
        guard #available(iOS 16.0, *) else { return }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait)) { _ in }
    }
}

struct OrientationAnchor: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> OrientationController { OrientationController() }
    func updateUIViewController(_ controller: OrientationController, context: Context) {}
}

final class OrientationController: UIViewController {
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        AppDelegate.locksPortrait(view.window) ? .portrait : .allButUpsideDown
    }
    override var shouldAutorotate: Bool { !AppDelegate.locksPortrait(view.window) }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        AppDelegate.enforcePortrait(view.window)
    }
}

enum ICloudPrompt {
    private static var presenting = false
    static func ask(from vc: UIViewController, force: Bool = false, then: @escaping (Bool) -> Void) {
        if !force, let choice = LedgerStore.accessChoice() {
            then(choice == "allow")
            return
        }
        if presenting { then(LedgerStore.cloudAllowed); return }
        presenting = true
        let zh = Copy.zh
        let alert = UIAlertController(
            title: zh ? "「MoneyTracker」想取用 iCloud" : "“MoneyTracker” Would Like to Access iCloud",
            message: zh ? "帳本會備份到 iCloud Drive，方便喺呢部 iPhone 還原。" : "Your ledger is backed up to iCloud Drive so it can be restored on this iPhone.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: zh ? "不允許" : "Don’t Allow", style: .cancel) { _ in
            presenting = false
            LedgerStore.setAccess(allowed: false)
            then(false)
        })
        alert.addAction(UIAlertAction(title: zh ? "允許" : "Allow", style: .default) { _ in
            presenting = false
            LedgerStore.setAccess(allowed: true)
            then(true)
        })
        vc.present(alert, animated: true)
    }

    static func askSettings(from vc: UIViewController) {
        let zh = Copy.zh
        let alert = UIAlertController(
            title: zh ? "需要登入 iCloud" : "Sign in to iCloud",
            message: zh ? "請到「設定」登入 Apple ID，並打開 iCloud Drive。" : "Sign in with your Apple ID in Settings and turn on iCloud Drive.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: zh ? "取消" : "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: zh ? "開啟設定" : "Open Settings", style: .default) { _ in
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        })
        vc.present(alert, animated: true)
    }
}

func topController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let root = scenes.flatMap(\.windows).first { $0.isKeyWindow }?.rootViewController
    var top = root
    while let next = top?.presentedViewController { top = next }
    return top
}
