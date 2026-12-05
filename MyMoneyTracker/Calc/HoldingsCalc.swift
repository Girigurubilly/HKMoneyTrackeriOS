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

struct ParsedHolding: Equatable {
    var symbol: String
    var name: String
    var market: String
    var source: String
    var quantity: Double
    var currency: String
    var lastPrice: Double
    var avgCost: Double
}

extension HoldingsCalc {
    static func parseHoldingsFile(_ text: String) -> (source: String, rows: [ParsedHolding]) {
        let source = detectSource(text)
        let table = parseCSV(text)
        guard !table.isEmpty else { return (source, []) }
        var headerIdx = table.firstIndex { findCol($0, Self.symbolKeys) >= 0 && findCol($0, Self.qtyKeys) >= 0 }
        if headerIdx == nil { headerIdx = table.firstIndex { findCol($0, Self.symbolKeys) >= 0 } }
        guard let headerIdx else { return (source, []) }
        let header = table[headerIdx]
        let iSym = findCol(header, Self.symbolKeys)
        let iQty = findCol(header, Self.qtyKeys)
        let iPrice = findCol(header, Self.priceKeys)
        let iName = findCol(header, Self.nameKeys)
        let iCcy = findCol(header, Self.ccyKeys)
        let iVal = findCol(header, Self.valueKeys)
        var rows: [ParsedHolding] = []
        let skip = Set(["", "CASH", "USD", "HKD", "CNH", "CNY", "EUR", "GBP", "JPY", "TOTAL", "SYMBOL"])
        for r in table.dropFirst(headerIdx + 1) {
            if r.contains(where: { ["header", "total", "datadiscriminator", "subtotal"].contains(norm($0)) }) { continue }
            let rawSym = (iSym >= 0 && iSym < r.count ? r[iSym] : "").trimmingCharacters(in: .whitespacesAndNewlines)
            if rawSym.isEmpty || skip.contains(rawSym.uppercased()) { continue }
            if rawSym.range(of: #"^(open positions|asset category|financial)"#, options: [.regularExpression, .caseInsensitive]) != nil { continue }
            let ccyHint = iCcy >= 0 && iCcy < r.count ? r[iCcy] : ""
            var market = detectMarket(rawSym, currency: ccyHint)
            var currency = asCurrency(ccyHint, market: market)
            let upper = rawSym.uppercased()
            let symbol: String
            if market == "us", currency == "GBP" || upper.hasSuffix(".L") || upper.hasPrefix("LSE:") || upper.hasPrefix("LON:") {
                symbol = londonSymbol(rawSym)
                market = "us"
                if currency == "HKD" { currency = "GBP" }
            } else {
                symbol = normalizeSymbol(market: market, raw: rawSym)
            }
            guard !symbol.isEmpty else { continue }
            let quantity = parseNum(iQty >= 0 && iQty < r.count ? r[iQty] : "0")
            guard quantity != 0 else { continue }
            var lastPrice = parseNum(iPrice >= 0 && iPrice < r.count ? r[iPrice] : "0")
            let value = parseNum(iVal >= 0 && iVal < r.count ? r[iVal] : "0")
            if lastPrice == 0, value != 0, quantity != 0 { lastPrice = value / quantity }
            let name = (iName >= 0 && iName < r.count ? r[iName] : "").trimmingCharacters(in: .whitespacesAndNewlines)
            rows.append(ParsedHolding(
                symbol: symbol,
                name: name.isEmpty ? symbol : name,
                market: market,
                source: source,
                quantity: quantity,
                currency: currency,
                lastPrice: lastPrice,
                avgCost: 0
            ))
        }
        return (source, rows)
    }

    private static let symbolKeys = ["symbol", "ticker", "代號", "股票代號", "code", "stock code", "underlying", "stock"]
    private static let qtyKeys = ["quantity", "qty", "position", "shares", "股數", "持倉", "持倉數量", "數量", "持有"]
    private static let priceKeys = ["mark price", "price", "last", "last price", "現價", "收市價", "市價", "最新價", "close"]
    private static let nameKeys = ["description", "name", "名稱", "股票名稱", "financial instrument", "listing"]
    private static let ccyKeys = ["currency", "currencyprimary", "貨幣", "ccy"]
    private static let valueKeys = ["position value", "market value", "市值", "value"]

    private static func detectSource(_ text: String) -> String {
        let t = text.lowercased()
        if t.contains("open positions") || t.contains("asset category") || t.contains("interactive brokers") || t.contains("conid") || t.contains("datadiscriminator") { return "ibkr" }
        if t.contains("aastocks") || t.contains("代號") || t.contains("持倉數量") { return "aastocks" }
        return "manual"
    }

    private static func detectMarket(_ symbol: String, currency: String) -> String {
        let s = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let core = s.replacingOccurrences(of: ".HK", with: "").replacingOccurrences(of: ".HKG", with: "").replacingOccurrences(of: ":HK", with: "")
        if core.unicodeScalars.allSatisfy({ CharacterSet.decimalDigits.contains($0) }) && !core.isEmpty { return "hk" }
        if currency.uppercased() == "HKD", let first = s.first, first.isNumber { return "hk" }
        return "us"
    }

    private static func londonSymbol(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        for p in ["LSE:", "LON:", "XLON:", "LSEETF:", "LSE/", "LON/", "XLON/"] {
            if s.hasPrefix(p) { s = String(s.dropFirst(p.count)) }
        }
        s = s.filter { $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" }
        let base = s.split(separator: ".").first.map(String.init) ?? s
        return base.isEmpty ? s : "\(base).L"
    }

    private static func asCurrency(_ raw: String, market: String) -> String {
        let u = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if u == "GBX" { return "GBP" }
        let ok = ["USD", "HKD", "CNY", "EUR", "GBP", "JPY", "AUD", "CAD", "SGD", "TWD", "CHF", "MOP", "KRW", "NZD", "INR", "THB"]
        if ok.contains(u) { return u }
        return market == "hk" ? "HKD" : "USD"
    }

    private static func parseCSV(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var cell = ""
        var quoted = false
        let src = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        var i = src.startIndex
        while i < src.endIndex {
            let ch = src[i]
            if quoted {
                if ch == "\"" {
                    let next = src.index(after: i)
                    if next < src.endIndex, src[next] == "\"" {
                        cell.append("\"")
                        i = next
                    } else { quoted = false }
                } else { cell.append(ch) }
            } else if ch == "\"" {
                quoted = true
            } else if ch == "," || ch == "\t" || ch == ";" {
                row.append(cell.trimmingCharacters(in: .whitespacesAndNewlines)); cell = ""
            } else if ch == "\n" {
                row.append(cell.trimmingCharacters(in: .whitespacesAndNewlines)); cell = ""
                if row.contains(where: { !$0.isEmpty }) { rows.append(row) }
                row = []
            } else {
                cell.append(ch)
            }
            i = src.index(after: i)
        }
        row.append(cell.trimmingCharacters(in: .whitespacesAndNewlines))
        if row.contains(where: { !$0.isEmpty }) { rows.append(row) }
        return rows
    }

    private static func findCol(_ header: [String], _ aliases: [String]) -> Int {
        let h = header.map(norm)
        for a in aliases {
            if let i = h.firstIndex(where: { $0 == a || $0.contains(a) }) { return i }
        }
        return -1
    }

    private static func norm(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
    }

    private static func parseNum(_ raw: String?) -> Double {
        guard let raw else { return 0 }
        let cleaned = raw.replacingOccurrences(of: ",", with: "").replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "%", with: "")
        return Double(cleaned) ?? 0
    }
}
