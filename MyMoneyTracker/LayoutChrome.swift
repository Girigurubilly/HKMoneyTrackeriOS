import SwiftUI
import UIKit

/// Duo / wide layout modes aligned with web `roomy` / `rail` / `short` breakpoints.
enum ShellChrome: Equatable {
    case phoneBottom
    /// Outer cover or external display: vertical tabs on the RIGHT.
    case outerRight
    /// Inner landscape (and large tablets): LEFT rail like web `app-rail`.
    case innerLeft
    /// Wide but not tall enough for rail (inner portrait, outer landscape on main if not cover).
    case roomyBottom
}

struct LayoutMetrics: Equatable {
    var width: CGFloat
    var height: CGFloat
    var isExternal: Bool
    var isCoverDevice: Bool

    var roomy: Bool { width >= 560 }
    var rail: Bool { width >= 900 && height >= 520 }
    var short: Bool { height <= 480 }

    var chrome: ShellChrome {
        // External display / Duo outer cover → right toolbar (Billy).
        if isExternal || isCoverDevice {
            return .outerRight
        }
        if rail { return .innerLeft }
        if roomy { return .roomyBottom }
        return .phoneBottom
    }

    var showsBottomDock: Bool {
        switch chrome {
        case .phoneBottom, .roomyBottom: return true
        case .outerRight, .innerLeft: return false
        }
    }

    var todaySpread: Bool { roomy }
    var pageSpread: Bool { roomy }

    static func resolve(size: CGSize, isExternal: Bool) -> LayoutMetrics {
        LayoutMetrics(
            width: size.width,
            height: size.height,
            isExternal: isExternal,
            isCoverDevice: isCoverSized(width: size.width, height: size.height)
        )
    }

    /// Duo outer cover logical sizes (portrait ~382×580–618, landscape ~594×368–406).
    static func isCoverSized(width: CGFloat, height: CGFloat) -> Bool {
        let short = min(width, height)
        let long = max(width, height)
        // Portrait cover
        if short >= 360 && short <= 420 && long >= 540 && long <= 650 { return true }
        // Landscape cover (short height)
        if height <= 430 && width >= 540 && width <= 640 { return true }
        return false
    }
}

private struct LayoutMetricsKey: EnvironmentKey {
    static let defaultValue = LayoutMetrics(width: 390, height: 844, isExternal: false, isCoverDevice: false)
}

extension EnvironmentValues {
    var layoutMetrics: LayoutMetrics {
        get { self[LayoutMetricsKey.self] }
        set { self[LayoutMetricsKey.self] = newValue }
    }
}

enum DisplayScene {
    /// True when this window is on a non-main screen or external-display role.
    static func isExternalWindow(_ window: UIWindow?) -> Bool {
        guard let scene = window?.windowScene else { return false }
        if scene.session.role == .windowExternalDisplayNonInteractive { return true }
        if scene.screen != UIScreen.main { return true }
        return false
    }
}

struct ExternalWindowReader: UIViewRepresentable {
    var onChange: (Bool) -> Void
    func makeUIView(context: Context) -> UIView {
        let v = UIView()
        v.isUserInteractionEnabled = false
        DispatchQueue.main.async {
            onChange(DisplayScene.isExternalWindow(v.window))
        }
        return v
    }
    func updateUIView(_ uiView: UIView, context: Context) {
        DispatchQueue.main.async {
            onChange(DisplayScene.isExternalWindow(uiView.window))
        }
    }
}
