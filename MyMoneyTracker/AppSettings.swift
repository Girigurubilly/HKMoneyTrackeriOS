import Foundation
import LocalAuthentication
import SwiftUI
import UIKit
import Combine

enum AccessMode: String, CaseIterable, Identifiable {
    case standard, elderly, kid
    var id: String { rawValue }
    var title: String {
        switch self {
        case .standard: return Copy.zh ? "標準" : "Standard"
        case .elderly: return Copy.zh ? "長輩" : "Elderly"
        case .kid: return Copy.zh ? "兒童" : "Kids"
        }
    }
}

struct ThemeColors {
    var background: Color
    var elevated: Color
    var foreground: Color
    var muted: Color
    var accent: Color
    var income: Color
    var expense: Color
    var line: Color
}

enum ThemePreset: String, CaseIterable, Identifiable {
    case normal, dark, explorer, mist, pinky, cyberpunk, hongkong
    var id: String { rawValue }
    var title: String {
        switch self {
        case .normal: return Copy.zh ? "經典" : "Classic"
        case .dark: return Copy.zh ? "深色" : "Dark"
        case .explorer: return Copy.zh ? "探險" : "Explorer"
        case .mist: return Copy.zh ? "薄霧" : "Mist"
        case .pinky: return Copy.zh ? "粉紅" : "Pinky"
        case .cyberpunk: return "Cyberpunk"
        case .hongkong: return Copy.zh ? "香港夜" : "Hong Kong"
        }
    }
    var colors: ThemeColors {
        switch self {
        case .normal:
            return ThemeColors(background: Color(red: 0.949, green: 0.949, blue: 0.969), elevated: .white, foreground: Color(red: 0.110, green: 0.110, blue: 0.118), muted: Color(red: 0.557, green: 0.557, blue: 0.576), accent: Color(red: 0.000, green: 0.478, blue: 1.000), income: Color(red: 0.141, green: 0.541, blue: 0.239), expense: Color(red: 0.843, green: 0.000, blue: 0.082), line: Color(red: 0.898, green: 0.898, blue: 0.918))
        case .dark:
            return ThemeColors(background: Color(red: 0.118, green: 0.145, blue: 0.173), elevated: Color(red: 0.235, green: 0.290, blue: 0.349), foreground: Color(red: 0.957, green: 0.969, blue: 0.973), muted: Color(red: 0.773, green: 0.808, blue: 0.839), accent: Color(red: 0.180, green: 0.788, blue: 0.745), income: Color(red: 0.776, green: 0.882, blue: 0.353), expense: Color(red: 0.882, green: 0.357, blue: 0.424), line: Color(red: 0.290, green: 0.325, blue: 0.369))
        case .explorer:
            return ThemeColors(background: Color(red: 0.965, green: 0.945, blue: 0.906), elevated: .white, foreground: Color(red: 0.075, green: 0.227, blue: 0.212), muted: Color(red: 0.357, green: 0.400, blue: 0.388), accent: Color(red: 0.000, green: 0.365, blue: 0.388), income: Color(red: 0.180, green: 0.545, blue: 0.341), expense: Color(red: 0.761, green: 0.149, blue: 0.180), line: Color(red: 0.894, green: 0.863, blue: 0.796))
        case .mist:
            return ThemeColors(background: Color(red: 0.894, green: 0.933, blue: 0.941), elevated: Color(red: 0.969, green: 0.984, blue: 0.980), foreground: Color(red: 0.110, green: 0.165, blue: 0.200), muted: Color(red: 0.290, green: 0.384, blue: 0.392), accent: Color(red: 0.078, green: 0.478, blue: 0.337), income: Color(red: 0.086, green: 0.337, blue: 0.518), expense: Color(red: 0.769, green: 0.278, blue: 0.353), line: Color(red: 0.827, green: 0.890, blue: 0.894))
        case .pinky:
            return ThemeColors(background: Color(red: 0.992, green: 0.910, blue: 0.941), elevated: Color(red: 1.000, green: 0.969, blue: 0.980), foreground: Color(red: 0.290, green: 0.141, blue: 0.220), muted: Color(red: 0.647, green: 0.420, blue: 0.525), accent: Color(red: 0.910, green: 0.353, blue: 0.549), income: Color(red: 0.184, green: 0.604, blue: 0.518), expense: Color(red: 0.769, green: 0.231, blue: 0.353), line: Color(red: 0.953, green: 0.816, blue: 0.871))
        case .cyberpunk:
            return ThemeColors(background: Color(red: 0.027, green: 0.078, blue: 0.047), elevated: Color(red: 0.063, green: 0.141, blue: 0.094), foreground: Color(red: 0.957, green: 1.000, blue: 0.965), muted: Color(red: 0.490, green: 0.604, blue: 0.525), accent: Color(red: 0.714, green: 1.000, blue: 0.416), income: Color(red: 0.490, green: 1.000, blue: 0.416), expense: Color(red: 1.000, green: 0.353, blue: 0.416), line: Color(red: 0.102, green: 0.200, blue: 0.141))
        case .hongkong:
            return ThemeColors(background: Color(red: 0.078, green: 0.031, blue: 0.055), elevated: Color(red: 0.141, green: 0.063, blue: 0.094), foreground: Color(red: 1.000, green: 0.914, blue: 0.769), muted: Color(red: 0.769, green: 0.573, blue: 0.471), accent: Color(red: 1.000, green: 0.294, blue: 0.361), income: Color(red: 0.941, green: 0.757, blue: 0.294), expense: Color(red: 1.000, green: 0.478, blue: 0.851), line: Color(red: 0.290, green: 0.141, blue: 0.188))
        }
    }
}

