import Foundation

struct AddLinkDraft: Equatable {
    var type: String // expense | income
    var amountText: String
    var amount: Double?
    var merchant: String
    var cardHint: String
    var note: String
    var currency: String?
    var date: String?
}

enum AddLinkParse {
    static let keys = ["add", "amount", "merchant", "payee", "card", "note", "currency", "date"]

    static func sanitize(_ raw: String?, maxLen: Int = 120) -> String {
        guard let raw else { return "" }
        return raw
            .replacingOccurrences(of: #"[\u{0000}-\u{0008}\u{000B}\u{000C}\u{000E}-\u{001F}\u{007F}]"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"[\t\n\r\f\v]+"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .prefix(maxLen)
            .description
    }

    static func parseAmount(_ raw: String?) -> Double? {
        guard var s = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else { return nil }
        // fullwidth digits
        s = s.map { ch -> Character in
            if ch >= "０" && ch <= "９" {
                return Character(UnicodeScalar(ch.unicodeScalars.first!.value - 0xFF10 + 48)!)
            }
            return ch
        }.map(String.init).joined()
        let prefixes = ["HKD", "USD", "JPY", "CNY", "EUR", "GBP", "AUD", "SGD", "CAD", "CHF", "MOP", "KRW", "TWD", "THB"]
        for p in prefixes {
            if s.uppercased().hasPrefix(p) {
                s = String(s.dropFirst(p.count)).trimmingCharacters(in: .whitespaces)
                break
            }
        }
        s = s.replacingOccurrences(of: "HK$", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: " ", with: "")
        guard let _ = s.range(of: #"^-?\d+(\.\d+)?$"#, options: .regularExpression) else { return nil }
        guard let n = Double(s), n >= 0, n.isFinite else { return nil }
        return (n * 10000).rounded() / 10000
    }

    static func parse(url: URL) -> AddLinkDraft? {
        parse(queryItems: URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
    }

    static func parse(query: String) -> AddLinkDraft? {
        var q = query
        if q.hasPrefix("?") { q.removeFirst() }
        let items = q.split(separator: "&").compactMap { pair -> URLQueryItem? in
            let bits = pair.split(separator: "=", maxSplits: 1).map(String.init)
            guard let name = bits.first else { return nil }
            let value = bits.count > 1 ? bits[1].removingPercentEncoding ?? bits[1] : ""
            return URLQueryItem(name: name, value: value)
        }
        return parse(queryItems: items)
    }

    static func parse(queryItems: [URLQueryItem]?) -> AddLinkDraft? {
        guard let queryItems else { return nil }
        var map: [String: String] = [:]
        for item in queryItems {
            map[item.name.lowercased()] = item.value ?? ""
        }
        let add = (map["add"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let type: String?
        if add == "expense" || add == "1" || add == "true" { type = "expense" }
        else if add == "income" { type = "income" }
        else { type = nil }
        guard let type else { return nil }
        let amount = parseAmount(map["amount"])
        let merchant = sanitize(map["merchant"] ?? map["payee"])
        let card = sanitize(map["card"])
        let note = sanitize(map["note"])
        let currencyRaw = sanitize(map["currency"], maxLen: 8).uppercased()
        let currency = ["HKD","USD","JPY","CNY","TWD","THB","GBP","EUR","AUD","SGD","CAD","CHF","MOP","KRW"].contains(currencyRaw) ? currencyRaw : nil
        let dateRaw = sanitize(map["date"], maxLen: 32)
        let date = dateRaw.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil ? dateRaw : nil
        if amount == nil && merchant.isEmpty && card.isEmpty && note.isEmpty { return nil }
        let amountText: String
        if let amount {
            amountText = amount.rounded() == amount ? String(Int(amount)) : String(amount)
        } else {
            amountText = ""
        }
        return AddLinkDraft(type: type, amountText: amountText, amount: amount, merchant: merchant, cardHint: card, note: note, currency: currency, date: date)
    }

    static func matchAccount(cardHint: String, accounts: [(id: String, name: String, nameZh: String, type: String, institution: String)]) -> String? {
        let hint = sanitize(cardHint, maxLen: 160)
        guard !hint.isEmpty else { return nil }
        let h = hint.lowercased()
        let last4 = hint.range(of: #"\*(\d{4})"#, options: .regularExpression).map { String(hint[$0]).filter(\.isNumber) }
            ?? hint.range(of: #"(?:^|\D)(\d{4})\s*$"#, options: .regularExpression).map { String(hint[$0]).filter(\.isNumber) }
        struct Score { let id: String; let score: Int }
        var scored: [Score] = []
        for a in accounts {
            let n = "\(a.name) \(a.nameZh) \(a.institution)".lowercased()
            var score = 0
            let compactH = h.replacingOccurrences(of: " ", with: "")
            let compactN = n.replacingOccurrences(of: " ", with: "")
            if !compactN.isEmpty && (compactH == compactN || compactH.contains(compactN) || compactN.contains(compactH)) { score += 5 }
            if !a.name.isEmpty && h == a.name.lowercased() { score += 5 }
            if !a.nameZh.isEmpty && h == a.nameZh.lowercased() { score += 5 }
            if matches(h, #"(hsbc|滙豐)"#) && matches(n, #"(hsbc|滙豐)"#) { score += 3 }
            if matches(h, #"(hang seng|恒生)"#) && matches(n, #"(hang seng|恒生)"#) { score += 3 }
            if matches(h, #"(standard chartered|渣打)"#) && matches(n, #"(渣打|standard)"#) { score += 3 }
            if matches(h, #"(國泰|cathay)"#) && matches(n, #"(國泰|cathay)"#) { score += 4 }
            if matches(h, #"(萬事達|mastercard)"#) && matches(n, #"(萬事達|master)"#) { score += 2 }
            if matches(h, #"(boc|中銀|bank of china)"#) && matches(n, #"(中銀|boc)"#) { score += 3 }
            if matches(h, #"visa"#) && matches(n, #"visa"#) { score += 1 }
            if matches(h, #"(credit|信用卡)"#) && (a.type == "credit" || matches(n, #"(credit|信用卡)"#)) { score += 1 }
            if let last4, !last4.isEmpty, n.contains(last4) || a.name.contains(last4) { score += 3 }
            scored.append(Score(id: a.id, score: score))
        }
        scored.sort { $0.score > $1.score }
        guard let best = scored.first, best.score >= 3 else { return nil }
        if scored.count > 1, scored[1].score == best.score { return nil }
        return best.id
    }

    static func payee(draft: AddLinkDraft, accountMatched: Bool) -> String {
        var parts: [String] = []
        if !draft.merchant.isEmpty { parts.append(draft.merchant) }
        if !draft.cardHint.isEmpty && !accountMatched { parts.append(draft.cardHint) }
        if !draft.note.isEmpty { parts.append(draft.note) }
        return sanitize(parts.joined(separator: " · "), maxLen: 160)
    }

    private static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }
}
