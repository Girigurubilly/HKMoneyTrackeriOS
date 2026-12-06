import SwiftUI

enum Ink {
    private static var c: ThemeColors { AppSettings.shared.theme.colors }
    static var background: Color { c.background }
    static var elevated: Color { c.elevated }
    static var foreground: Color { c.foreground }
    static var muted: Color { c.muted }
    static var faint: Color { c.muted.opacity(0.85) }
    static var line: Color { c.line }
    static var accent: Color { c.accent }
    static var accentSoft: Color { c.accent.opacity(0.14) }
    static var income: Color { c.income }
    static var expense: Color { c.expense }
    static var watch: Color { Color(red: 0.788, green: 0.204, blue: 0.000) }
    static var ring: Color { c.line }
    static let chart: [Color] = [
        Color(red: 0.188, green: 0.820, blue: 0.345),
        Color(red: 0.392, green: 0.824, blue: 1.000),
        Color(red: 1.000, green: 0.839, blue: 0.039),
        Color(red: 1.000, green: 0.231, blue: 0.188),
        Color(red: 1.000, green: 0.624, blue: 0.039),
        Color(red: 0.353, green: 0.784, blue: 0.980),
        Color(red: 0.749, green: 0.353, blue: 0.949),
        Color(red: 1.000, green: 0.216, blue: 0.373),
    ]
}

enum Copy {
    static var zh: Bool {
        let saved = UserDefaults.standard.string(forKey: "app.locale")
        if saved == "zh-HK" { return true }
        if saved == "en" { return false }
        return Locale.preferredLanguages.first?.hasPrefix("zh") == true
    }
    static func toggleLocale() {
        UserDefaults.standard.set(zh ? "en" : "zh-HK", forKey: "app.locale")
    }
    static func name(_ en: String, _ z: String) -> String {
        if zh, !z.isEmpty { return z }
        return en.isEmpty ? z : en
    }
    static func money(_ n: Double, _ ccy: String) -> String {
        if ccy == "MILES" { return zh ? "\(Int(n.rounded())) 里" : "\(Int(n.rounded())) mi" }
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.currencyCode = ccy.isEmpty ? "HKD" : ccy
        f.maximumFractionDigits = ccy == "JPY" ? 0 : 2
        return f.string(from: NSNumber(value: n)) ?? String(format: "%.2f", n)
    }

    /// Web `hkdSupplement` — secondary line under a foreign-currency amount.
    /// Returns nil for HKD / MILES / zero / non-finite (same as web).
    static func hkdSupplement(
        amount: Double,
        currency: String,
        rates: [String: Double],
        fxToHkd: Double? = nil,
        sign: Bool = false
    ) -> String? {
        let ccy = currency.uppercased()
        if ccy == "HKD" || ccy == "MILES" || ccy.isEmpty { return nil }
        guard amount.isFinite, amount != 0 else { return nil }
        let hkd = LedgerCalc.toHkd(amount: amount, currency: ccy, rates: rates, fxToHkd: fxToHkd)
        let absText = money(abs(hkd), "HKD")
        let text: String
        if sign {
            if hkd > 0 { text = "+" + absText }
            else if hkd < 0 { text = "−" + absText }
            else { text = absText }
        } else if hkd < 0 {
            text = "−" + absText
        } else {
            text = absText
        }
        return zh ? "約 \(text)" : "≈ \(text)"
    }