enum WallpaperMode: String, CaseIterable, Identifiable {
    case none, theme, custom
    var id: String { rawValue }
    var title: String {
        switch self {
        case .none: return Copy.zh ? "冇" : "None"
        case .theme: return Copy.zh ? "主題" : "Theme"
        case .custom: return Copy.zh ? "自訂相簿" : "Photo"
        }
    }
}

enum NavSlot: String, CaseIterable, Identifiable, Hashable {
    case today, assets, budget, reports, more
    var id: String { rawValue }
    var title: String {
        switch self {
        case .today: return Copy.zh ? "今天" : "Today"
        case .assets: return Copy.zh ? "資產" : "Assets"
        case .budget: return Copy.zh ? "預算" : "Budget"
        case .reports: return Copy.zh ? "報表" : "Reports"
        case .more: return Copy.zh ? "更多" : "More"
        }
    }
    var defaultIcon: String {
        switch self {
        case .today: return "sun.max"
        case .assets: return "creditcard"
        case .budget: return "chart.pie"
        case .reports: return "doc.text"
        case .more: return "ellipsis"
        }
    }
}

enum FontSizePreset: String, CaseIterable, Identifiable {
    case sm, md, lg, xl
    var id: String { rawValue }
    var title: String {
        switch self {
        case .sm: return Copy.zh ? "小" : "S"
        case .md: return Copy.zh ? "中" : "M"
        case .lg: return Copy.zh ? "大" : "L"
        case .xl: return Copy.zh ? "特大" : "XL"
        }
    }
    var scale: CGFloat {
        switch self {
        case .sm: return 0.92
        case .md: return 1.0
        case .lg: return 1.12
        case .xl: return 1.28
        }
    }
}

