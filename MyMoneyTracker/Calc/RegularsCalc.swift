import Foundation

/// Occurrence rules for 固定收支 — ported from web `src/lib/calc/budget.ts`.
enum RegularsCalc {
    static func daysInMonth(_ month: String) -> Int {
        let parts = month.split(separator: "-").compactMap { Int($0) }
        guard parts.count >= 2 else { return 30 }
        var c = DateComponents(); c.year = parts[0]; c.month = parts[1]; c.day = 1
        let cal = Calendar(identifier: .gregorian)
        guard let date = cal.date(from: c), let range = cal.range(of: .day, in: .month, for: date) else { return 30 }
        return range.count
    }

    static func chargedDay(of row: [String: Any]) -> Int {
        if let n = row["chargedDay"] as? NSNumber { return max(1, min(31, n.intValue)) }
        if let s = row["chargedDay"] as? String, let n = Int(s) { return max(1, min(31, n)) }
        let next = string(row["nextDate"])
        if next.count >= 10, let d = Int(next.dropFirst(8).prefix(2)) { return max(1, min(31, d)) }
        return 1
    }

    static func chargedIso(month: String, day: Int) -> String {
        let last = daysInMonth(month)
        let d = max(1, min(day, last))
        return "\(month)-\(String(format: "%02d", d))"
    }

    static func shiftMonth(_ month: String, by delta: Int) -> String {
        let parts = month.split(separator: "-").compactMap { Int($0) }
        guard parts.count >= 2 else { return month }
        var c = DateComponents(); c.year = parts[0]; c.month = parts[1] + delta; c.day = 1
        let cal = Calendar(identifier: .gregorian)
        guard let date = cal.date(from: c) else { return month }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM"
        return f.string(from: date)
    }

    /// How many times this regular falls in `year` / `month0` (0–11).
    static func occurrenceCount(_ row: [String: Any], year: Int, month0: Int) -> Int {
        let freq = string(row["frequency"], "monthly")
        if freq == "monthly" { return 1 }
        let next = string(row["nextDate"])
        guard next.count >= 7 else { return 0 }
        let anchorY = Int(next.prefix(4)) ?? 0
        let anchorM = Int(next.dropFirst(5).prefix(2)) ?? 0
        let anchorD = next.count >= 10 ? (Int(next.dropFirst(8).prefix(2)) ?? 1) : 1
        guard anchorY > 0, anchorM > 0 else { return 0 }
        if freq == "yearly" { return anchorM - 1 == month0 ? 1 : 0 }
        if freq == "quarterly" {
            let delta = (year - anchorY) * 12 + (month0 + 1 - anchorM)
            return ((delta % 3) + 3) % 3 == 0 ? 1 : 0
        }
        if freq == "weekly" {
            var c = DateComponents(); c.year = anchorY; c.month = anchorM; c.day = anchorD
            let cal = Calendar(identifier: .gregorian)
            guard let anchor = cal.date(from: c) else { return 0 }
            let weekday = cal.component(.weekday, from: anchor)
            let month = String(format: "%04d-%02d", year, month0 + 1)
            let last = daysInMonth(month)
            var count = 0
            for d in 1...last {
                var dc = DateComponents(); dc.year = year; dc.month = month0 + 1; dc.day = d
                if let date = cal.date(from: dc), cal.component(.weekday, from: date) == weekday { count += 1 }
            }
            return count
        }
        return 0
    }

