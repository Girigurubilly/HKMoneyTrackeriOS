import Foundation

/// Native port of web `trip-link.ts` estimate / proposal / link hash decoding.
/// Tokens are base64url JSON. No network and no webview.

struct TripEstimateLine: Equatable {
    var category: String
    var currency: String
    var amount: Double
}

struct TripEstimate: Equatable {
    var trip: String
    var tripId: String
    var bookId: String
    var start: String
    var end: String
    var count: Int
    var guess: Int
    var lines: [TripEstimateLine]
}

struct TripSpendItem: Equatable {
    var date: String
    var label: String
    var amount: Double
    var currency: String
    var category: String
    var time: String
    var key: String
    var currencyGuess: Bool
}

struct TripSpendProposal: Equatable {
    var trip: String
    var tripId: String
    var bookId: String
    var items: [TripSpendItem]
}

struct TripPlanLink: Equatable {
    var tripId: String
    var bookId: String
    var title: String
}

enum TripLinkKind: String {
    case estimate, proposal, link
}

enum TripLinkParse {
    static let plannerURL = "https://girigurubilly.github.io/TripPlanner/"

    static func isTripHash(_ raw: String) -> Bool {
        hashParam(raw, "estimate") != nil || hashParam(raw, "proposal") != nil || hashParam(raw, "link") != nil
    }

    static func kind(of raw: String) -> TripLinkKind? {
        if hashParam(raw, "estimate") != nil { return .estimate }
        if hashParam(raw, "proposal") != nil { return .proposal }
        if hashParam(raw, "link") != nil { return .link }
        return nil
    }

    static func estimateFromHash(_ raw: String) -> TripEstimate? {
        guard let token = hashParam(raw, "estimate") else { return nil }
        return decodeEstimate(token)
    }

    static func proposalFromHash(_ raw: String) -> TripSpendProposal? {
        guard let token = hashParam(raw, "proposal") else { return nil }
        return decodeProposal(token)
    }

    static func linkFromHash(_ raw: String) -> TripPlanLink? {
        guard let token = hashParam(raw, "link") else { return nil }
        return decodeLink(token)
    }

    /// Accept full URL, `#estimate=…`, `estimate=…`, or bare base64url token with forced kind.
    static func parseURL(_ url: URL) -> (kind: TripLinkKind, estimate: TripEstimate?, proposal: TripSpendProposal?, link: TripPlanLink?)? {
        let hash = url.fragment.map { "#\($0)" } ?? ""
        let query = url.query.map { "?\($0)" } ?? ""
        let blob = hash.isEmpty ? query : hash
        if let e = estimateFromHash(blob) { return (.estimate, e, nil, nil) }
        if let p = proposalFromHash(blob) { return (.proposal, nil, p, nil) }
        if let l = linkFromHash(blob) { return (.link, nil, nil, l) }
        // mymoneytracker://trip?estimate=TOKEN
        if let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems {
            for item in items {
                let name = item.name.lowercased()
                guard let value = item.value, !value.isEmpty else { continue }
                if name == "estimate", let e = decodeEstimate(value) { return (.estimate, e, nil, nil) }
                if name == "proposal", let p = decodeProposal(value) { return (.proposal, nil, p, nil) }
                if name == "link", let l = decodeLink(value) { return (.link, nil, nil, l) }
            }
        }
        return nil
    }

