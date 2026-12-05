import Foundation

/// Time-deposit interest attributed to the maturity month — web `getMonthlyDepositInterest`.
enum DepositInterestCalc {
    static func yearMonthKey(_ year: Int, _ month0: Int) -> String {
        String(format: "%04d-%02d", year, month0 + 1)
    }

    static func monthlyDepositInterest(
        deposits: [[String: Any]],
        year: Int,
        month0: Int,
        toHKD: (Double, String) -> Double
    ) -> Double {
        let key = yearMonthKey(year, month0)
        var total = 0.0
        for ts in deposits {
            let end = string(ts["endDate"])
            guard end.hasPrefix(key) else { continue }
            total += toHKD(number(ts["interest"]), string(ts["currency"], "HKD"))
        }
        return total
    }

    static func string(_ value: Any?, _ fallback: String = "") -> String {
        if let s = value as? String { return s }
        if let n = value as? NSNumber { return n.stringValue }
        return fallback
    }
    static func number(_ value: Any?) -> Double {
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String { return Double(s) ?? 0 }
        return 0
    }
}

struct DepositSummary: Equatable {
    var depHKD: Double
    var intHKD: Double
    var realizedHKD: Double
    var unrealizedThisYearHKD: Double
    var unrealizedAfterYearHKD: Double
}

struct DepositBriefRow: Equatable, Identifiable {
    var id: String
    var status: String // active | matured
    var bank: String
    var currency: String
    var principal: Double
    var rate: Double
    var start: String
    var end: String
    var daysLeft: Int?
    var interest: Double
    var principalHkd: Double
    var interestHkd: Double
    var annualRate: Double?
}

struct DepositBrief: Equatable {
    var asOf: String
    var rows: [DepositBriefRow]
    var activeCount: Int
    var maturedCount: Int
    var activePrincipalHkd: Double
    var interestToEarnHkd: Double
    var realizedInterestHkd: Double
    var unrealizedThisYearHkd: Double
    var unrealizedAfterYearHkd: Double
    var weightedRate: Double?
    var nextMaturity: String
}

extension DepositInterestCalc {
    
    /// Deposits whose principal is not already covered by a linked account balance (web `depositsOutsideBalances`).
    static func depositsOutsideBalances(
        deposits: [[String: Any]],
        accounts: [Account],
        today: String,
        toHKD: (Double, String) -> Double
    ) -> [[String: Any]] {
        let active = deposits.filter { row in
            let amount = number(row["amount"])
            let end = string(row["endDate"])
            return amount > 0 && (end.isEmpty || end >= today)
        }
        var cover: [String: Double] = [:]
        for a in accounts {
            if a.hidden || a.currency == "MILES" { continue }
            cover[a.id, default: 0] += max(0, toHKD(a.balance, a.currency))
        }
        var extra: [[String: Any]] = []
        let sorted = active.sorted { toHKD(number($0["amount"]), string($0["currency"], "HKD")) < toHKD(number($1["amount"]), string($1["currency"], "HKD")) }
        for d in sorted {
            let hkd = max(0, toHKD(number(d["amount"]), string(d["currency"], "HKD")))
            let accountId = string(d["accountId"])
            if !accountId.isEmpty, let left = cover[accountId], left + 0.5 >= hkd {
                cover[accountId] = left - hkd
            } else {
                extra.append(d)
            }
        }
        return extra
    }

    static func outsideDepositHkd(
        deposits: [[String: Any]],
        accounts: [Account],
        today: String,
        toHKD: (Double, String) -> Double
    ) -> Double {
        depositsOutsideBalances(deposits: deposits, accounts: accounts, today: today, toHKD: toHKD).reduce(0) { sum, row in
            sum + max(0, toHKD(number(row["amount"]), string(row["currency"], "HKD")))
        }
    }

