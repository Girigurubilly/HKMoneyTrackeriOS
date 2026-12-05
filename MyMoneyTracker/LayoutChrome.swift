import SwiftUI
import UIKit

/// Content layout hints. Navigation chrome itself is the system `TabView`
/// so Duo can move tabs into the vertical system toolbar. Do not draw a
/// custom rail or force `.sidebarAdaptable` (that is a leading sidebar, not the Duo bar).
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
    /// Wide content (two columns / denser reports). Not a cue to use a sidebar tab style.
    var wide: Bool { width >= 900 && height >= 520 }
    var short: Bool { height <= 480 }
    /// Landscape or cover-like aspect where Duo presents bars vertically.
    var landscapeLike: Bool { height < width }

    var chrome: ShellChrome {
        if wide { return .wide }
        if roomy { return .roomy }
        return .compact
    }

    /// Prefer system toolbar Add (icon+title) over a content FAB when the vertical Duo bar is likely.
    var prefersVerticalSystemChrome: Bool {
        isExternal || landscapeLike || short
    }

    /// Content FAB only on phone-like portrait (inner portrait / Pro).
    var showsContentFAB: Bool { !prefersVerticalSystemChrome }

    var todaySpread: Bool { roomy }
    var pageSpread: Bool { roomy }

    /// Back-compat alias used by older call sites.
    var showsBottomDock: Bool { !prefersVerticalSystemChrome }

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
            .padding(.trailing, layout.short || layout.width < 500 ? 20 : 16)
            .padding(.bottom, 16)
    }
}

/// Reads `toolbarVerticalEdge` when available (iOS 27.1 Duo SDK).
/// `nil` edge means horizontal bars (inner portrait / Pro); non-nil means vertical Duo toolbar.
struct ToolbarVerticalBarProbe: View {
    @Binding var active: Bool

    var body: some View {
        if #available(iOS 27.1, *) {
            ToolbarVerticalBarProbeInner(active: $active)
        } else {
            Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
        }
    }
}

@available(iOS 27.1, *)
private struct ToolbarVerticalBarProbeInner: View {
    @Environment(\.toolbarVerticalEdge) private var edge
    @Binding var active: Bool

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .onAppear { sync() }
            .onChange(of: edge != nil) { _, _ in sync() }
    }

    private func sync() {
        let next = edge != nil
        if active != next { active = next }
    }
}
