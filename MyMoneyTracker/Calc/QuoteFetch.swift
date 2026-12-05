import Foundation

/// Live holding quotes. Mirrors web `src/lib/quotes.ts` sources (Tencent / Eastmoney / Yahoo)
/// via URLSession — no WKWebView, no GitHub/Pages.
struct QuoteHit: Equatable {
    var price: Double
    var name: String?
    var prevClose: Double?
    var currency: String?
    var pence: Bool
}

enum QuoteFetch {
    private static let londonETFs: Set<String> = [
        "CSPX", "CSP1", "IWDA", "SWDA", "VWRA", "VWRP", "VUAA", "VUSA", "SWRD", "EIMI",
        "CNDX", "EQQQ", "ISF", "IUSA", "VWRL", "VHYL", "IUSN", "AGGU", "IGLN", "IDTL",
    ]

    static func quoteKey(market: String, symbol: String) -> String {
        "\(market.lowercased()):\(HoldingsCalc.normalizeSymbol(market: market, raw: symbol))"
    }

    static func yahooSymbol(market: String, symbol: String) -> String {
        let s = HoldingsCalc.normalizeSymbol(market: market, raw: symbol)
        if market.lowercased() == "hk" { return "\(s).HK" }
        if s.hasSuffix(".L") || s.contains(".") { return s }
        if londonETFs.contains(s) { return "\(s).L" }
        return s
    }

    static func isLondonEtf(_ symbol: String) -> Bool {
        let s = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            .filter { $0.isLetter || $0.isNumber || $0 == "." }
        let base = s.split(separator: ".").first.map(String.init) ?? s
        return s.hasSuffix(".L") || londonETFs.contains(base)
    }

    /// Fetch quotes for holdings; returns map keyed by `quoteKey`.
    static func fetchHoldingQuotes(
        rows: [(market: String, symbol: String)],
        timeout: TimeInterval = 8
    ) async -> [String: QuoteHit] {
        var uniq: [String: (market: String, symbol: String)] = [:]
        for r in rows {
            let sym = HoldingsCalc.normalizeSymbol(market: r.market, raw: r.symbol)
            let key = quoteKey(market: r.market, symbol: sym)
            uniq[key] = (r.market.lowercased(), sym)
        }
        let list = Array(uniq.values)
        var out: [String: QuoteHit] = [:]

        // 1) Tencent qt.gtimg.cn (HK + US common tickers) — same payload as web script tag
        let codes = list.compactMap { tencentCode(market: $0.market, symbol: $0.symbol) }
        if !codes.isEmpty {
            let tencent = await fetchTencent(codes: codes, timeout: timeout)
            for r in list {
                guard let code = tencentCode(market: r.market, symbol: r.symbol),
                      let hit = tencent[code] else { continue }
                out[quoteKey(market: r.market, symbol: r.symbol)] = hit
            }
        }

        // 2) Eastmoney for remaining HK
        let missingHK = list.filter {
            $0.market == "hk" && out[quoteKey(market: $0.market, symbol: $0.symbol)] == nil
        }
        if !missingHK.isEmpty {
            let em = await fetchEastmoneyHK(missingHK, timeout: timeout)
            for (k, v) in em where out[k] == nil { out[k] = v }
        }

        // 3) Yahoo chart for still-missing (and London ETFs)
        let still = list.filter { out[quoteKey(market: $0.market, symbol: $0.symbol)] == nil }
        if !still.isEmpty {
            await withTaskGroup(of: (String, QuoteHit?).self) { group in
                for r in still {
                    group.addTask {
                        let y = yahooSymbol(market: r.market, symbol: r.symbol)
                        let hit = await fetchYahooChart(symbol: y, timeout: timeout)
                        return (quoteKey(market: r.market, symbol: r.symbol), hit)
                    }
                }
                for await (key, hit) in group {
                    if let hit, out[key] == nil { out[key] = hit }
                }
            }
        }
        return out
    }

    // MARK: - Tencent

    private static func tencentCode(market: String, symbol: String) -> String? {
        let s = HoldingsCalc.normalizeSymbol(market: market, raw: symbol)
        let base = s.split(separator: ".").first.map(String.init) ?? s
        if market == "hk" {
            let padded = String(repeating: "0", count: max(0, 5 - s.count)) + s
            return "r_hk\(padded)"
        }
        if isLondonEtf(s) { return "uk\(base)" }
        if s.contains(".") { return nil }
        if s.range(of: "^[A-Z]{1,5}$", options: .regularExpression) != nil { return "us\(s)" }
        return nil
    }

    private static func fetchTencent(codes: [String], timeout: TimeInterval) async -> [String: QuoteHit] {
        let joined = codes.joined(separator: ",")
        guard let url = URL(string: "https://qt.gtimg.cn/q=\(joined)") else { return [:] }
        guard let text = await pull(url, timeout: timeout) else { return [:] }
        var out: [String: QuoteHit] = [:]
        // Response looks like: v_r_hk00700="…";v_usAAPL="…";
        for part in text.split(separator: ";") {
            let chunk = part.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let eq = chunk.firstIndex(of: "=") else { continue }
            let name = String(chunk[..<eq]).replacingOccurrences(of: "var ", with: "")
            guard name.hasPrefix("v_") else { continue }
            let code = String(name.dropFirst(2))
            var payload = String(chunk[chunk.index(after: eq)...])
            if payload.hasPrefix("\"") { payload.removeFirst() }
            if payload.hasSuffix("\"") { payload.removeLast() }
            if let hit = parseTencentPayload(payload) {
                out[code] = hit
            }
        }
        return out
    }

