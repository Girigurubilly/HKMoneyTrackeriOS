import Foundation

struct LifePlanInputs: Equatable {
    var currentAge: Double
    var plannedRetireAge: Double
    var planEndAge: Double
    /// Investable / spendable pot today (excludes self-occupied property by caller).
    var investableNow: Double
    /// Monthly lifestyle spend once retired (then-money / current setting).
    var monthlyLifestyle: Double
    /// Take-home income now (for savings pace).
    var monthlyIncomeNow: Double
    /// Spending now (for savings pace).
    var monthlySpendNow: Double
    /// Nominal annual return before retirement (e.g. 0.05).
    var preReturn: Double
    /// Nominal annual return in retirement.
    var postReturn: Double
    /// Annual inflation on lifestyle (e.g. 0.02).
    var inflation: Double
}

enum EarliestRetireKind: String, Equatable {
    case found, already, never, unknown
}

enum EarliestVsPlanned: String, Equatable {
    case earlier, same, later, none
}

struct EarliestRetire: Equatable {
    var kind: EarliestRetireKind
    var age: Double?
    var plannedAge: Double
    var planEndAge: Double
    var vsPlanned: EarliestVsPlanned
}

/// Official indicator: earliest age you can stop work at current income/savings,
/// immediately spend the set lifestyle, and still have money left at plan-through.
/// Simplified path simulator aligned with web `earliestSustainableRetireAge` intent.
struct LifePlanYearPoint: Equatable {
    var age: Double
    var pot: Double
    var stage: String // work | retire
    var annualSpend: Double
    var annualSave: Double
}

enum LifePlanCalc {
    /// Year-by-year path at a chosen retire age (for the retirement shell).
    static func yearPath(plan: LifePlanInputs, retireAge: Double) -> [LifePlanYearPoint] {
        let rPre = max(0, plan.preReturn)
        let rPost = max(0, plan.postReturn)
        let infl = max(0, plan.inflation)
        let save = plan.monthlyIncomeNow - plan.monthlySpendNow
        var pot = max(0, plan.investableNow)
        var lifestyle = max(0, plan.monthlyLifestyle)
        var age = floor(plan.currentAge)
        let end = floor(plan.planEndAge)
        var points: [LifePlanYearPoint] = []
        while age <= end {
            let working = age < retireAge
            let annualSpend = working ? max(0, plan.monthlySpendNow) * 12 : lifestyle * 12
            let annualSave = working ? save * 12 : -lifestyle * 12
            points.append(LifePlanYearPoint(
                age: age,
                pot: pot,
                stage: working ? "work" : "retire",
                annualSpend: annualSpend,
                annualSave: annualSave
            ))
            // Advance one year
            if working {
                for _ in 0..<12 {
                    pot = pot * (1 + rPre / 12) + save
                }
            } else {
                for m in 0..<12 {
                    pot = pot * (1 + rPost / 12) - lifestyle
                    if m == 11 { lifestyle *= (1 + infl) }
                }
            }
            if !pot.isFinite { pot = 0 }
            age += 1
            if points.count > 120 { break }
        }
        return points
    }

    static func earliestSustainableRetireAge(_ plan: LifePlanInputs) -> EarliestRetire {
        let planned = plan.plannedRetireAge.rounded()
        let end = plan.planEndAge
        func blank(_ kind: EarliestRetireKind) -> EarliestRetire {
            EarliestRetire(kind: kind, age: nil, plannedAge: planned, planEndAge: end, vsPlanned: .none)
        }
        guard planned.isFinite, end.isFinite else { return blank(.unknown) }
        let start = max(0, floor(plan.currentAge))
        let last = max(start, floor(end))
        for age in stride(from: start, through: last, by: 1) {
            if pathLasts(plan: plan, retireAge: age) {
                let kind: EarliestRetireKind = age <= start ? .already : .found
                let vs: EarliestVsPlanned = age < planned ? .earlier : age == planned ? .same : .later
                return EarliestRetire(kind: kind, age: age, plannedAge: planned, planEndAge: end, vsPlanned: vs)
            }
        }
        return blank(.never)
    }

