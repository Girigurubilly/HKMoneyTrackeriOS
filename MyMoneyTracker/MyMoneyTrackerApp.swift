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

/// The phone can turn. A window on an external display stays portrait.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        DispatchQueue.global(qos: .utility).async {
            LedgerStore.warmUp()
        }
        return true
    }

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        if Self.onExternalDisplay(window) { return .portrait }
        return .allButUpsideDown
    }

    static func onExternalDisplay(_ window: UIWindow?) -> Bool {
        guard let scene = window?.windowScene else { return false }
        if scene.session.role == .windowExternalDisplay || scene.session.role == .windowExternalDisplayNonInteractive {
            return true
        }
        return scene.screen != UIScreen.main
    }
}

struct RootView: View {
    var body: some View {
        WebShell(url: AppSite.home)
            .ignoresSafeArea()
            .background(Color(red: 0.965, green: 0.945, blue: 0.906))
    }
}
