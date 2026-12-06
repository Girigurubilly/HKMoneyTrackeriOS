import Foundation

/// Port of web `src/lib/calc/fx.ts` live FX pull (Frankfurter + open.er-api).
struct FxRateRow: Equatable {
    var currency: String
    var perHkd: Double
    var asOf: String
    var source: String
}

enum FxFetch {
    /// Same set as web `CURRENCIES` (excl. HKD which is the base).
    static let supported: Set<String> = [
        "HKD", "USD", "JPY", "CNY", "TWD", "THB", "GBP", "EUR",
        "AUD", "SGD", "CHF", "MOP", "KRW", "CAD", "NZD", "INR",
    ]

    enum FetchError: Error {
        case empty
    }

    /// Prefer Frankfurter on overlap; keep ER-API for TWD/MOP and other gaps.
    static func fetchLiveFx(current: [FxRateRow], timeout: TimeInterval = 10) async throws -> [FxRateRow] {
        async let frank = pullFrankfurter(timeout: timeout)
        async let er = pullErApi(timeout: timeout)
        let frankRows = await frank
        let erRows = await er
        let pulled = mergeRates(erRows, frankRows).filter { supported.contains($0.currency) && $0.currency != "HKD" }
        if pulled.isEmpty { throw FetchError.empty }
        let kept = current.filter { supported.contains($0.currency) && $0.currency != "HKD" }
        return mergeRates(kept, pulled)
    }

    static func parseFrankfurter(_ data: [String: Any]) -> [FxRateRow] {
        let rates = data["rates"] as? [String: Any] ?? [:]
        let asOf = (data["date"] as? String) ?? isoDay()
        return parseHkdBaseRates(rates, asOf: asOf, source: "frankfurter.dev")
    }

    static func parseErApi(_ data: [String: Any]) -> [FxRateRow] {
        let rates = data["rates"] as? [String: Any] ?? [:]
        let asOf: String = {
            if let d = data["date"] as? String, !d.isEmpty { return d }
            if let utc = data["time_last_update_utc"] as? String,
               let parsed = parseUtcDate(utc) {
                return parsed
            }
            return isoDay()
        }()
        return parseHkdBaseRates(rates, asOf: asOf, source: "open.er-api.com")
    }

    /// EUR-cross payload (rates relative to EUR including HKD) — kept for parity with web.
    static func parseEurCross(_ data: [String: Any]) -> [FxRateRow] {
        let rates = data["rates"] as? [String: Any] ?? [:]
        let asOf = (data["date"] as? String) ?? isoDay()
        guard let hkd = double(rates["HKD"]), hkd > 0 else { return [] }
        var out: [FxRateRow] = []
        for (currency, raw) in rates {
            if currency == "HKD" { continue }
            guard let eur = double(raw), eur > 0 else { continue }
            out.append(FxRateRow(currency: currency, perHkd: hkd / eur, asOf: asOf, source: "frankfurter.dev"))
        }
        return out
    }

    static func mergeRates(_ prev: [FxRateRow], _ next: [FxRateRow]) -> [FxRateRow] {
        var map: [String: FxRateRow] = [:]
        for r in prev { map[r.currency] = r }
        for r in next { map[r.currency] = r }
        return Array(map.values)
    }

    // MARK: - Private

    private static func parseHkdBaseRates(_ rates: [String: Any], asOf: String, source: String) -> [FxRateRow] {
        var out: [FxRateRow] = []
        for (currency, raw) in rates {
            if currency == "HKD" { continue }
            guard let perUnit = double(raw), perUnit > 0 else { continue }
            out.append(FxRateRow(currency: currency, perHkd: 1 / perUnit, asOf: asOf, source: source))
        }
        return out
    }

    private static func pullFrankfurter(timeout: TimeInterval) async -> [FxRateRow] {
        guard let url = URL(string: "https://api.frankfurter.dev/v1/latest?from=HKD"),
              let json = await pullJson(url, timeout: timeout) else { return [] }
        return parseFrankfurter(json)
    }

    private static func pullErApi(timeout: TimeInterval) async -> [FxRateRow] {
        guard let url = URL(string: "https://open.er-api.com/v6/latest/HKD"),
              let json = await pullJson(url, timeout: timeout) else { return [] }
        return parseErApi(json)
    }

    private static func pullJson(_ url: URL, timeout: TimeInterval) async -> [String: Any]? {
        var req = URLRequest(url: url, timeoutInterval: timeout)
        req.setValue("Mozilla/5.0 (compatible; MoneyTracker/1.0)", forHTTPHeaderField: "User-Agent")
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { return nil }
            return try JSONSerialization.jsonObject(with: data) as? [String: Any]
        } catch {
            return nil
        }
    }

    private static func double(_ value: Any?) -> Double? {
        if let n = value as? NSNumber { return n.doubleValue }
        if let d = value as? Double { return d }
        if let s = value as? String { return Double(s) }
        return nil
    }

    private static func isoDay(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    private static func parseUtcDate(_ raw: String) -> String? {
        // e.g. "Thu, 04 Dec 2025 00:00:01 +0000"
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"
        if let d = f.date(from: raw) { return isoDay(d) }
        return nil
    }
}