    /// Grow pot to retireAge with savings, then withdraw inflated lifestyle until planEndAge; pot must stay >= 0.
    static func pathLasts(plan: LifePlanInputs, retireAge: Double) -> Bool {
        let rPre = max(0, plan.preReturn)
        let rPost = max(0, plan.postReturn)
        let infl = max(0, plan.inflation)
        let save = plan.monthlyIncomeNow - plan.monthlySpendNow
        var pot = max(0, plan.investableNow)
        let yearsToRetire = max(0, retireAge - plan.currentAge)
        let monthsToRetire = Int((yearsToRetire * 12).rounded())
        for _ in 0..<monthsToRetire {
            pot = pot * (1 + rPre / 12) + save
            if !pot.isFinite { return false }
        }
        let yearsInRetire = max(0, plan.planEndAge - retireAge)
        let monthsInRetire = Int((yearsInRetire * 12).rounded())
        var lifestyle = max(0, plan.monthlyLifestyle)
        for m in 0..<monthsInRetire {
            pot = pot * (1 + rPost / 12) - lifestyle
            if pot < -1 { return false }
            if m > 0 && m % 12 == 0 { lifestyle *= (1 + infl) }
        }
        return pot >= -1
    }

    static func parseLifePlan(from snapshot: [String: Any], investableNow: Double, monthlyIncome: Double, monthlySpend: Double, currentAgeFallback: Double = 40) -> LifePlanInputs? {
        let rows: [[String: Any]]
        if let arr = snapshot["lifePlan"] as? [[String: Any]] { rows = arr }
        else if let arr = snapshot["lifePlans"] as? [[String: Any]] { rows = arr }
        else if let one = snapshot["lifePlan"] as? [String: Any] { rows = [one] }
        else { rows = [] }
        let row = rows.first ?? [:]
        let personal = row["personal"] as? [String: Any] ?? row
        let spend = row["spend"] as? [String: Any] ?? [:]
        let returns = row["returns"] as? [String: Any] ?? row
        let retireAge = number(personal["retireAge"], number(row["retireAge"], 65))
        let planEnd = number(personal["planEndAge"], number(row["planEndAge"], 95))
        let birthday = string(personal["birthday"], string(row["birthday"]))
        let currentAge: Double
        if birthday.count >= 10 {
            currentAge = ageFromBirthday(birthday)
        } else {
            currentAge = number(personal["currentAge"], currentAgeFallback)
        }
        let lifestyle = number(spend["monthlyLifestyle"], number(spend["coreMonthly"], number(row["monthlyLifestyle"], monthlySpend)))
        let pre = number(returns["preRetireReturn"], number(row["preReturn"], 0.05))
        let post = number(returns["postRetireReturn"], number(row["postReturn"], 0.03))
        let infl = number(returns["inflation"], number(row["inflation"], 0.02))
        // Never invent a 4% FIRE rule as the official path.
        return LifePlanInputs(
            currentAge: currentAge,
            plannedRetireAge: retireAge,
            planEndAge: planEnd,
            investableNow: investableNow,
            monthlyLifestyle: lifestyle > 0 ? lifestyle : max(0, monthlySpend),
            monthlyIncomeNow: monthlyIncome,
            monthlySpendNow: monthlySpend,
            preReturn: pre,
            postReturn: post,
            inflation: infl
        )
    }

    static func ageFromBirthday(_ iso: String, asOf: Date = Date()) -> Double {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        guard let born = f.date(from: String(iso.prefix(10))) else { return 40 }
        let years = Calendar.current.dateComponents([.year], from: born, to: asOf).year ?? 40
        return Double(years)
    }

    private static func number(_ value: Any?, _ fallback: Double = 0) -> Double {
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String, let n = Double(s) { return n }
        return fallback
    }
    private static func string(_ value: Any?, _ fallback: String = "") -> String {
        if let s = value as? String { return s }
        if let n = value as? NSNumber { return n.stringValue }
        return fallback
    }
}
