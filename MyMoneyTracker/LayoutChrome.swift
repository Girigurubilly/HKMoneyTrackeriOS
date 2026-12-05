import SwiftUI
import UIKit

/// Content layout hints. Navigation chrome itself is the system `TabView`
/// (Duo places it in the vertical toolbar / sidebar — do not draw a custom rail).
enum ShellChrome: Equatable {
    case compact
    case roomy
    case wide
}

struct LayoutMetrics: Equatable {
    var width: CGFloat
    var height: CGFloat
    var isExternal: Bool

    /// Web `roomy` — enough width for Today two-column spread.
    var roomy: Bool { width >= 560 }
    /// Web `rail` / large regular width — system sidebarAdaptable will prefer a sidebar.
    var wide: Bool { width >= 900 && height >= 520 }
    var short: Bool { height <= 480 }

    var chrome: ShellChrome {
        if wide { return .wide }
        if roomy { return .roomy }
        return .compact
    }

    /// Content FAB is fine on compact phones; on Duo the system tab bar owns the edge.
    /// Still allow a content FAB — pad it away from a vertical bar via `toolbarVerticalEdge`.
    var showsContentFAB: Bool { true }

    var todaySpread: Bool { roomy }
    var pageSpread: Bool { roomy }

    /// Back-compat alias used by older call sites.
    var showsBottomDock: Bool { !wide }

    static func resolve(size: CGSize, isExternal: Bool) -> LayoutMetrics {
        LayoutMetrics(width: size.width, height: size.height, isExternal: isExternal)
    }
}

private struct LayoutMetricsKey: EnvironmentKey {
    static let defaultValue = LayoutMetrics(width: 390, height: 844, isExternal: false)
}

extension EnvironmentValues {
    var layoutMetrics: LayoutMetrics {
        get { self[LayoutMetricsKey.self] }
        set { self[LayoutMetricsKey.self] = newValue }
    }
}

enum DisplayScene {
    /// True when this window is on a non-main screen or external-display role.
    /// Not a stand-in for Duo’s own outer cover — that still uses the main screen.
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

/// Content FAB that stays inside the safe area so it does not cover Duo’s vertical system bar.
struct DuoSafeFAB<Label: View>: View {
    var action: () -> Void
    @ViewBuilder var label: () -> Label
    @Environment(\.layoutMetrics) private var layout

    var body: some View {
        Button(action: action, label: label)
            .buttonStyle(PressStyle())
            // Keep inside safe area; on short/cover widths leave a little extra trailing inset.
            .padding(.trailing, layout.short || layout.width < 500 ? 20 : 16)
            .padding(.bottom, 16)
    }
}
