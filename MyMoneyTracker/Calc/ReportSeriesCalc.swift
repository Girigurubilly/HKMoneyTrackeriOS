import Foundation

struct MonthSeriesPoint: Equatable {
    var key: String      // yyyy-MM
    var label: String    // MM or short
    var income: Double
    var expense: Double
    var net: Double { income - expense }
    var savingsRate: Double? { income > 0 ? net / income : nil }
}

enum ReportSeriesCalc {
    static func monthsBack(_ count: Int, from: Date = Date(), income: (String) -> Double, spent: (String) -> Double) -> [MonthSeriesPoint] {
        let cal = Calendar.current
        var rows: [MonthSeriesPoint] = []
        for offset in (0..<count).reversed() {
            guard let date = cal.date(byAdding: .month, value: -offset, to: from) else { continue }
            let comps = cal.dateComponents([.year, .month], from: date)
            let key = String(format: "%04d-%02d", comps.year ?? 2026, comps.month ?? 1)
            let inc = income(key)
            let exp = spent(key)
            rows.append(MonthSeriesPoint(key: key, label: String(format: "%02d", comps.month ?? 1), income: inc, expense: exp))
        }
        return rows
    }

    static func yearCompare(year: Int, spent: (String) -> Double, income: (String) -> Double) -> [(month: Int, lastExp: Double, thisExp: Double, lastInc: Double, thisInc: Double, deltaPct: Double?)] {
        (1...12).map { m in
            let thisKey = String(format: "%04d-%02d", year, m)
            let lastKey = String(format: "%04d-%02d", year - 1, m)
            let thisExp = spent(thisKey)
            let lastExp = spent(lastKey)
            let pct: Double? = lastExp > 0 ? (thisExp - lastExp) / lastExp : nil
            return (m, lastExp, thisExp, income(lastKey), income(thisKey), pct)
        }
    }
}
