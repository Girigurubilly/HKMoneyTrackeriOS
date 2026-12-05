import Foundation

struct YearlyPlanRow: Equatable {
    var id: String
    var salary: Double
    var other: Double
    var expense: Double
}

struct YearlyMonthRow: Equatable {
    var month0: Int
    var id: String
    var salary: Double
    var other: Double
    var expense: Double
    var planExpense: Double
    var depInt: Double
    var income: Double
    var saving: Double
    var isCurrent: Bool
    var fromLedger: Bool
    /// Other income is driven by schedule (regulars / planned), not free-typed.
    var otherLocked: Bool
    var incomeLocked: Bool
}

struct YearlyProjectionResult: Equatable {
    var rows: [YearlyMonthRow]
    var yearIncome: Double
    var yearExpense: Double
    var yearSaving: Double
    var asOfIncome: Double
    var asOfExpense: Double
    var asOfSaving: Double
}

/// Port of web `yearlyProjection` / `applyYearlyDefaultsToPlans` / planned other+expense helpers.
enum YearlyProjectionCalc {
    static func emptyPlan(id: String) -> YearlyPlanRow { YearlyPlanRow(id: id, salary: 0, other: 0, expense: 0) }

    static func yearMonthKey(_ year: Int, _ month0: Int) -> String {
        String(format: "%04d-%02d", year, month0 + 1)
    }

    static func applyDefaults(plans: [YearlyPlanRow], year: Int, salary: Double, expense: Double) -> [YearlyPlanRow] {
        var next = plans
        for month0 in 0..<12 {
            let id = yearMonthKey(year, month0)
            if let idx = next.firstIndex(where: { $0.id == id }) {
                next[idx].salary = salary
                next[idx].expense = expense
            } else {
                next.append(YearlyPlanRow(id: id, salary: salary, other: 0, expense: expense))
            }
        }
        return next
    }

    static func getPlan(_ plans: [YearlyPlanRow], year: Int, month0: Int) -> YearlyPlanRow {
        let id = yearMonthKey(year, month0)
        return plans.first { $0.id == id } ?? emptyPlan(id: id)
    }