    static let fxCurrencies = [
        "HKD", "USD", "JPY", "CNY", "TWD", "THB", "GBP", "EUR",
        "AUD", "SGD", "CHF", "MOP", "KRW", "CAD", "NZD", "INR",
    ]
    static let groups = ["cash", "credit", "assets", "housing", "loyalty"]
    static func groupTitle(_ id: String) -> String {
        switch id {
        case "cash": return zh ? "現金" : "Cash"
        case "credit": return zh ? "信貸" : "Credit"
        case "assets": return zh ? "投資" : "Investments"
        case "housing": return zh ? "物業" : "Housing"
        case "loyalty": return zh ? "里數" : "Miles"
        default: return id
        }
    }
    static func defaultType(_ group: String) -> String {
        switch group {
        case "credit": return "credit"
        case "assets": return "investment"
        case "housing": return "property"
        case "loyalty": return "miles"
        default: return "current"
        }
    }
    static func groupFor(_ type: String) -> String {
        switch type {
        case "credit", "loan": return "credit"
        case "investment", "mpf", "other_asset": return "assets"
        case "property", "mortgage": return "housing"
        case "miles": return "loyalty"
        default: return "cash"
        }
    }
    static func accountTypeTitle(_ type: String) -> String {
        switch type {
        case "current": return zh ? "往來" : "Current"
        case "savings": return zh ? "儲蓄" : "Savings"
        case "cash": return zh ? "現金" : "Cash"
        case "fx": return zh ? "外幣" : "FX"
        case "ewallet": return zh ? "電子錢包" : "E-wallet"
        case "debit": return zh ? "扣帳卡" : "Debit card"
        case "credit": return zh ? "信用卡" : "Credit card"
        case "loan": return zh ? "貸款" : "Loan"
        case "investment": return zh ? "投資" : "Investment"
        case "mpf": return zh ? "強積金" : "MPF"
        case "property": return zh ? "物業" : "Property"
        case "mortgage": return zh ? "按揭" : "Mortgage"
        case "miles": return zh ? "亞洲萬里通" : "Asia Miles"
        case "other_asset": return zh ? "其他資產" : "Other asset"
        default: return type
        }
    }
    static func pct(_ ratio: Double) -> String {
        let f = NumberFormatter()
        f.numberStyle = .percent
        f.maximumFractionDigits = 1
        f.minimumFractionDigits = 0
        return f.string(from: NSNumber(value: ratio)) ?? "—"
    }

    /// Web `monthTitle` — zh `12月 2026`, en short month `Dec 2026` (not full "December").
    static func monthTitle(_ month: String) -> String {
        let parts = month.split(separator: "-").compactMap { Int($0) }
        guard parts.count >= 2, (1...12).contains(parts[1]) else { return month }
        let y = parts[0]
        let m = parts[1]
        if zh { return "\(m)月 \(y)" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_HK")
        f.dateFormat = "MMM yyyy"
        var c = DateComponents()
        c.year = y
        c.month = m
        c.day = 1
        guard let date = Calendar(identifier: .gregorian).date(from: c) else { return month }
        return f.string(from: date)
    }

    /// Web `dateRangeLabel`.
    static func dateRangeLabel(start: String, end: String) -> String {
        func parts(_ iso: String) -> (Int, Int, Int)? {
            let p = iso.split(separator: "-").compactMap { Int($0) }
            guard p.count >= 3 else { return nil }
            return (p[0], p[1], p[2])
        }
        guard let s = parts(start), let e = parts(end) else { return "\(start) → \(end)" }
        if zh {
            if s.0 == e.0 { return "\(s.1)月\(s.2)日 → \(e.1)月\(e.2)日" }
            return "\(s.0)年\(s.1)月\(s.2)日 → \(e.0)年\(e.1)月\(e.2)日"
        }
        if s.0 == e.0 { return "\(s.2)/\(s.1) → \(e.2)/\(e.1)" }
        return "\(s.2)/\(s.1)/\(s.0) → \(e.2)/\(e.1)/\(e.0)"
    }

    /// Web `mdLabel`.
    static func mdLabel(_ iso: String) -> String {
        let p = iso.split(separator: "-").compactMap { Int($0) }
        guard p.count >= 3 else { return iso }
        if zh { return "\(p[1])月 \(p[2])" }
        return "\(p[1])/\(p[2])"
    }

    // Shared bilingual labels for medium-gap screens
    static var appearance: String { zh ? "外觀" : "Appearance" }
    static var appearanceHint: String { zh ? "主題、字級、桌布同導覽圖示會套用成個 App。" : "Theme, type size, wallpaper and nav icons apply across the app." }
    static var accessMode: String { zh ? "使用模式" : "Access mode" }
    static var accessHint: String { zh ? "長輩模式放大字級與按鈕。兒童可記帳、管理常用帳戶，同用簡單預算。" : "Elderly mode uses larger text. Kids can add transactions, manage everyday accounts, and use a simple budget." }
    static var security: String { zh ? "保安" : "Security" }
    static var securityHint: String { zh ? "用 Face ID／裝置密碼鎖定 App。帳本只存在你部機（iCloud 暫時關閉），唔會上傳到伺服器。" : "Lock the app with Face ID or your device passcode. The ledger stays on this device (iCloud temporarily off) — nothing is uploaded to a server." }
    static var appLock: String { zh ? "App 鎖定" : "App lock" }
    static var unlock: String { zh ? "解鎖" : "Unlock" }
    static var holdings: String { zh ? "持倉" : "Holdings" }
    static var prices: String { zh ? "價格" : "Prices" }
    static var marketValue: String { zh ? "市值" : "Market value" }
    static var unrealized: String { zh ? "未實現盈虧" : "Unrealized P/L" }
    static var lastPrice: String { zh ? "現價" : "Last price" }
    static var qty: String { zh ? "數量" : "Qty" }
    static var noHoldings: String { zh ? "未有持倉。可喺呢度新增，或由網頁 JSON 匯入。" : "No holdings yet. Add some here, or import a web JSON backup." }
    static var fontSize: String { zh ? "字級" : "Text size" }
    static var theme: String { zh ? "主題" : "Theme" }
    static var setupPrefs: String { zh ? "偏好" : "Preferences" }
    static var targetMode: String { zh ? "預算目標" : "Budget target" }
    static var targetAll: String { zh ? "全部開支" : "All spending" }
    static var targetRegular: String { zh ? "固定為主" : "Regulars-first" }
    static var leftOfCap: String { zh ? "尚餘" : "Left" }
    static var overCap: String { zh ? "超出" : "Over" }
    static var ofCap: String { zh ? "佔上限" : "of cap" }

}

enum PadMath {
    static func apply(_ expr: String, _ key: String) -> String {
        let mapped = key == "×" ? "*" : key == "÷" ? "/" : key == "−" ? "-" : key
        if mapped == "back" { return String(expr.dropLast()) }
        if mapped == "=" { return commit(expr) }
        if mapped == "±" {
            if expr.isEmpty { return "-" }
            if expr.hasPrefix("-") { return String(expr.dropFirst()) }
            return "-" + expr
        }
        if "+-*/".contains(mapped) {
            if expr.isEmpty { return mapped == "-" ? "-" : "0" + mapped }
            if let last = expr.last, "+-*/".contains(last) { return String(expr.dropLast()) + mapped }
            return expr + mapped
        }
        if mapped == "." {
            let last = expr.split { "+-*/".contains($0) }.last.map(String.init) ?? ""
            if last.contains(".") { return expr }
            return expr + (last.isEmpty ? "0." : ".")
        }
        if mapped.count == 1, mapped.first?.isNumber == true { return expr == "0" ? mapped : expr + mapped }
        return expr
    }