final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    @Published var theme: ThemePreset {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "app.theme") }
    }
    @Published var accessMode: AccessMode {
        didSet {
            UserDefaults.standard.set(accessMode.rawValue, forKey: "app.accessMode")
            if accessMode == .elderly, fontSize == .sm || fontSize == .md { fontSize = .lg }
        }
    }
    @Published var fontSize: FontSizePreset {
        didSet { UserDefaults.standard.set(fontSize.rawValue, forKey: "app.fontSize") }
    }
    @Published var appLockEnabled: Bool {
        didSet {
            UserDefaults.standard.set(appLockEnabled, forKey: "app.lockEnabled")
            if appLockEnabled { unlocked = false }
            else { unlocked = true }
        }
    }
    @Published var unlocked = false
    @Published var lockError = ""
    @Published var wallpaperMode: WallpaperMode {
        didSet { UserDefaults.standard.set(wallpaperMode.rawValue, forKey: "app.wallpaperMode") }
    }
    @Published var wallpaperOpacity: Double {
        didSet { UserDefaults.standard.set(wallpaperOpacity, forKey: "app.wallpaperOpacity") }
    }
    /// SF Symbol name overrides per nav slot.
    @Published var navIcons: [String: String] {
        didSet { UserDefaults.standard.set(navIcons, forKey: "app.navIcons") }
    }
    /// Tick so views observing settings redraw Ink-dependent layouts.
    @Published var paintTick = 0

    var effectiveScale: CGFloat {
        let base = fontSize.scale
        if accessMode == .elderly { return max(base, 1.2) }
        if accessMode == .kid { return max(base, 1.08) }
        return base
    }

    init() {
        let t = UserDefaults.standard.string(forKey: "app.theme") ?? "normal"
        theme = ThemePreset(rawValue: t) ?? .normal
        let a = UserDefaults.standard.string(forKey: "app.accessMode") ?? "standard"
        accessMode = AccessMode(rawValue: a) ?? .standard
        let f = UserDefaults.standard.string(forKey: "app.fontSize") ?? "md"
        fontSize = FontSizePreset(rawValue: f) ?? .md
        let lockOn = UserDefaults.standard.bool(forKey: "app.lockEnabled")
        appLockEnabled = lockOn
        let wm = UserDefaults.standard.string(forKey: "app.wallpaperMode") ?? "none"
        wallpaperMode = WallpaperMode(rawValue: wm) ?? .none
        let op = UserDefaults.standard.double(forKey: "app.wallpaperOpacity")
        wallpaperOpacity = op > 0 ? min(0.7, max(0.1, op)) : 0.28
        navIcons = (UserDefaults.standard.dictionary(forKey: "app.navIcons") as? [String: String]) ?? [:]
        unlocked = !lockOn
    }

    func bumpPaint() { paintTick &+= 1 }

    func icon(for slot: NavSlot) -> String {
        if let custom = navIcons[slot.rawValue], !custom.isEmpty { return custom }
        return defaultIcon(for: slot, theme: theme)
    }

    func setNavIcon(_ slot: NavSlot, _ symbol: String) {
        var next = navIcons
        if symbol.isEmpty || symbol == slot.defaultIcon {
            next.removeValue(forKey: slot.rawValue)
        } else {
            next[slot.rawValue] = symbol
        }
        navIcons = next
        bumpPaint()
    }

    func resetNavIcons() {
        navIcons = [:]
        bumpPaint()
    }

    func defaultIcon(for slot: NavSlot, theme: ThemePreset) -> String {
        switch theme {
        case .explorer:
            switch slot {
            case .today: return "sun.max"
            case .assets: return "map"
            case .budget: return "suitcase"
            case .reports: return "airplane"
            case .more: return "ellipsis"
            }
        case .pinky:
            switch slot {
            case .today: return "heart"
            case .assets: return "diamond"
            case .budget: return "leaf"
            case .reports: return "star"
            case .more: return "ellipsis"
            }
        case .cyberpunk:
            switch slot {
            case .today: return "bolt"
            case .assets: return "flame"
            case .budget: return "antenna.radiowaves.left.and.right"
            case .reports: return "circle.hexagongrid"
            case .more: return "ellipsis"
            }
        case .hongkong:
            switch slot {
            case .today: return "building.columns"
            case .assets: return "ferry"
            case .budget: return "chart.pie"
            case .reports: return "chart.bar"
            case .more: return "ellipsis"
            }
        case .dark:
            switch slot {
            case .today: return "chart.xyaxis.line"
            case .assets: return "chart.bar.xaxis"
            default: return slot.defaultIcon
            }
        default:
            return slot.defaultIcon
        }
    }

    var wallpaperFileURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("custom-wallpaper.jpg")
    }

    func loadWallpaperImage() -> UIImage? {
        let url = wallpaperFileURL
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    func saveWallpaper(_ image: UIImage) {
        guard let data = image.jpegData(compressionQuality: 0.82) else { return }
        try? data.write(to: wallpaperFileURL, options: .atomic)
        wallpaperMode = .custom
        bumpPaint()
    }

    func clearCustomWallpaper() {
        try? FileManager.default.removeItem(at: wallpaperFileURL)
        if wallpaperMode == .custom { wallpaperMode = .none }
        bumpPaint()
    }

    func authenticate() {
        lockError = ""
        let ctx = LAContext()
        var err: NSError?
        let policy: LAPolicy = ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err)
            ? .deviceOwnerAuthenticationWithBiometrics
            : .deviceOwnerAuthentication
        guard ctx.canEvaluatePolicy(policy, error: &err) else {
            unlocked = true
            lockError = Copy.zh ? "此裝置未設定解鎖方式，已略過鎖定。" : "No device unlock method; lock skipped."
            return
        }
        let reason = Copy.zh ? "解鎖 MoneyTracker" : "Unlock MoneyTracker"
        ctx.evaluatePolicy(policy, localizedReason: reason) { ok, error in
            DispatchQueue.main.async {
                self.unlocked = ok
                if !ok {
                    self.lockError = error?.localizedDescription ?? (Copy.zh ? "解鎖失敗" : "Unlock failed")
                }
            }
        }
    }

    func lockNow() {
        guard appLockEnabled else { return }
        unlocked = false
    }
}