    static func isSalaryCategory(id: String, name: String, nameZh: String) -> Bool {
        if id == "salary" { return true }
        let hay = "\(name) \(nameZh)"
        return hay.range(of: #"薪金|薪水|工資|工资|salary|payroll"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    static func isDepositInterest(payee: String, categoryId: String, categoryName: String) -> Bool {
        if categoryId == "interest-inc" { return true }
        let hay = "\(payee) \(categoryName)"
        if hay.range(of: #"按揭|mortgage"#, options: [.regularExpression, .caseInsensitive]) != nil { return false }
        return hay.range(of: #"利息|interest income|deposit interest|\binterest\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    static func plannedOtherIncome(
        recurring: [[String: Any]],
        plannedTxs: [(date: String, amount: Double, currency: String, categoryId: String, payee: String, recurringId: String)],
        categories: [(id: String, name: String, nameZh: String)],
        year: Int,
        month0: Int,
        toHKD: (Double, String) -> Double
    ) -> Double {
        let month = yearMonthKey(year, month0)
        var other = 0.0
        var counted = Set<String>()
        for r in recurring {
            guard RegularsCalc.string(r["type"]) == "income" else { continue }
            let catId = RegularsCalc.string(r["categoryId"])
            let cat = categories.first { $0.id == catId }
            let catName = "\(cat?.name ?? "") \(cat?.nameZh ?? "")"
            if isDepositInterest(payee: RegularsCalc.string(r["label"]), categoryId: catId, categoryName: catName) { continue }
            if isSalaryCategory(id: catId, name: cat?.name ?? "", nameZh: cat?.nameZh ?? "") { continue }
            let times = RegularsCalc.occurrenceCount(r, year: year, month0: month0)
            guard times > 0 else { continue }
            other += toHKD(RegularsCalc.number(r["amount"]), RegularsCalc.string(r["currency"], "HKD")) * Double(times)
            counted.insert(RegularsCalc.string(r["id"]))
        }
        for tx in plannedTxs where tx.date.hasPrefix(month) {
            if !tx.recurringId.isEmpty, counted.contains(tx.recurringId) { continue }
            let cat = categories.first { $0.id == tx.categoryId }
            if isSalaryCategory(id: tx.categoryId, name: cat?.name ?? "", nameZh: cat?.nameZh ?? "") { continue }
            if isDepositInterest(payee: tx.payee, categoryId: tx.categoryId, categoryName: "\(cat?.name ?? "") \(cat?.nameZh ?? "")") { continue }
            other += abs(toHKD(tx.amount, tx.currency))
        }
        return other
    }

    static func plannedExpense(
        recurring: [[String: Any]],
        plannedTxs: [(date: String, amount: Double, currency: String, recurringId: String)],
        adhoc: [(month: String, amount: Double, spent: Double)],
        year: Int,
        month0: Int,
        planExpense: Double,
        toHKD: (Double, String) -> Double
    ) -> Double {
        let month = yearMonthKey(year, month0)
        var total = 0.0
        var counted = Set<String>()
        for r in recurring {
            guard RegularsCalc.string(r["type"]) == "expense" else { continue }
            let times = RegularsCalc.occurrenceCount(r, year: year, month0: month0)
            guard times > 0 else { continue }
            total += toHKD(RegularsCalc.number(r["amount"]), RegularsCalc.string(r["currency"], "HKD")) * Double(times)
            counted.insert(RegularsCalc.string(r["id"]))
        }
        for tx in plannedTxs where tx.date.hasPrefix(month) {
            if !tx.recurringId.isEmpty, counted.contains(tx.recurringId) { continue }
            total += abs(toHKD(tx.amount, tx.currency))
        }
        if !(planExpense > 0) {
            for a in adhoc where a.month == month {
                total += max(0, a.amount - a.spent)
            }
        }
        return (total * 100).rounded() / 100
    }

    static func project(
        plans: [YearlyPlanRow],
        deposits: [[String: Any]],
        year: Int,
        month0Now: Int,
        today: String,
        currentMonthCap: Double,
        recurring: [[String: Any]],
        posted: [(date: String, type: String, amount: Double, currency: String, planned: Bool, categoryId: String, payee: String)],
        plannedIncome: [(date: String, amount: Double, currency: String, categoryId: String, payee: String, recurringId: String)],
        plannedExpenseTxs: [(date: String, amount: Double, currency: String, recurringId: String)],
        adhoc: [(month: String, amount: Double, spent: Double)],
        categories: [(id: String, name: String, nameZh: String)],
        toHKD: (Double, String) -> Double
    ) -> YearlyProjectionResult {
        var yearIncome = 0.0, yearExpense = 0.0, yearSaving = 0.0
        var asOfIncome = 0.0, asOfExpense = 0.0, asOfSaving = 0.0
        var rows: [YearlyMonthRow] = []
        for month0 in 0..<12 {
            let plan = getPlan(plans, year: year, month0: month0)
            let fromLedger = month0 < month0Now
            let isCurrent = month0 == month0Now
            let useActivity = fromLedger || (isCurrent && today.hasPrefix(plan.id))
            let actual = actuals(for: plan.id, posted: posted, categories: categories, toHKD: toHKD)
            let salary: Double
            let other: Double
            if useActivity {
                let upcoming = upcomingSplit(recurring: recurring, today: today, month: plan.id, categories: categories, toHKD: toHKD)
                salary = actual.salary + upcoming.salary
                other = actual.other + upcoming.other
            } else {
                salary = plan.salary
                other = plannedOtherIncome(recurring: recurring, plannedTxs: plannedIncome, categories: categories, year: year, month0: month0, toHKD: toHKD)
            }
            let planCap = plan.expense
            let regularAndPlanned = plannedExpense(recurring: recurring, plannedTxs: plannedExpenseTxs, adhoc: adhoc, year: year, month0: month0, planExpense: planCap, toHKD: toHKD)
            let plannedExp: Double
            if month0 == month0Now {
                plannedExp = currentMonthCap > 0 ? currentMonthCap : planCap
            } else if planCap > 0 {
                plannedExp = planCap
            } else {
                plannedExp = regularAndPlanned
            }
            let expense: Double
            if fromLedger {
                expense = actual.expense
            } else if isCurrent && today.hasPrefix(plan.id) {
                expense = max(actual.expense, plannedExp)
            } else {
                expense = plannedExp
            }
            let depInt: Double
            if fromLedger {
                depInt = actual.interest
            } else {
                depInt = DepositInterestCalc.monthlyDepositInterest(deposits: deposits, year: year, month0: month0, toHKD: toHKD)
            }
            let income = salary + other + depInt
            let saving = income - expense
            yearIncome += income; yearExpense += expense; yearSaving += saving
            if month0 <= month0Now {
                asOfIncome += income; asOfExpense += expense; asOfSaving += saving
            }
            let otherLocked = !useActivity
            let incomeLocked = useActivity
            rows.append(YearlyMonthRow(
                month0: month0, id: plan.id, salary: salary, other: other, expense: expense, planExpense: planCap,
                depInt: depInt, income: income, saving: saving, isCurrent: isCurrent, fromLedger: fromLedger,
                otherLocked: otherLocked, incomeLocked: incomeLocked
            ))
        }
        return YearlyProjectionResult(rows: rows, yearIncome: yearIncome, yearExpense: yearExpense, yearSaving: yearSaving, asOfIncome: asOfIncome, asOfExpense: asOfExpense, asOfSaving: asOfSaving)
    }

    private static func actuals(
        for month: String,
        posted: [(date: String, type: String, amount: Double, currency: String, planned: Bool, categoryId: String, payee: String)],
        categories: [(id: String, name: String, nameZh: String)],
        toHKD: (Double, String) -> Double
    ) -> (salary: Double, other: Double, expense: Double, interest: Double) {
        var salary = 0.0, other = 0.0, expense = 0.0, interest = 0.0
        for tx in posted {
            guard !tx.planned, tx.date.hasPrefix(month) else { continue }
            let hkd = abs(toHKD(tx.amount, tx.currency))
            if tx.type == "expense" { expense += hkd; continue }
            guard tx.type == "income" else { continue }
            let cat = categories.first { $0.id == tx.categoryId }
            if isDepositInterest(payee: tx.payee, categoryId: tx.categoryId, categoryName: "\(cat?.name ?? "") \(cat?.nameZh ?? "")") {
                interest += hkd
            } else if isSalaryCategory(id: tx.categoryId, name: cat?.name ?? "", nameZh: cat?.nameZh ?? "") {
                salary += hkd
            } else {
                other += hkd
            }
        }
        return (salary, other, expense, interest)
    }

    private static func upcomingSplit(
        recurring: [[String: Any]],
        today: String,
        month: String,
        categories: [(id: String, name: String, nameZh: String)],
        toHKD: (Double, String) -> Double
    ) -> (salary: Double, other: Double) {
        var salary = 0.0, other = 0.0
        for r in recurring {
            guard RegularsCalc.string(r["type"]) == "income" else { continue }
            for iso in RegularsCalc.dueDatesInMonth(r, month: month) where iso >= today {
                let catId = RegularsCalc.string(r["categoryId"])
                let cat = categories.first { $0.id == catId }
                let hkd = toHKD(RegularsCalc.number(r["amount"]), RegularsCalc.string(r["currency"], "HKD"))
                if isSalaryCategory(id: catId, name: cat?.name ?? "", nameZh: cat?.nameZh ?? "") {
                    salary += hkd
                } else if !isDepositInterest(payee: RegularsCalc.string(r["label"]), categoryId: catId, categoryName: "\(cat?.name ?? "") \(cat?.nameZh ?? "")") {
                    other += hkd
                }
            }
        }
        return (salary, other)
    }
}
