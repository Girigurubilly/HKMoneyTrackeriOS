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
