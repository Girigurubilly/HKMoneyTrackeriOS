import Foundation

struct HoldingRow: Equatable, Identifiable {
    var id: String
    var symbol: String
    var name: String
    var market: String
    var quantity: Double
    var currency: String
    var lastPrice: Double
    var avgCost: Double
    var accountId: String
    var lastPriceAt: String

    var marketValue: Double { quantity * lastPrice }
    var costBasis: Double { avgCost > 0 ? quantity * avgCost : 0 }
    var gain: Double { avgCost > 0 ? marketValue - costBasis : 0 }
    var gainPct: Double? {
        guard costBasis > 0 else { return nil }
        return gain / costBasis
    }
    var title: String {
        if market.lowercased() == "us" { return symbol.isEmpty ? name : symbol }
        if !name.isEmpty, name != symbol { return name }
        return symbol
    }
}

enum HoldingsCalc {
    static func parse(_ raw: [[String: Any]]) -> [HoldingRow] {
        raw.compactMap { dict -> HoldingRow? in
            let id = str(dict["id"])
            let symbol = str(dict["symbol"]).uppercased()
            guard !id.isEmpty || !symbol.isEmpty else { return nil }
            return HoldingRow(
                id: id.isEmpty ? symbol : id,
                symbol: symbol,
                name: str(dict["name"]),
                market: str(dict["market"], "hk").lowercased(),
                quantity: num(dict["quantity"]),
                currency: str(dict["currency"], "HKD"),
                lastPrice: num(dict["lastPrice"]),
                avgCost: num(dict["avgCost"]),
                accountId: str(dict["accountId"]),
                lastPriceAt: str(dict["lastPriceAt"])
            )
        }
        .sorted { $0.symbol.localizedStandardCompare($1.symbol) == .orderedAscending }
    }

    static func totalMarketValue(_ rows: [HoldingRow], toHKD: (Double, String) -> Double) -> Double {
        rows.reduce(0) { $0 + toHKD($1.marketValue, $1.currency) }
    }

    static func totalGain(_ rows: [HoldingRow], toHKD: (Double, String) -> Double) -> Double {
        rows.reduce(0) { $0 + toHKD($1.gain, $1.currency) }
    }

    /// Normalize HK numeric tickers to 4 digits; strip common exchange prefixes.
    static func normalizeSymbol(market: String, raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        for prefix in ["SEHK:", "HKEX:", "NYSE:", "NASDAQ:", "AMEX:", "LSE:", "LON:"] {
            if s.hasPrefix(prefix) { s = String(s.dropFirst(prefix.count)) }
        }
        s = s.replacingOccurrences(of: ".HK", with: "")
            .replacingOccurrences(of: ".HKG", with: "")
            .replacingOccurrences(of: ":HK", with: "")
            .replacingOccurrences(of: ".US", with: "")
        if market.lowercased() == "hk" {
            let digits = s.filter(\.isNumber)
            let trimmed = String(digits.drop(while: { $0 == "0" }))
            let core = trimmed.isEmpty ? "0" : trimmed
            return String(repeating: "0", count: max(0, 4 - core.count)) + core
        }
        if s.hasSuffix(".L") { return s }
        return s.filter { $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" }
    }

    private static func str(_ any: Any?, _ fallback: String = "") -> String {
        if let s = any as? String { return s }
        if let n = any as? NSNumber { return n.stringValue }
        return fallback
    }
    private static func num(_ any: Any?) -> Double {
        if let n = any as? Double { return n }
        if let n = any as? Int { return Double(n) }
        if let n = any as? NSNumber { return n.doubleValue }
        if let s = any as? String { return Double(s.replacingOccurrences(of: ",", with: "")) ?? 0 }
        return 0
    }
}
