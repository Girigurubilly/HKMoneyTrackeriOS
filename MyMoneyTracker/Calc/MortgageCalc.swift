import Foundation

struct MortgageSnapshot: Equatable {
    var outstanding: Double
    var original: Double
    var rate: Double
    var pRate: Double
    var spread: Double
    var type: String // h | p | fixed
    var remainingMonths: Int
    var termYears: Double
    var paymentDay: Int
    var startDate: String
    var paymentOverride: Double
    var livingMode: String
    var name: String
    var nameZh: String
    var propertyAccountId: String
    var loanAccountId: String
}

enum MortgageCalc {
    static func parse(_ row: [String: Any]?) -> MortgageSnapshot? {
        guard let row else { return nil }
        return MortgageSnapshot(
            outstanding: num(row["outstanding"]),
            original: num(row["original"]),
            rate: num(row["rate"]),
            pRate: num(row["pRate"]),
            spread: num(row["spread"]),
            type: str(row["type"], "h"),
            remainingMonths: Int(num(row["remainingMonths"])),
            termYears: num(row["termYears"]),
            paymentDay: max(1, Int(num(row["paymentDay"], 1))),
            startDate: str(row["startDate"]),
            paymentOverride: num(row["paymentOverride"]),
            livingMode: str(row["livingMode"], "own-mortgage"),
            name: str(row["name"]),
            nameZh: str(row["nameZh"]),
            propertyAccountId: str(row["propertyAccountId"], str(row["propertyId"])),
            loanAccountId: str(row["loanAccountId"], str(row["accountId"]))
        )
    }

    static func monthlyPayment(principal: Double, annualRate: Double, months: Int) -> Double {
        guard months > 0 else { return 0 }
        let r = annualRate / 12
        if r == 0 { return principal / Double(months) }
        let factor = Foundation.pow(1 + r, Double(months))
        return (principal * r * factor) / (factor - 1)
    }

    static func remainingInterest(principal: Double, annualRate: Double, months: Int) -> Double {
        monthlyPayment(principal: principal, annualRate: annualRate, months: months) * Double(months) - principal
    }

    static func effectiveRate(_ m: MortgageSnapshot) -> Double {
        if m.type == "p" || m.type == "h" { return (m.pRate > 0 ? m.pRate : m.rate) + m.spread }
        return m.rate
    }

    /// Rates in the ledger are often stored as 0.025 or as 2.5 (%).
    static func annualRateNormalized(_ m: MortgageSnapshot) -> Double {
        let r = effectiveRate(m)
        return r > 1 ? r / 100 : r
    }

    static func installmentOf(_ m: MortgageSnapshot) -> Double {
        if m.paymentOverride > 0 { return m.paymentOverride }
        let months = max(1, m.remainingMonths > 0 ? m.remainingMonths : Int((m.termYears * 12).rounded()))
        return monthlyPayment(principal: m.outstanding, annualRate: annualRateNormalized(m), months: months)
    }

    static func monthsBetween(_ fromIso: String, _ toIso: String) -> Int {
        guard fromIso.count >= 7, toIso.count >= 7 else { return 0 }
        let fy = Int(fromIso.prefix(4)) ?? 0
        let fm = Int(fromIso.dropFirst(5).prefix(2)) ?? 0
        let ty = Int(toIso.prefix(4)) ?? 0
        let tm = Int(toIso.dropFirst(5).prefix(2)) ?? 0
        return max(0, (ty - fy) * 12 + (tm - fm))
    }

    static func originalTermMonths(_ m: MortgageSnapshot, today: String) -> Int {
        if m.termYears > 0 { return max(1, Int((m.termYears * 12).rounded())) }
        let elapsed = m.startDate.isEmpty ? 0 : monthsBetween(m.startDate, today)
        return max(m.remainingMonths, elapsed + m.remainingMonths)
    }