    private static func parseTencentPayload(_ raw: String) -> QuoteHit? {
        let p = raw.split(separator: "~", omittingEmptySubsequences: false).map(String.init)
        guard p.count > 4 else { return nil }
        let name = p[1].trimmingCharacters(in: .whitespacesAndNewlines)
        let price = Double(p[3]) ?? 0
        guard price > 0 else { return nil }
        let prev = Double(p[4]) ?? 0
        return QuoteHit(
            price: price,
            name: (name.isEmpty || name == "0") ? nil : name,
            prevClose: prev > 0 ? prev : nil,
            currency: nil,
            pence: false
        )
    }

    // MARK: - Eastmoney HK

    private static func fetchEastmoneyHK(
        _ rows: [(market: String, symbol: String)],
        timeout: TimeInterval
    ) async -> [String: QuoteHit] {
        let secids = rows.map {
            "116.\(HoldingsCalc.normalizeSymbol(market: "hk", raw: $0.symbol).padLeft(to: 5, with: "0"))"
        }.joined(separator: ",")
        guard let url = URL(string: "https://push2.eastmoney.com/api/qt/ulist.np/get?fltt=2&invt=2&fields=f2,f12,f14,f18&secids=\(secids.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? secids)") else {
            return [:]
        }
        guard let text = await pull(url, timeout: timeout),
              let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let diff = ((json["data"] as? [String: Any])?["diff"] as? [[String: Any]]) else {
            return [:]
        }
        var byCode: [String: QuoteHit] = [:]
        for row in diff {
            let price = (row["f2"] as? NSNumber)?.doubleValue ?? Double("\(row["f2"] ?? "")") ?? 0
            guard price > 0 else { continue }
            let code = "\(row["f12"] ?? "")".uppercased()
            let name = "\(row["f14"] ?? "")"
            let prev = (row["f18"] as? NSNumber)?.doubleValue ?? Double("\(row["f18"] ?? "")") ?? 0
            byCode[code] = QuoteHit(price: price, name: name.isEmpty ? nil : name, prevClose: prev > 0 ? prev : nil, currency: "HKD", pence: false)
        }
        var out: [String: QuoteHit] = [:]
        for r in rows {
            let s = HoldingsCalc.normalizeSymbol(market: "hk", raw: r.symbol)
            let hit = byCode[s] ?? byCode[s.padLeft(to: 5, with: "0")] ?? byCode[String(s.drop(while: { $0 == "0" }))]
            if let hit {
                out[quoteKey(market: "hk", symbol: s)] = hit
            }
        }
        return out
    }

    // MARK: - Yahoo

    private static func fetchYahooChart(symbol: String, timeout: TimeInterval) async -> QuoteHit? {
        let enc = symbol.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? symbol
        let urls = [
            "https://query1.finance.yahoo.com/v8/finance/chart/\(enc)?interval=1d&range=5d",
            "https://query2.finance.yahoo.com/v8/finance/chart/\(enc)?interval=1d&range=5d",
        ]
        for u in urls {
            guard let url = URL(string: u), let text = await pull(url, timeout: timeout) else { continue }
            if let hit = parseYahooChart(text) { return hit }
        }
        return nil
    }

    private static func parseYahooChart(_ text: String) -> QuoteHit? {
        guard let data = text.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let chart = root["chart"] as? [String: Any],
              let result = (chart["result"] as? [[String: Any]])?.first,
              let meta = result["meta"] as? [String: Any] else { return nil }
        let price = (meta["regularMarketPrice"] as? NSNumber)?.doubleValue
            ?? ((result["indicators"] as? [String: Any])
                .flatMap { $0["quote"] as? [[String: Any]] }?
                .first?["close"] as? [Any])
                .flatMap { arr -> Double? in
                    for item in arr.reversed() {
                        if let n = item as? NSNumber, n.doubleValue > 0 { return n.doubleValue }
                        if let d = item as? Double, d > 0 { return d }
                    }
                    return nil
                }
        guard let price, price > 0 else { return nil }
        let prev = (meta["previousClose"] as? NSNumber)?.doubleValue
            ?? (meta["chartPreviousClose"] as? NSNumber)?.doubleValue
        let unit = "\(meta["currency"] ?? "")"
        let pence = unit == "GBp" || unit.uppercased() == "GBX"
        let ccy: String? = {
            let up = unit.uppercased()
            if ["HKD", "USD", "JPY", "CNY", "TWD", "THB", "GBP", "EUR", "AUD", "SGD", "CHF", "MOP", "KRW", "CAD", "NZD", "INR"].contains(up) {
                return up
            }
            if pence { return "GBP" }
            return nil
        }()
        let name = "\(meta["shortName"] ?? "")"
        return QuoteHit(
            price: price,
            name: name.isEmpty ? nil : name,
            prevClose: (prev ?? 0) > 0 ? prev : nil,
            currency: ccy,
            pence: pence
        )
    }

    // MARK: - HTTP

    private static func pull(_ url: URL, timeout: TimeInterval) async -> String? {
        var req = URLRequest(url: url, timeoutInterval: timeout)
        req.setValue("Mozilla/5.0 (compatible; MoneyTracker/1.0)", forHTTPHeaderField: "User-Agent")
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { return nil }
            // Tencent often returns GBK; try UTF-8 then lossy
            if let s = String(data: data, encoding: .utf8) { return s }
            return String(data: data, encoding: .isoLatin1)
        } catch {
            return nil
        }
    }
}

private extension String {
    func padLeft(to length: Int, with pad: Character) -> String {
        if count >= length { return self }
        return String(repeating: String(pad), count: length - count) + self
    }
}
