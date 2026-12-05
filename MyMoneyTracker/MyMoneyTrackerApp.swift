import SwiftUI
import UIKit

@main
struct MyMoneyTrackerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// The phone and the inner display can turn. The Duo cover, and a window on
/// another display, stay portrait — including when that screen is held vertically.
final class AppDelegate: NSObject, UIApplicationDelegate {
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
        if Self.locksPortrait(window) { return .portrait }
        return .allButUpsideDown
    }

    static func locksPortrait(_ window: UIWindow?) -> Bool {
        guard let scene = window?.windowScene else { return false }
        let role = scene.session.role
        if role == .windowExternalDisplay || role == .windowExternalDisplayNonInteractive { return true }
        if scene.screen != UIScreen.main { return true }
        let scale = max(scene.screen.scale, 1)
        let native = scene.screen.nativeBounds
        let w = min(native.width, native.height) / scale
        let h = max(native.width, native.height) / scale
        return w >= 440 && w <= 520 && h >= 640 && h <= 740
    }

    static func enforcePortrait(_ window: UIWindow?) {
        guard locksPortrait(window), let scene = window?.windowScene else { return }
        guard #available(iOS 16.0, *) else { return }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait)) { _ in }
    }
}

struct RootView: View {
    var body: some View {
        WebShell(url: AppSite.home)
            .ignoresSafeArea()
            .background(Color(red: 0.965, green: 0.945, blue: 0.906))
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    guard LedgerStore.accessChoice() == nil, let vc = topController() else { return }
                    ICloudPrompt.ask(from: vc) { allowed in
                        guard allowed else { return }
                        DispatchQueue.global(qos: .utility).async { LedgerStore.warmUp() }
                        if FileManager.default.ubiquityIdentityToken == nil, let host = topController() {
                            ICloudPrompt.askSettings(from: host)
                        }
                    }
                }
            }
    }
}

enum ICloudPrompt {
    private static var presenting = false

    static func ask(from vc: UIViewController, force: Bool = false, then: @escaping (Bool) -> Void) {
        if !force, let choice = LedgerStore.accessChoice() {
            then(choice == "allow")
            return
        }
        if presenting {
            then(LedgerStore.cloudAllowed)
            return
        }
        presenting = true
        let zh = Locale.preferredLanguages.first?.hasPrefix("zh") == true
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
        let zh = Locale.preferredLanguages.first?.hasPrefix("zh") == true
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
