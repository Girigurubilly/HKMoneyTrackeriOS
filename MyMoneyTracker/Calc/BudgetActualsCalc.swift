import Foundation

/// Month-total budget card maths — port of web `budgetActuals` / `monthStats` (simplified).
struct MonthBudgetActuals: Equatable {
    var spent: Double
    var reserved: Double
    var reservedAdhoc: Double
    var realized: Double
    var projected: Double
    var projectedRemain: Double
    var avgDaily: Double
    var dailyAllowed: Double
    var daysRemaining: Int
    var remaining: Double
    var expected: Double
    var remainingDisc: Double
    var dueNotPosted: Double

    var hold: Double { reserved + reservedAdhoc }
}

enum BudgetActualsCalc {
    static let monthTotalId = "b-month-total"

    static func asOf(month: String, today: String) -> String {
        if today.hasPrefix(month) { return today }
        if today < month + "-01" { return month + "-01" }
        return monthEnd(month)
    }

    static func monthEnd(_ month: String) -> String {
        "\(month)-\(String(format: "%02d", RegularsCalc.daysInMonth(month)))"
    }

    static func monthTotal(
        month: String,
        today: String,
        cap: Double,
        spent: Double,
        recurring: [[String: Any]],
        adhoc: [[String: Any]],
        mode: String,
        toHKD: (Double, String) -> Double,
        isAdhocTxnSettled: (String) -> Bool
    ) -> MonthBudgetActuals {
        let asOf = asOf(month: month, today: today)
        let reservedReg = reservedRegulars(recurring, asOf: asOf, toHKD: toHKD)
        let reservedAAll = reservedAdhoc(adhoc, month: month, asOf: asOf, toHKD: toHKD, settled: isAdhocTxnSettled)
        let realizedA = realizedAdhoc(adhoc, month: month, asOf: asOf, toHKD: toHKD)
        let realizedR = realizedRegulars(recurring, asOf: asOf, toHKD: toHKD)
        let ignoreAdhoc = mode == "regular"
        let reservedA = ignoreAdhoc ? 0.0 : reservedAAll
        let hold = reservedReg + reservedA
        let realized = realizedR + realizedA
        let paceBase = max(0, spent - realized)
        let avg = avgDaily(paceBase, asOf: asOf)
        let projRemain = projectedRemain(paceBase, asOf: asOf)
        let projected = paceBase + projRemain
        let spentForTarget = spent
        let remaining = cap - spentForTarget - hold
        let allowed = dailySpendable(remaining, asOf: asOf)
        let expected = spentForTarget + hold + projRemain
        let dueNotPosted = max(0, realized - spent) // calendar-due not yet in spent; can be 0 when spent includes them
        return MonthBudgetActuals(
            spent: spent,
            reserved: reservedReg,
            reservedAdhoc: reservedAAll,
            realized: realized,
            projected: projected,
            projectedRemain: projRemain,
            avgDaily: avg,
            dailyAllowed: allowed.daily,
            daysRemaining: allowed.daysLeft,
            remaining: remaining,
            expected: expected,
            remainingDisc: hold + projRemain,
            dueNotPosted: dueNotPosted
        )
    }

    static func reservedRegulars(_ rows: [[String: Any]], asOf: String, toHKD: (Double, String) -> Double) -> Double {
        let month = String(asOf.prefix(7))
        var sum = 0.0
        for r in expenseDue(rows, month: month) {
            if chargedBy(r, asOf: asOf) { continue }
            sum += abs(toHKD(RegularsCalc.number(r["amount"]), ccy(r)))
        }
        return sum
    }

    static func realizedRegulars(_ rows: [[String: Any]], asOf: String, toHKD: (Double, String) -> Double) -> Double {
        let month = String(asOf.prefix(7))
        var sum = 0.0
        for r in expenseDue(rows, month: month) {
            if !chargedBy(r, asOf: asOf) { continue }
            sum += abs(toHKD(RegularsCalc.number(r["amount"]), ccy(r)))
        }
        return sum
    }