    static func commit(_ raw: String) -> String {
        guard let n = parse(raw) else { return raw }
        let v = abs(n)
        if v == v.rounded() { return String(Int(v)) }
        return String(format: "%g", (v * 10000).rounded() / 10000)
    }

    static func resolve(_ raw: String) -> Double { abs(parse(raw) ?? Double(raw) ?? 0) }

    static func parse(_ raw: String) -> Double? {
        let s = raw.replacingOccurrences(of: "×", with: "*").replacingOccurrences(of: "÷", with: "/").replacingOccurrences(of: "−", with: "-")
        var i = s.startIndex
        func peek() -> Character? { i < s.endIndex ? s[i] : nil }
        func parseExpr() -> Double? {
            guard var v = parseTerm() else { return nil }
            while let c = peek(), c == "+" || c == "-" {
                s.formIndex(after: &i)
                guard let r = parseTerm() else { return nil }
                v = c == "+" ? v + r : v - r
            }
            return v
        }
        func parseTerm() -> Double? {
            guard var v = parseFactor() else { return nil }
            while let c = peek(), c == "*" || c == "/" {
                s.formIndex(after: &i)
                guard let r = parseFactor() else { return nil }
                if c == "/" { if r == 0 { return nil }; v /= r } else { v *= r }
            }
            return v
        }
        func parseFactor() -> Double? {
            if peek() == "+" { s.formIndex(after: &i); return parseFactor() }
            if peek() == "-" { s.formIndex(after: &i); return parseFactor().map { -$0 } }
            let start = i
            var saw = false
            while let c = peek(), c.isNumber || c == "." {
                saw = true
                s.formIndex(after: &i)
            }
            guard saw else { return nil }
            return Double(s[start..<i])
        }
        guard let v = parseExpr(), i == s.endIndex else { return nil }
        return v
    }
}
