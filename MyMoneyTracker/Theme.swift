import SwiftUI

enum Ink {
    static let background = Color(red: 0.949, green: 0.949, blue: 0.969)
    static let elevated = Color.white
    static let foreground = Color(red: 0.110, green: 0.110, blue: 0.118)
    static let muted = Color(red: 0.557, green: 0.557, blue: 0.576)
    static let faint = Color(red: 0.682, green: 0.682, blue: 0.698)
    static let line = Color(red: 0.898, green: 0.898, blue: 0.918)
    static let accent = Color(red: 0.000, green: 0.478, blue: 1.000)
    static let accentSoft = Color(red: 0.910, green: 0.945, blue: 1.000)
    static let income = Color(red: 0.141, green: 0.541, blue: 0.239)
    static let expense = Color(red: 0.843, green: 0.000, blue: 0.082)
    static let watch = Color(red: 0.788, green: 0.204, blue: 0.000)
    static let ring = Color(red: 0.898, green: 0.898, blue: 0.918)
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