    static func reservedAdhoc(
        _ rows: [[String: Any]],
        month: String,
        asOf: String,
        toHKD: (Double, String) -> Double,
        settled: (String) -> Bool
    ) -> Double {
        var sum = 0.0
        for a in adhocForMonth(rows, month: month) {
            let id = RegularsCalc.string(a["id"])
            if adhocChargedBy(a, asOf: asOf) { continue }
            if !RegularsCalc.string(a["paidOn"]).isEmpty { continue }
            if settled(id) { continue }
            sum += abs(toHKD(RegularsCalc.number(a["amount"]), ccy(a)))
        }
        return sum
    }

    static func realizedAdhoc(_ rows: [[String: Any]], month: String, asOf: String, toHKD: (Double, String) -> Double) -> Double {
        var sum = 0.0
        for a in adhocForMonth(rows, month: month) {
            if !RegularsCalc.string(a["paidOn"]).isEmpty { continue }
            if !adhocChargedBy(a, asOf: asOf) { continue }
            sum += abs(toHKD(RegularsCalc.number(a["amount"]), ccy(a)))
        }
        return sum
    }

    private static func adhocForMonth(_ rows: [[String: Any]], month: String) -> [[String: Any]] {
        rows.filter {
            let m = RegularsCalc.string($0["month"])
            let d = RegularsCalc.string($0["date"])
            return m.hasPrefix(month) || d.hasPrefix(month)
        }
    }

    private static func adhocChargedBy(_ a: [String: Any], asOf: String) -> Bool {
        let paid = RegularsCalc.string(a["paidOn"])
        if !paid.isEmpty { return paid <= asOf }
        let date = RegularsCalc.string(a["date"])
        if date.count >= 10 { return date <= asOf }
        return false
    }

    private static func expenseDue(_ rows: [[String: Any]], month: String) -> [[String: Any]] {
        let parts = month.split(separator: "-").compactMap { Int($0) }
        guard parts.count >= 2 else { return [] }
        return rows.filter { r in
            let type = RegularsCalc.string(r["type"])
            let expense = type == "expense" || (r["countsAsExpense"] as? Bool == true)
            guard expense, type != "miles" else { return false }
            return RegularsCalc.occurrenceCount(r, year: parts[0], month0: parts[1] - 1) > 0
        }
    }

    private static func chargedBy(_ r: [String: Any], asOf: String) -> Bool {
        let month = String(asOf.prefix(7))
        let day = RegularsCalc.chargedDay(of: r)
        let iso = RegularsCalc.chargedIso(month: month, day: day)
        return iso <= asOf
    }

    private static func avgDaily(_ nonReg: Double, asOf: String) -> Double {
        let day = Int(asOf.dropFirst(8).prefix(2)) ?? 1
        return day > 0 ? nonReg / Double(day) : 0
    }

    private static func projectedRemain(_ nonReg: Double, asOf: String) -> Double {
        let month = String(asOf.prefix(7))
        let last = RegularsCalc.daysInMonth(month)
        let day = Int(asOf.dropFirst(8).prefix(2)) ?? 1
        let left = max(0, last - day)
        let avg = avgDaily(nonReg, asOf: asOf)
        return avg * Double(left)
    }

    private static func dailySpendable(_ remaining: Double, asOf: String) -> (daysLeft: Int, daily: Double) {
        let month = String(asOf.prefix(7))
        let last = RegularsCalc.daysInMonth(month)
        let day = Int(asOf.dropFirst(8).prefix(2)) ?? 1
        let daysLeft = max(0, last - day)
        if daysLeft == 0 { return (0, remaining) }
        return (daysLeft, remaining / Double(daysLeft))
    }

    private static func ccy(_ row: [String: Any]) -> String {
        let c = RegularsCalc.string(row["currency"], "HKD")
        return c.isEmpty ? "HKD" : c
    }
    /// Port of web `forecastTone`: under 96% green, ≤100% watch, over expense.
    static func forecastTone(ratio: Double) -> String {
        guard ratio.isFinite else { return "income" }
        if ratio < 0.96 { return "income" }
        if ratio <= 1 { return "watch" }
        return "expense"
    }

}