    static func remainingFromStart(_ m: MortgageSnapshot, today: String) -> (remainingMonths: Int, remainingYears: Double, paymentsLeft: Int) {
        let term = originalTermMonths(m, today: today)
        let elapsed = m.startDate.isEmpty ? max(0, term - m.remainingMonths) : monthsBetween(m.startDate, today)
        let remainingMonths = max(0, term - elapsed)
        let day = Int(today.dropFirst(8).prefix(2)) ?? 1
        let paymentsLeft = m.paymentDay >= day ? remainingMonths : max(0, remainingMonths - 1)
        return (remainingMonths, (Double(remainingMonths) / 12 * 10).rounded() / 10, paymentsLeft)
    }

    static func endDateFromRemaining(fromIso: String, remainingMonths: Int, paymentDay: Int) -> String {
        guard fromIso.count >= 7 else { return "" }
        let y = Int(fromIso.prefix(4)) ?? 2026
        let m = Int(fromIso.dropFirst(5).prefix(2)) ?? 1
        var comps = DateComponents()
        comps.year = y
        comps.month = m + max(0, remainingMonths - 1)
        comps.day = min(28, max(1, paymentDay))
        let cal = Calendar(identifier: .gregorian)
        guard let date = cal.date(from: comps) else { return "" }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    static func loanPrincipalProgress(_ m: MortgageSnapshot) -> Double {
        let orig = m.original > 0 ? m.original : m.outstanding
        guard orig > 0 else { return 0 }
        return min(1, max(0, (orig - m.outstanding) / orig))
    }

    static func loanTimeProgress(_ m: MortgageSnapshot, today: String) -> Double {
        let term = Double(originalTermMonths(m, today: today))
        guard term > 0 else { return 0 }
        let left = Double(remainingFromStart(m, today: today).remainingMonths)
        return min(1, max(0, (term - left) / term))
    }

    static func stressRows(_ m: MortgageSnapshot) -> [(shock: Double, payment: Double, delta: Double)] {
        let base = installmentOf(m)
        let months = max(1, remainingFromStart(m, today: TodayPage.dayKey(Date())).remainingMonths)
        let principal = m.outstanding
        return [0.0, 0.005, 0.01, 0.015, 0.02].map { shock in
            let pay = monthlyPayment(principal: principal, annualRate: annualRateNormalized(m) + shock, months: months)
            return (shock, pay, pay - base)
        }
    }

    static func projection12(_ m: MortgageSnapshot, today: String) -> [(month: String, interest: Double, principal: Double, balance: Double)] {
        let left = remainingFromStart(m, today: today)
        let months = max(1, left.remainingMonths)
        let r = annualRateNormalized(m) / 12
        let pmt = installmentOf(m)
        var bal = m.outstanding
        var rows: [(String, Double, Double, Double)] = []
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM"
        var comps = DateComponents()
        comps.year = Int(today.prefix(4))
        comps.month = Int(today.dropFirst(5).prefix(2))
        let cal = Calendar(identifier: .gregorian)
        var cursor = cal.date(from: comps) ?? Date()
        for _ in 0..<min(12, months) {
            let interest = bal * r
            let prin = min(max(0, pmt - interest), bal)
            bal = max(0, bal - prin)
            rows.append((f.string(from: cursor), interest, prin, bal))
            cursor = cal.date(byAdding: .month, value: 1, to: cursor) ?? cursor
        }
        return rows
    }

    static func rateLine(_ m: MortgageSnapshot) -> String {
        let pct = annualRateNormalized(m) * 100
        if m.type == "p" || m.type == "h" {
            return String(format: "P%.2f%% + %.2f%% = %.2f%%", (m.pRate > 1 ? m.pRate : m.pRate * 100), (m.spread > 1 ? m.spread : m.spread * 100), pct)
        }
        return String(format: "%.2f%%", pct)
    }

    private static func str(_ any: Any?, _ fallback: String = "") -> String {
        if let s = any as? String, !s.isEmpty { return s }
        if let n = any as? NSNumber { return n.stringValue }
        return fallback
    }
    private static func num(_ any: Any?, _ fallback: Double = 0) -> Double {
        if let n = any as? NSNumber { return n.doubleValue }
        if let s = any as? String, let n = Double(s) { return n }
        return fallback
    }
}
