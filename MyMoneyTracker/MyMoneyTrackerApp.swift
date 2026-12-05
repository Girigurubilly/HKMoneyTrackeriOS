import SwiftUI
import UIKit

@main
struct MyMoneyTrackerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var book = Book()

    var body: some Scene {
        WindowGroup {
            NativeTabs()
                .environmentObject(book)
                .background(OrientationAnchor())
                .tint(Color(red: 0.05, green: 0.36, blue: 0.34))
        }
    }
}

/// The phone and the inner display can turn. The Duo cover, and a window on
/// another display, stay portrait — including when that screen is held vertically.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        NotificationCenter.default.addObserver(forName: UIDevice.orientationDidChangeNotification, object: nil, queue: .main) { _ in
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            for scene in scenes {
                for window in scene.windows { AppDelegate.enforcePortrait(window) }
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
        // Cover display is 466×678 pt. nativeBounds does not swap when the device turns,
        // so a vertical hold still matches and the layout is not allowed to rotate.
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

/// Sits in the hierarchy so a vertical turn on the cover is pushed back to portrait.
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
    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: nil) { _ in
            AppDelegate.enforcePortrait(self.view.window)
        }
    }
}
