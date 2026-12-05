import Foundation

struct MonthSeriesPoint: Equatable {
    var key: String
    var label: String
    var income: Double
    var expense: Double
    var net: Double { income - expense }
    var savingsRate: Double? { income > 0 ? net / income : nil }
}

struct PeriodCategoryRow: Equatable {
    var id: String
    var name: String
    var amount: Double
}

struct PeriodTotals: Equatable {
    var income: Double
    var expense: Double
    var net: Double { income - expense }
    var savingsRate: Double? { income > 0 ? net / income : nil }
    var incomeRows: [PeriodCategoryRow]
    var expenseRows: [PeriodCategoryRow]
}

struct YearCompareModeRow: Equatable {
    var month: Int
    var lastExp: Double
    var thisExp: Double
    var lastInc: Double
    var thisInc: Double
    var deltaPct: Double?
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

    /// Preset → inclusive date bounds. Custom uses from/to as-is.
    static func bounds(preset: String, today: String, customFrom: String, customTo: String) -> (String, String) {
        let year = Int(today.prefix(4)) ?? 2026
        let month = Int(today.dropFirst(5).prefix(2)) ?? 1
        switch preset {
        case "custom":
            let a = customFrom.isEmpty ? today : customFrom
            let b = customTo.isEmpty ? today : customTo
            return a <= b ? (a, b) : (b, a)
        case "last":
            let prevYear = month == 1 ? year - 1 : year
            let prevMonth = month == 1 ? 12 : month - 1
            let key = String(format: "%04d-%02d", prevYear, prevMonth)
            return (key + "-01", key + "-31")
        case "year": return ("\(year)-01-01", "\(year)-12-31")
        case "lastYear": return ("\(year - 1)-01-01", "\(year - 1)-12-31")
        case "all": return ("", "")
        default:
            let key = String(today.prefix(7))
            return (key + "-01", key + "-31")
        }
    }

    static func contains(_ date: String, _ bounds: (String, String)) -> Bool {
        bounds.0.isEmpty || (date >= bounds.0 && date <= bounds.1)
    }

    static func periodTotals(
        txs: [(date: String, type: String, amount: Double, currency: String, planned: Bool, categoryId: String)],
        categories: [Cat],
        from: String,
        to: String,
        toHKD: (Double, String) -> Double
    ) -> PeriodTotals {
        var inc = 0.0, exp = 0.0
        var incMap: [String: Double] = [:]
        var expMap: [String: Double] = [:]
        for tx in txs where !tx.planned {
            if !(from.isEmpty || (tx.date >= from && tx.date <= to)) { continue }
            let hkd = toHKD(tx.amount, tx.currency)
            let id = tx.categoryId.isEmpty ? "other" : tx.categoryId
            let parent = categories.first { $0.id == id }?.parentId ?? ""
            let key = parent.isEmpty ? id : parent
            if tx.type == "income" {
                inc += hkd
                incMap[key, default: 0] += hkd
            } else if tx.type == "expense" {
                exp += hkd
                expMap[key, default: 0] += hkd
            }
        }
        func rows(_ map: [String: Double]) -> [PeriodCategoryRow] {
            map.sorted { $0.value > $1.value }.prefix(8).map { pair in
                let name = categories.first { $0.id == pair.key }.map { Copy.name($0.name, $0.nameZh) }
                    ?? (Copy.zh ? "其他" : "Other")
                return PeriodCategoryRow(id: pair.key, name: name, amount: pair.value)
            }
        }
        return PeriodTotals(income: inc, expense: exp, incomeRows: rows(incMap), expenseRows: rows(expMap))
    }

    /// same-stage | full-last-year | projected-year
    static func yearCompareRanges(today: String, mode: String) -> (thisFrom: String, thisTo: String, lastFrom: String, lastTo: String) {
        let y = Int(today.prefix(4)) ?? 2026
        let rest = String(today.dropFirst(4))
        switch mode {
        case "projected-year":
            return ("\(y)-01-01", "\(y)-12-31", "\(y - 1)-01-01", "\(y - 1)-12-31")
        case "full-last-year":
            return ("\(y)-01-01", today, "\(y - 1)-01-01", "\(y - 1)-12-31")
        default: // same-stage
            return ("\(y)-01-01", today, "\(y - 1)-01-01", "\(y - 1)\(rest)")
        }
    }

    static func yearCompare(year: Int, spent: (String) -> Double, income: (String) -> Double) -> [YearCompareModeRow] {
        (1...12).map { m in
            let thisKey = String(format: "%04d-%02d", year, m)
            let lastKey = String(format: "%04d-%02d", year - 1, m)
            let thisExp = spent(thisKey)
            let lastExp = spent(lastKey)
            let pct: Double? = lastExp > 0 ? (thisExp - lastExp) / lastExp : nil
            return YearCompareModeRow(month: m, lastExp: lastExp, thisExp: thisExp, lastInc: income(lastKey), thisInc: income(thisKey), deltaPct: pct)
        }
    }