    static func dueDatesInMonth(_ row: [String: Any], month: String) -> [String] {
        let parts = month.split(separator: "-").compactMap { Int($0) }
        guard parts.count >= 2 else { return [] }
        let year = parts[0], m = parts[1]
        guard occurrenceCount(row, year: year, month0: m - 1) > 0 else { return [] }
        let freq = string(row["frequency"], "monthly")
        if freq == "weekly", let next = Optional(string(row["nextDate"])), next.count >= 10 {
            var c = DateComponents()
            c.year = Int(next.prefix(4))
            c.month = Int(next.dropFirst(5).prefix(2))
            c.day = Int(next.dropFirst(8).prefix(2))
            let cal = Calendar(identifier: .gregorian)
            guard let anchor = cal.date(from: c) else { return [] }
            let weekday = cal.component(.weekday, from: anchor)
            let last = daysInMonth(month)
            var dates: [String] = []
            for d in 1...last {
                var dc = DateComponents(); dc.year = year; dc.month = m; dc.day = d
                if let date = cal.date(from: dc), cal.component(.weekday, from: date) == weekday {
                    dates.append(chargedIso(month: month, day: d))
                }
            }
            return dates
        }
        return [chargedIso(month: month, day: chargedDay(of: row))]
    }

    static func nextDate(frequency: String, chargedDay: Int, anchorMonth0: Int, today: String) -> String {
        let year = Int(today.prefix(4)) ?? 2026
        let month0 = (Int(today.dropFirst(5).prefix(2)) ?? 1) - 1
        let day = max(1, min(31, chargedDay))
        if frequency == "monthly" {
            let iso = chargedIso(month: String(today.prefix(7)), day: day)
            if iso >= today { return iso }
            return chargedIso(month: shiftMonth(String(today.prefix(7)), by: 1), day: day)
        }
        if frequency == "yearly" {
            let mm = String(format: "%02d", anchorMonth0 + 1)
            let iso = chargedIso(month: "\(year)-\(mm)", day: day)
            if iso >= today { return iso }
            return chargedIso(month: "\(year + 1)-\(mm)", day: day)
        }
        if frequency == "quarterly" {
            for i in 0..<9 {
                let total = month0 + i
                let y = year + total / 12
                let m0 = ((total % 12) + 12) % 12
                if (((m0 - anchorMonth0) % 3) + 3) % 3 != 0 { continue }
                let iso = chargedIso(month: String(format: "%04d-%02d", y, m0 + 1), day: day)
                if iso >= today { return iso }
            }
        }
        return chargedIso(month: String(today.prefix(7)), day: day)
    }

    /// Signed income − expense for regulars that fall in `month` (not monthly-equivalent).
    static func netInMonth(rows: [[String: Any]], rates: [String: Double], month: String, toHKD: (Double, String) -> Double) -> Double {
        let parts = month.split(separator: "-").compactMap { Int($0) }
        guard parts.count >= 2 else { return 0 }
        var sum = 0.0
        for r in rows {
            let type = string(r["type"])
            if type == "miles" { continue }
            let times = occurrenceCount(r, year: parts[0], month0: parts[1] - 1)
            guard times > 0 else { continue }
            let amount = number(r["amount"])
            let ccy = string(r["currency"], "HKD")
            let hkd = toHKD(amount, ccy) * Double(times)
            if type == "income" { sum += hkd }
            else if type == "expense" || (r["countsAsExpense"] as? Bool == true) { sum -= hkd }
        }
        return sum
    }


    /// Port of web `regularSettledInMonth`.
    static func isSettled(
        row: [String: Any],
        month: String,
        iso: String,
        txs: [Txn],
        txnRecurringId: (String) -> String
    ) -> Bool {
        let rid = string(row["id"])
        let type = string(row["type"])
        let accountId = string(row["accountId"])
        let amount = number(row["amount"])
        let monthly = string(row["frequency"], "monthly") == "monthly"
        let due = chargedDay(of: row)
        return txs.contains { tx in
            if tx.planned || tx.type == "miles" { return false }
            let linked = !rid.isEmpty && txnRecurringId(tx.id) == rid
            if monthly {
                if !tx.date.hasPrefix(month) { return false }
                if linked { return true }
            } else if tx.date != iso {
                return false
            } else if linked {
                return true
            }
            if tx.type != type || tx.accountId != accountId || abs(tx.amount - amount) >= 0.01 { return false }
            if tx.date == iso { return true }
            let postedDay = Int(tx.date.dropFirst(8).prefix(2)) ?? 0
            return monthly && due >= 28 && postedDay >= due && postedDay <= 31
        }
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