    static func parsePasted(_ text: String) -> (kind: TripLinkKind, estimate: TripEstimate?, proposal: TripSpendProposal?, link: TripPlanLink?)? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: trimmed), let parsed = parseURL(url) { return parsed }
        if trimmed.contains("estimate=") || trimmed.contains("proposal=") || trimmed.contains("link=") || trimmed.hasPrefix("#") {
            if let e = estimateFromHash(trimmed) { return (.estimate, e, nil, nil) }
            if let p = proposalFromHash(trimmed) { return (.proposal, nil, p, nil) }
            if let l = linkFromHash(trimmed) { return (.link, nil, nil, l) }
        }
        if let e = decodeEstimate(trimmed) { return (.estimate, e, nil, nil) }
        if let p = decodeProposal(trimmed) { return (.proposal, nil, p, nil) }
        if let l = decodeLink(trimmed) { return (.link, nil, nil, l) }
        return nil
    }

    static func estimateInHKD(_ estimate: TripEstimate, toHKD: (Double, String) -> Double) -> (total: Double, byCategory: [String: Double], unknown: [String]) {
        var byCategory: [String: Double] = [:]
        var unknown = Set<String>()
        var total = 0.0
        let supported: Set<String> = ["HKD", "USD", "JPY", "CNY", "TWD", "THB", "GBP", "EUR", "AUD", "SGD", "CHF", "MOP", "KRW", "CAD", "NZD", "INR"]
        for line in estimate.lines {
            if !supported.contains(line.currency) {
                unknown.insert(line.currency)
                continue
            }
            let hkd = toHKD(line.amount, line.currency)
            byCategory[line.category, default: 0] += hkd
            total += hkd
        }
        return (total.rounded(), byCategory, Array(unknown).sorted())
    }

    static func plannerURL(for trip: Trip, day: String? = nil, pick: Bool = false) -> URL? {
        var items: [URLQueryItem] = [
            URLQueryItem(name: "money", value: trip.id),
            URLQueryItem(name: "start", value: trip.start),
            URLQueryItem(name: "end", value: trip.end),
            URLQueryItem(name: "name", value: String((trip.nameZh.isEmpty ? trip.name : trip.nameZh).prefix(80))),
            URLQueryItem(name: "dest", value: String(trip.destination.prefix(80))),
        ]
        if !trip.plannerId.isEmpty { items.append(URLQueryItem(name: "book", value: trip.plannerId)) }
        if let day, day.count == 10 { items.append(URLQueryItem(name: "day", value: day)) }
        if pick { items.append(URLQueryItem(name: "pick", value: "1")) }
        var comps = URLComponents(string: plannerURL)
        comps?.queryItems = items
        return comps?.url
    }

    static func decodeEstimate(_ token: String) -> TripEstimate? {
        guard let json = decodeToken(token) as? [String: Any],
              (json["v"] as? NSNumber)?.intValue == 1 || (json["v"] as? Int) == 1,
              let rawLines = json["lines"] as? [[String: Any]] else { return nil }
        var lines: [TripEstimateLine] = []
        for row in rawLines {
            let amount = number(row["amount"])
            let currency = string(row["currency"]).uppercased()
            guard amount > 0, currency.range(of: #"^[A-Z]{3}$"#, options: .regularExpression) != nil else { continue }
            lines.append(TripEstimateLine(category: String(string(row["category"], "other").prefix(24)), currency: currency, amount: amount))
            if lines.count >= 40 { break }
        }
        guard !lines.isEmpty else { return nil }
        return TripEstimate(
            trip: String(string(json["trip"]).prefix(80)),
            tripId: String(string(json["tripId"]).prefix(80)),
            bookId: String(string(json["bookId"]).prefix(80)),
            start: isoDate(json["start"]),
            end: isoDate(json["end"]),
            count: max(0, Int(number(json["count"]).rounded())),
            guess: max(0, Int(number(json["guess"]).rounded())),
            lines: lines
        )
    }

    static func decodeProposal(_ token: String) -> TripSpendProposal? {
        guard let json = decodeToken(token) as? [String: Any],
              (json["v"] as? NSNumber)?.intValue == 1 || (json["v"] as? Int) == 1,
              let rawItems = json["items"] as? [[String: Any]] else { return nil }
        var items: [TripSpendItem] = []
        for row in rawItems {
            let date = string(row["date"])
            let label = String(string(row["label"]).trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
            let amount = number(row["amount"])
            let currency = string(row["currency"], "HKD")
            guard date.count == 10, !label.isEmpty, amount >= 0, amount.isFinite else { continue }
            let timeRaw = string(row["time"])
            let time = (timeRaw.count == 5 && timeRaw.contains(":")) ? timeRaw : ""
            items.append(TripSpendItem(
                date: date, label: label, amount: amount, currency: currency,
                category: String(string(row["category"]).prefix(24)),
                time: time,
                key: cleanItemKey(row["key"]),
                currencyGuess: (row["currencyGuess"] as? Bool) == true
            ))
            if items.count >= 20 { break }
        }
        guard !items.isEmpty else { return nil }
        return TripSpendProposal(
            trip: String(string(json["trip"]).prefix(80)),
            tripId: String(string(json["tripId"]).prefix(80)),
            bookId: String(string(json["bookId"]).prefix(80)),
            items: items
        )
    }

    static func decodeLink(_ token: String) -> TripPlanLink? {
        guard let json = decodeToken(token) as? [String: Any],
              (json["v"] as? NSNumber)?.intValue == 1 || (json["v"] as? Int) == 1 else { return nil }
        let tripId = string(json["tripId"]).trimmingCharacters(in: .whitespacesAndNewlines)
        let bookId = string(json["bookId"]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tripId.isEmpty, !bookId.isEmpty else { return nil }
        return TripPlanLink(tripId: String(tripId.prefix(80)), bookId: String(bookId.prefix(80)), title: String(string(json["title"]).prefix(80)))
    }

    // MARK: - internals

    private static func hashParam(_ hash: String, _ key: String) -> String? {
        var raw = hash
        if raw.hasPrefix("#") || raw.hasPrefix("?") { raw = String(raw.dropFirst()) }
        guard let comps = URLComponents(string: "x://x?\(raw)") else { return nil }
        return comps.queryItems?.first { $0.name == key }?.value
    }

    private static func decodeToken(_ token: String) -> Any? {
        var pad = token.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        let rem = pad.count % 4
        if rem > 0 { pad += String(repeating: "=", count: 4 - rem) }
        guard let data = Data(base64Encoded: pad) else { return nil }
        return try? JSONSerialization.jsonObject(with: data)
    }

    private static func cleanItemKey(_ raw: Any?) -> String {
        let key = string(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        guard key.count >= 3, key.count <= 160, !key.contains(where: { $0.isWhitespace }) else { return "" }
        return String(key.prefix(160))
    }

    private static func isoDate(_ any: Any?) -> String {
        let s = string(any)
        return s.count >= 10 && s[s.index(s.startIndex, offsetBy: 4)] == "-" ? String(s.prefix(10)) : ""
    }

    private static func string(_ any: Any?, _ fallback: String = "") -> String {
        if let s = any as? String { return s }
        if let n = any as? NSNumber { return n.stringValue }
        return fallback
    }
    private static func number(_ any: Any?) -> Double {
        if let n = any as? NSNumber { return n.doubleValue }
        if let s = any as? String, let n = Double(s) { return n }
        return 0
    }
}
