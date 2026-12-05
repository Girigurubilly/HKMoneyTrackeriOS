import Foundation

/// Port of web `src/lib/calc/marathon.ts` — SCB Marathon promo bands + Actual/365 interest.
struct MarathonTier: Equatable, Identifiable {
    var id: String
    var from: String
    var to: String
    /// Annual rate in percent (2.8 means 2.8%).
    var rate: Double
}

struct MarathonTierInterest: Equatable {
    var id: String
    var days: Int
    var interest: Double
}

struct MarathonInterestResult: Equatable {
    var total: Double
    var rows: [MarathonTierInterest]
    var overlap: Bool
}

enum MarathonCalc {
    /// Published SCB marathon bands — seed only; every date and rate stays editable.
    private static let scbBands: [(from: String, to: String, hkd: Double, usd: Double)] = [
        ("2026-10-02", "2026-11-30", 2.8, 3.3),
        ("2026-12-01", "2027-01-03", 3.0, 3.5),
        ("2027-01-04", "2027-02-01", 3.2, 3.6),
    ]

    static func scbMarathonTiers(currency: String) -> [MarathonTier] {
        let usd = currency.uppercased() == "USD"
        return scbBands.enumerated().map { i, row in
            MarathonTier(id: "tier-\(i + 1)", from: row.from, to: row.to, rate: usd ? row.usd : row.hkd)
        }
    }

    static func inclusiveDays(_ from: String, _ to: String) -> Int {
        guard from.count == 10, to.count == 10 else { return 0 }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withFullDate, .withDashSeparatorInDate]
        f.timeZone = TimeZone(secondsFromGMT: 0)
        guard let a = f.date(from: from), let b = f.date(from: to), b >= a else { return 0 }
        return Int(round(b.timeIntervalSince(a) / 86_400)) + 1
    }

    static func tiersOverlap(_ tiers: [MarathonTier]) -> Bool {
        struct Span {
            var from: String
            var to: String
        }
        var spans: [Span] = []
        for t in tiers {
            guard !t.from.isEmpty, !t.to.isEmpty, t.to >= t.from else { continue }
            spans.append(Span(from: t.from, to: t.to))
        }
        spans.sort { a, b in
            if a.from != b.from { return a.from < b.from }
            return a.to < b.to
        }
        guard spans.count >= 2 else { return false }
        for i in 1..<spans.count {
            if spans[i].from <= spans[i - 1].to { return true }
        }
        return false
    }

    static func roundMoney(_ n: Double) -> Double {
        (n * 100).rounded() / 100
    }

    /// Actual/365 on the stated balance. Each tier is inclusive.
    static func marathonInterest(amount: Double, tiers: [MarathonTier]) -> MarathonInterestResult {
        let rows = tiers.map { t -> MarathonTierInterest in
            let days = inclusiveDays(t.from, t.to)
            let interest = days > 0 && amount > 0 && t.rate > 0
                ? roundMoney(amount * (t.rate / 100) * (Double(days) / 365))
                : 0
            return MarathonTierInterest(id: t.id, days: days, interest: interest)
        }
        return MarathonInterestResult(
            total: roundMoney(rows.reduce(0) { $0 + $1.interest }),
            rows: rows,
            overlap: tiersOverlap(tiers)
        )
    }
}
