import Foundation

enum TripPhase: String { case on, upcoming, past }

struct TripMoneySplit: Equatable {
    var paid: Double
    var scheduled: Double
    var total: Double { paid + scheduled }
}

struct TripBudgetUsed: Equatable {
    var remaining: Double
    var pct: Double
}

enum TripsCalc {
    static func phase(_ trip: Trip, today: String) -> TripPhase {
        if trip.status == "cancelled" || (!trip.end.isEmpty && trip.end < today) { return .past }
        if !trip.start.isEmpty && trip.start > today { return .upcoming }
        return .on
    }

    static func moneySplit(
        linked: [(amount: Double, currency: String, planned: Bool)],
        adhocScheduled: [(amount: Double, currency: String)],
        toHKD: (Double, String) -> Double
    ) -> TripMoneySplit {
        var paid = 0.0
        var scheduled = 0.0
        for tx in linked {
            let hkd = abs(toHKD(tx.amount, tx.currency))
            if tx.planned { scheduled += hkd } else { paid += hkd }
        }
        for row in adhocScheduled {
            scheduled += abs(toHKD(row.amount, row.currency))
        }
        return TripMoneySplit(paid: paid, scheduled: scheduled)
    }

    static func budgetUsed(spent: Double, budget: Double) -> TripBudgetUsed {
        TripBudgetUsed(remaining: budget - spent, pct: budget > 0 ? spent / budget : 0)
    }

    static func dayIndex(start: String, end: String, iso: String) -> (day: Int, total: Int) {
        func ms(_ d: String) -> Double {
            guard d.count >= 10 else { return 0 }
            let y = Int(d.prefix(4)) ?? 0
            let m = Int(d.dropFirst(5).prefix(2)) ?? 1
            let day = Int(d.dropFirst(8).prefix(2)) ?? 1
            var c = DateComponents()
            c.year = y; c.month = m; c.day = day
            c.timeZone = TimeZone(secondsFromGMT: 0)
            let date = Calendar(identifier: .gregorian).date(from: c) ?? Date(timeIntervalSince1970: 0)
            return date.timeIntervalSince1970 * 1000
        }
        let total = max(1, Int(((ms(end) - ms(start)) / 86_400_000).rounded()) + 1)
        let day = min(total, max(1, Int(((ms(iso) - ms(start)) / 86_400_000).rounded()) + 1))
        return (day, total)
    }

    static func days(start: String, end: String) -> [String] {
        guard start.count >= 10, end.count >= 10, start <= end else { return [] }
        var out: [String] = []
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.dateFormat = "yyyy-MM-dd"
        guard var d = f.date(from: String(start.prefix(10))), let last = f.date(from: String(end.prefix(10))) else { return [] }
        let cal = Calendar(identifier: .gregorian)
        while d <= last {
            out.append(f.string(from: d))
            guard let next = cal.date(byAdding: .day, value: 1, to: d) else { break }
            d = next
            if out.count > 120 { break }
        }
        return out
    }

    static func categoryBreakdown(
        txs: [(categoryId: String, amount: Double, currency: String)],
        categories: [Cat],
        toHKD: (Double, String) -> Double
    ) -> [(id: String, name: String, amount: Double)] {
        var totals: [String: Double] = [:]
        for tx in txs {
            let id = tx.categoryId.isEmpty ? "other" : tx.categoryId
            let parent = categories.first { $0.id == id }?.parentId ?? ""
            let key = parent.isEmpty ? id : parent
            totals[key, default: 0] += abs(toHKD(tx.amount, tx.currency))
        }
        return totals.sorted { $0.value > $1.value }.map { pair in
            let name = categories.first { $0.id == pair.key }.map { Copy.name($0.name, $0.nameZh) }
                ?? (Copy.zh ? "其他" : "Other")
            return (pair.key, name, pair.value)
        }
    }

    static func tripBudgetsForYear(_ trips: [Trip], year: Int) -> Double {
        let y = String(year)
        return trips.reduce(0) { sum, t in
            if t.status == "cancelled" { return sum }
            if t.start.isEmpty || t.end.isEmpty { return sum }
            if t.start.prefix(4) > y[...] || t.end.prefix(4) < y[...] { return sum }
            return sum + max(0, t.cashBudget)
        }
    }

    static func effectiveAnnualBudget(annual: Double, trips: [Trip], year: Int) -> (budget: Double, fromTrips: Bool) {
        if annual > 0 { return (annual, false) }
        let from = tripBudgetsForYear(trips, year: year)
        return (from, from > 0)
    }

    static func travelSpendYtd(
        txs: [(date: String, type: String, planned: Bool, categoryId: String, tripId: String, amount: Double, currency: String)],
        year: Int,
        travelIds: Set<String>,
        toHKD: (Double, String) -> Double
    ) -> (linked: Double, unlinked: Double, total: Double) {
        var linked = 0.0, unlinked = 0.0
        let prefix = String(year)
        for tx in txs {
            guard !tx.planned, tx.type == "expense", tx.date.hasPrefix(prefix) else { continue }
            let travelCat = !tx.categoryId.isEmpty && travelIds.contains(tx.categoryId)
            let onTrip = !tx.tripId.isEmpty
            if !travelCat && !onTrip { continue }
            let hkd = abs(toHKD(tx.amount, tx.currency))
            if onTrip { linked += hkd } else { unlinked += hkd }
        }
        return (linked, unlinked, linked + unlinked)
    }

    static func coversDate(_ trip: Trip, date: String) -> Bool {
        if trip.status == "cancelled" { return false }
        return date >= trip.start && date <= trip.end
    }

    static func statusLabel(_ status: String) -> String {
        switch status {
        case "booked": return Copy.zh ? "已訂" : "Booked"
        case "completed": return Copy.zh ? "已完" : "Done"
        case "cancelled": return Copy.zh ? "已取消" : "Cancelled"
        default: return Copy.zh ? "計劃中" : "Planning"
        }
    }

    static func phaseLabel(_ phase: TripPhase) -> String {
        switch phase {
        case .on: return Copy.zh ? "出發中" : "On trip"
        case .upcoming: return Copy.zh ? "即將出發" : "Upcoming"
        case .past: return Copy.zh ? "已完結" : "Past"
        }
    }
}