    static func categoryCompare(
        txs: [(date: String, type: String, amount: Double, currency: String, planned: Bool, categoryId: String)],
        categories: [Cat],
        thisFrom: String, thisTo: String,
        lastFrom: String, lastTo: String,
        tab: String, // expense | income
        toHKD: (Double, String) -> Double
    ) -> [(id: String, name: String, thisYear: Double, lastYear: Double, delta: Double, pct: Double?)] {
        func mapIn(_ from: String, _ to: String) -> [String: Double] {
            var m: [String: Double] = [:]
            for tx in txs where !tx.planned && tx.type == tab && tx.date >= from && tx.date <= to {
                let id = tx.categoryId.isEmpty ? "other" : tx.categoryId
                let parent = categories.first { $0.id == id }?.parentId ?? ""
                let key = parent.isEmpty ? id : parent
                m[key, default: 0] += toHKD(tx.amount, tx.currency)
            }
            return m
        }
        let a = mapIn(thisFrom, thisTo)
        let b = mapIn(lastFrom, lastTo)
        let keys = Set(a.keys).union(b.keys)
        return keys.map { id -> (String, String, Double, Double, Double, Double?) in
            let thisY = a[id] ?? 0
            let lastY = b[id] ?? 0
            let name = categories.first { $0.id == id }.map { Copy.name($0.name, $0.nameZh) }
                ?? (Copy.zh ? "其他" : "Other")
            let delta = thisY - lastY
            let pct: Double? = lastY > 0 ? delta / lastY : nil
            return (id, name, thisY, lastY, delta, pct)
        }
        .sorted { $0.2 > $1.2 }
    }
}

struct ProjectionCompareRow: Equatable, Identifiable {
    var id: String
    var name: String
    var nameZh: String
    var thisYear: Double
    var lastYear: Double
    var delta: Double { thisYear - lastYear }
    var pct: Double? { lastYear > 0 ? delta / lastYear : (thisYear > 0 ? nil : 0) }
}

struct YearProjectionCompare: Equatable {
    var year: Int
    var lastYear: Int
    var thisIncome: Double
    var thisExpense: Double
    var thisSaving: Double
    var lastIncome: Double
    var lastExpense: Double
    var lastSaving: Double
    var rows: [ProjectionCompareRow]
}

extension ReportSeriesCalc {
    /// Port of web `yearProjectionCompare`: this year from YearlyProjectionCalc, last year from ledger actuals.
    static func yearProjectionCompare(
        projection: YearlyProjectionResult,
        year: Int,
        lastYearPosted: [(date: String, type: String, amount: Double, currency: String, planned: Bool, categoryId: String, payee: String)],
        categories: [(id: String, name: String, nameZh: String)],
        toHKD: (Double, String) -> Double
    ) -> YearProjectionCompare {
        let lastPrefix = String(year - 1)
        var lastSalary = 0.0, lastOther = 0.0, lastInterest = 0.0, lastExpense = 0.0
        for tx in lastYearPosted where !tx.planned && tx.date.hasPrefix(lastPrefix) {
            let hkd = abs(toHKD(tx.amount, tx.currency))
            if tx.type == "expense" { lastExpense += hkd; continue }
            guard tx.type == "income" else { continue }
            let cat = categories.first { $0.id == tx.categoryId }
            let catName = "\(cat?.name ?? "") \(cat?.nameZh ?? "")"
            if YearlyProjectionCalc.isDepositInterest(payee: tx.payee, categoryId: tx.categoryId, categoryName: catName) {
                lastInterest += hkd
            } else if YearlyProjectionCalc.isSalaryCategory(id: tx.categoryId, name: cat?.name ?? "", nameZh: cat?.nameZh ?? "") {
                lastSalary += hkd
            } else {
                lastOther += hkd
            }
        }
        let thisSalary = projection.rows.reduce(0) { $0 + $1.salary }
        let thisOther = projection.rows.reduce(0) { $0 + $1.other }
        let thisDepInt = projection.rows.reduce(0) { $0 + $1.depInt }
        let lastIncome = lastSalary + lastOther + lastInterest
        func row(_ id: String, _ en: String, _ zh: String, _ thisY: Double, _ lastY: Double) -> ProjectionCompareRow {
            ProjectionCompareRow(id: id, name: en, nameZh: zh, thisYear: thisY, lastYear: lastY)
        }
        let rows = [
            row("salary", "Salary", "薪金", thisSalary, lastSalary),
            row("other", "Other income", "其他收入", thisOther, lastOther),
            row("dep-int", "Deposit interest", "存款利息", thisDepInt, lastInterest),
            row("expense", "Expected expense", "預期開支", projection.yearExpense, lastExpense),
            row("saving", "Saving", "儲蓄", projection.yearSaving, lastIncome - lastExpense),
        ]
        return YearProjectionCompare(
            year: year,
            lastYear: year - 1,
            thisIncome: projection.yearIncome,
            thisExpense: projection.yearExpense,
            thisSaving: projection.yearSaving,
            lastIncome: lastIncome,
            lastExpense: lastExpense,
            lastSaving: lastIncome - lastExpense,
            rows: rows
        )
    }
}