    static func summarize(deposits: [[String: Any]], today: String, toHKD: (Double, String) -> Double) -> DepositSummary {
        let year = String(today.prefix(4))
        var dep = 0.0, intAll = 0.0, realized = 0.0, unrealThis = 0.0, unrealAfter = 0.0
        for r in deposits {
            let amt = toHKD(number(r["amount"]), string(r["currency"], "HKD"))
            let interest = toHKD(number(r["interest"]), string(r["currency"], "HKD"))
            let end = string(r["endDate"], string(r["end"]))
            let isRealized = !end.isEmpty && end <= today
            intAll += interest
            if isRealized { realized += interest }
            else {
                dep += amt
                if end.prefix(4) == year[...] { unrealThis += interest }
                else { unrealAfter += interest }
            }
        }
        return DepositSummary(depHKD: dep, intHKD: intAll, realizedHKD: realized, unrealizedThisYearHKD: unrealThis, unrealizedAfterYearHKD: unrealAfter)
    }

    static func buildBrief(deposits: [[String: Any]], today: String, toHKD: (Double, String) -> Double) -> DepositBrief {
        let summary = summarize(deposits: deposits, today: today, toHKD: toHKD)
        var rows: [DepositBriefRow] = []
        var weightSum = 0.0
        var rateWeight = 0.0
        var next = ""
        for (i, r) in deposits.enumerated() {
            let end = string(r["endDate"], string(r["end"]))
            let start = string(r["startDate"], string(r["start"]))
            let ccy = string(r["currency"], "HKD")
            let principal = number(r["amount"])
            let interest = number(r["interest"])
            let rate = number(r["rate"])
            let matured = !end.isEmpty && end <= today
            let daysLeft: Int? = {
                guard !end.isEmpty, end > today else { return matured ? 0 : nil }
                return dayDiff(today, end)
            }()
            let annual: Double? = {
                if let days = dayDiff(start, end), days > 0, principal > 0, interest > 0 {
                    return (interest / principal) * (365 / Double(days)) * 100
                }
                return rate > 0 ? (rate > 1 ? rate : rate * 100) : nil
            }()
            let ph = toHKD(principal, ccy)
            let ih = toHKD(interest, ccy)
            if !matured, let a = annual {
                weightSum += ph
                rateWeight += ph * a
            }
            if !matured, !end.isEmpty, (next.isEmpty || end < next) { next = end }
            rows.append(DepositBriefRow(
                id: string(r["id"], "dep-\(i)"),
                status: matured ? "matured" : "active",
                bank: string(r["bank"], string(r["name"])),
                currency: ccy,
                principal: principal,
                rate: rate,
                start: start,
                end: end,
                daysLeft: daysLeft,
                interest: interest,
                principalHkd: ph,
                interestHkd: ih,
                annualRate: annual
            ))
        }
        rows.sort { ($0.end.isEmpty ? "9999" : $0.end) < ($1.end.isEmpty ? "9999" : $1.end) }
        return DepositBrief(
            asOf: today,
            rows: rows,
            activeCount: rows.filter { $0.status == "active" }.count,
            maturedCount: rows.filter { $0.status == "matured" }.count,
            activePrincipalHkd: summary.depHKD,
            interestToEarnHkd: summary.unrealizedThisYearHKD + summary.unrealizedAfterYearHKD,
            realizedInterestHkd: summary.realizedHKD,
            unrealizedThisYearHkd: summary.unrealizedThisYearHKD,
            unrealizedAfterYearHkd: summary.unrealizedAfterYearHKD,
            weightedRate: weightSum > 0 ? rateWeight / weightSum : nil,
            nextMaturity: next
        )
    }

    private static func dayDiff(_ from: String, _ to: String) -> Int? {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(secondsFromGMT: 0); f.dateFormat = "yyyy-MM-dd"
        guard let a = f.date(from: String(from.prefix(10))), let b = f.date(from: String(to.prefix(10))) else { return nil }
        return Int((b.timeIntervalSince(a) / 86_400).rounded())
    }

}
