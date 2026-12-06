import SwiftUI
import Charts

struct ReportsPage: View {
    @EnvironmentObject private var book: Book
    var body: some View {
        let _ = book.localeTick
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    PageTitle(title: Copy.zh ? "報表" : "Reports")
                    section(Copy.zh ? "資金" : "Money", [
                        ("dash", Copy.zh ? "總覽" : "Dashboard", "square.grid.2x2"),
                        ("spend", Copy.zh ? "支出" : "Spending", "receipt"),
                        ("flow", Copy.zh ? "現金流" : "Cash flow", "arrow.left.arrow.right"),
                        ("trends", Copy.zh ? "走勢" : "Trends", "chart.line.uptrend.xyaxis"),
                        ("compare", Copy.zh ? "今年對比" : "Year compare", "rectangle.split.2x1"),
                    ])
                    section(Copy.zh ? "資產" : "Worth", [
                        ("balance", Copy.zh ? "資產負債" : "Balance", "scalemass"),
                        ("deposits", Copy.zh ? "定期存款" : "Deposits", "building.columns"),
                        ("prices", Copy.zh ? "價格" : "Prices", "dollarsign.circle"),
                    ])
                    section(Copy.zh ? "長線" : "Long term", [
                        ("yearly", Copy.zh ? "年度推算" : "Yearly projection", "calendar"),
                        ("living", Copy.zh ? "生活" : "Living", "house"),
                        ("travel", Copy.zh ? "旅程" : "Travel", "airplane"),
                        ("retire", Copy.zh ? "退休" : "Retirement", "sunset"),
                    ])
                }
                .padding(.bottom, 24)
            }
            .background(Ink.background)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { id in
                ReportDetail(id: id)
            }
        }
    }
    private func section(_ title: String, _ items: [(String, String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
            Card {
                ForEach(Array(items.enumerated()), id: \.element.0) { index, item in
                    if index > 0 { Hairline() }
                    NavigationLink(value: item.0) {
                        HStack(spacing: 12) {
                            Image(systemName: item.2).font(.system(size: 16)).foregroundStyle(Ink.accent).frame(width: 22)
                            Text(item.1).foregroundStyle(Ink.foreground)
                            Spacer()
                            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.faint)
                        }
                        .padding(.horizontal, 16).frame(minHeight: 52)
                    }
                }
            }
        }
    }
}

struct ReportDetail: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    @Environment(\.layoutMetrics) private var layout
    var id: String
    @State private var spendPreset = "month"
    @State private var spendTab = "expense"
    @State private var spendFocus = ""
    @State private var spendLeaf = ""
    @State private var spendFrom = ""
    @State private var spendTo = ""
    @State private var balanceFocus = "" // "" | assets | liab
    @State private var balanceOpenRow: WorthRow? = nil
    @State private var trendPick = ""
    @State private var flowPreset = "month"
    @State private var flowFrom = ""
    @State private var flowTo = ""
    @State private var flowDrill = ""
    @State private var compareMode = "same-stage"
    @State private var compareTab = "expense"
    @State private var compareChartPick: String? = nil
    @State private var trendWindow = 6
    @State private var openIncome = true
    @State private var openExpense = true
    @State private var editMortgage = false
    private var month: String { TodayPage.monthKey(Date()) }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button { dismiss() } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }.foregroundStyle(Ink.accent)
                    Text(title).font(.system(size: 28, weight: .bold)).lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 8)
                switch id {
                case "dash": dashboard
                case "spend": spend
                case "flow": flow
                case "trends": trends
                case "compare": compare
                case "balance": balance
                case "living": living
                case "travel": TravelHubView()
                case "deposits": DepositsReportView()
                case "prices": PricesReportView()
                case "yearly": YearlyProjectionView()
                default: RetirementReportView()
                }
            }
            .padding(.bottom, 24)
        }
        .background(Ink.background)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $balanceOpenRow) { row in
            BalanceTypeSheet(row: row, side: balanceFocus == "liab" ? "liab" : "assets")
                .environmentObject(book)
        }
    }
    private var title: String {
        switch id {
        case "dash": return Copy.zh ? "總覽" : "Dashboard"
        case "spend": return Copy.zh ? "支出" : "Spending"
        case "flow": return Copy.zh ? "現金流" : "Cash flow"
        case "trends": return Copy.zh ? "走勢" : "Trends"
        case "compare": return Copy.zh ? "今年對去年" : "This year vs last"
        case "balance": return Copy.zh ? "資產負債" : "Balance"
        case "deposits": return Copy.zh ? "定期存款" : "Deposits"
        case "prices": return Copy.zh ? "價格" : "Prices"
        case "yearly": return Copy.zh ? "年度推算" : "Yearly projection"
        case "living": return Copy.zh ? "生活" : "Living"
        case "travel": return Copy.zh ? "旅程" : "Travel"
        default: return Copy.zh ? "退休" : "Retirement"
        }
    }
    private var dashboard: some View {
        let spent = book.spent(in: month)
        let income = book.income(in: month)
        let cap = book.monthCap
        let left = cap > 0 ? cap - spent : income - spent
        let save = income > 0 ? (income - spent) / income : 0
        let today = TodayPage.dayKey(Date())
        let ytdMonths = (1...(Int(today.dropFirst(5).prefix(2)) ?? 1)).map { String(format: "%@-%02d", String(today.prefix(4)), $0) }
        let ytdIncome = ytdMonths.reduce(0.0) { $0 + book.income(in: $1) }
        let ytdSpent = ytdMonths.reduce(0.0) { $0 + book.spent(in: $1) }
        let saveY = ytdIncome > 0 ? (ytdIncome - ytdSpent) / ytdIncome : 0
        let next14 = dashboardNext14(today: today)
        let after = left - next14
        let travelIds = Set(book.categories.filter {
            let n = ($0.name + " " + $0.nameZh).lowercased()
            return n.contains("旅") || n.contains("travel") || n.contains("trip") || $0.id.contains("travel")
        }.flatMap { cat in [cat.id] + book.categories.filter { $0.parentId == cat.id }.map(\.id) })
        let year = String(today.prefix(4))
        let travelYtd = book.transactions.filter {
            !$0.planned && $0.type == "expense" && $0.date.hasPrefix(year) && travelIds.contains($0.categoryId)
        }.reduce(0.0) { $0 + book.toHKD($1.amount, $1.currency) }
        let travelBudget = book.annualTravelBudget
        return VStack(spacing: 12) {
            Card {
                VStack(alignment: .leading, spacing: 4) {
                    Text((cap > 0 ? (Copy.zh ? "尚可花" : "Left to spend") : (Copy.zh ? "收入減開支" : "Income left")) + " · " + month)
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.accent)
                    Text((left >= 0 ? "+" : "−") + Copy.money(abs(left), "HKD"))
                        .font(.system(size: 32, weight: .semibold)).monospacedDigit()
                        .foregroundStyle(left >= 0 ? Ink.income : Ink.expense)
                    if next14 > 0.5 {
                        Text((Copy.zh ? "扣未來 14 日承諾後 " : "After next 14d commitments ") + ((after >= 0 ? "+" : "−") + Copy.money(abs(after), "HKD")))
                            .font(.system(size: 11)).foregroundStyle(Ink.muted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                Hairline()
                dashRow(Copy.zh ? "本月開支" : "Spent this month", cap > 0 ? "\(Copy.money(spent, "HKD")) / \(Copy.money(cap, "HKD"))" : Copy.money(spent, "HKD"))
                dashRow(Copy.zh ? "未來 14 日承諾" : "Next 14 days", Copy.money(next14, "HKD"))
                dashRow(Copy.zh ? "本月收入" : "Income this month", Copy.money(income, "HKD"))
                dashRow(Copy.zh ? "淨資產" : "Net worth", Copy.money(book.netWorth(), "HKD"))
                dashRow(Copy.zh ? "本月儲蓄率" : "Saved this month", income > 0 ? String(format: "%.0f%%", save * 100) : "—")
                dashRow(Copy.zh ? "今年至今儲蓄率" : "YTD savings rate", ytdIncome > 0 ? String(format: "%.0f%%", saveY * 100) : "—")
                dashRow(Copy.zh ? "可真正退休" : "Can truly retire", dashboardRetireLabel(book.earliestRetire()))
                if travelBudget > 0 {
                    dashRow(Copy.zh ? "今年旅費" : "Travel YTD", "\(Copy.money(travelYtd, "HKD")) / \(Copy.money(travelBudget, "HKD"))")
                }
            }
            Card {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Copy.zh ? "生活" : "Living").font(.system(size: 16, weight: .semibold))
                        Text(Copy.zh ? "按揭結欠" : "Mortgage outstanding").font(.system(size: 12)).foregroundStyle(Ink.muted)
                        Text(Copy.money(mortgageOutstanding, "HKD")).font(.system(size: 18, weight: .semibold)).monospacedDigit()
                    }
                    Spacer()
                    Image(systemName: "house").foregroundStyle(Ink.accent)
                }
                .padding(16)
            }
            NavigationLink(value: "travel") {
                Card {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(Copy.zh ? "旅程" : "Travel").font(.system(size: 16, weight: .semibold)).foregroundStyle(Ink.foreground)
                            Text(book.trips.first.map { Copy.name($0.name, $0.nameZh) } ?? (Copy.zh ? "未有旅程" : "No trip")).font(.system(size: 12)).foregroundStyle(Ink.muted)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(Ink.faint)
                    }
                    .padding(16)
                }
            }
            .buttonStyle(PressStyle())
        }
    }
    private func dashboardNext14(today: String) -> Double {
        let cal = Calendar.current
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "Asia/Hong_Kong")
        df.dateFormat = "yyyy-MM-dd"
        guard let start = df.date(from: today) else { return 0 }
        let end = cal.date(byAdding: .day, value: 14, to: start) ?? start
        let endKey = TodayPage.dayKey(end)
        var total = 0.0
        for row in book.rawRows("recurring") {
            let typ = (row["type"] as? String) ?? "expense"
            guard typ == "expense" else { continue }
            let next = (row["nextDate"] as? String) ?? ""
            if !next.isEmpty, next >= today, next <= endKey {
                let amt = (row["amount"] as? NSNumber)?.doubleValue ?? 0
                let ccy = (row["currency"] as? String) ?? "HKD"
                total += book.toHKD(amt, ccy)
            }
        }
        for row in book.rawRows("adhocBudgets") {
            if (row["paid"] as? Bool) == true { continue }
            let when = (row["date"] as? String) ?? (row["month"] as? String) ?? ""
            let day: String = {
                if when.count >= 10 { return String(when.prefix(10)) }
                if when.count == 7 { return when + "-01" }
                return ""
            }()
            guard !day.isEmpty, day >= today, day <= endKey else { continue }
            let amt = (row["amount"] as? NSNumber)?.doubleValue ?? 0
            let ccy = (row["currency"] as? String) ?? "HKD"
            total += book.toHKD(amt, ccy)
        }
        return total
    }
    private var mortgageOutstanding: Double {
        book.rawRows("mortgage").reduce(0) { $0 + (($1["outstanding"] as? NSNumber)?.doubleValue ?? 0) }
    }
    private func dashboardRetireLabel(_ r: EarliestRetire) -> String {
        switch r.kind {
        case .already: return Copy.zh ? "而家可以" : "Already"
        case .found: return Copy.zh ? "\(Int(r.age ?? 0)) 歲" : "Age \(Int(r.age ?? 0))"
        case .never: return Copy.zh ? "計劃內未夠" : "Not enough"
        case .unknown: return Copy.zh ? "未設定" : "Not set"
        }
    }
    private func dashRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.system(size: 13)).foregroundStyle(Ink.muted)
            Spacer()
            Text(value).font(.system(size: 15, weight: .semibold)).monospacedDigit().foregroundStyle(Ink.foreground)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 44)
    }
    private var spend: some View {
        let rows = spendRows
        let total = rows.reduce(0) { $0 + $1.1 }
        let income = periodSum("income")
        let expense = periodSum("expense")
        return VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach([
                        ("month", Copy.zh ? "本月" : "This month"),
                        ("last", Copy.zh ? "上月" : "Last month"),
                        ("year", Copy.zh ? "今年" : "This year"),
                        ("lastYear", Copy.zh ? "去年" : "Last year"),
                        ("custom", Copy.zh ? "自訂" : "Custom"),
                        ("all", Copy.zh ? "全部" : "All"),
                    ], id: \.0) { item in
                        Button { spendPreset = item.0; spendFocus = "" } label: {
                            Text(item.1)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(spendPreset == item.0 ? Color.white : Ink.foreground)
                                .padding(.horizontal, 12)
                                .frame(height: 36)
                                .background(spendPreset == item.0 ? Ink.accent : Ink.elevated)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(.horizontal, 16)
            }
            HStack(spacing: 0) {
                ForEach([("expense", Copy.zh ? "支出" : "Expense"), ("income", Copy.zh ? "收入" : "Income"), ("both", Copy.zh ? "合計" : "Both")], id: \.0) { item in
                    Button { spendTab = item.0; spendFocus = "" } label: {
                        Text(item.1)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(spendTab == item.0 ? Ink.foreground : Ink.muted)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(spendTab == item.0 ? Ink.background : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(4)
            .background(Ink.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.horizontal, 16)
            if spendPreset == "custom" {
                HStack(spacing: 8) {
                    TextField(Copy.zh ? "由 (YYYY-MM-DD)" : "From (YYYY-MM-DD)", text: $spendFrom)
                        .textFieldStyle(.roundedBorder)
                    TextField(Copy.zh ? "至" : "To", text: $spendTo)
                        .textFieldStyle(.roundedBorder)
                }
                .padding(.horizontal, 16)
            }
            Card {
                spendStat(Copy.zh ? "收入" : "Income", Copy.money(income, "HKD"), Ink.income)
                Hairline()
                spendStat(Copy.zh ? "支出" : "Expense", Copy.money(expense, "HKD"), Ink.expense)
                Hairline()
                spendStat(Copy.zh ? "淨額" : "Net", (income - expense >= 0 ? "+" : "−") + Copy.money(abs(income - expense), "HKD"), income - expense >= 0 ? Ink.income : Ink.expense)
            }
            ZStack {
                Donut(slices: rows.map { ($0.1, $0.2) }).frame(width: 220, height: 220)
                VStack(spacing: 2) {
                    Text(Copy.money(total, "HKD")).font(.system(size: 13, weight: .semibold)).monospacedDigit().multilineTextAlignment(.center)
                    Text(spendFocus.isEmpty ? (spendTab == "income" ? (Copy.zh ? "收入" : "Income") : (Copy.zh ? "支出" : "Expense")) : (book.categories.first { $0.id == spendFocus }.map { Copy.name($0.name, $0.nameZh) } ?? ""))
                        .font(.system(size: 11)).foregroundStyle(Ink.muted)
                }
                .frame(width: 110)
            }
            .frame(maxWidth: .infinity)
            if !spendFocus.isEmpty {
                Button { spendFocus = ""; spendLeaf = "" } label: {
                    HStack(spacing: 4) { Image(systemName: "chevron.left"); Text(Copy.zh ? "返回" : "Back") }
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.accent)
                }
                .padding(.horizontal, 20)
            }
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, slice in
                    if index > 0 { Hairline() }
                    Button { openSpend(slice.3) } label: {
                        HStack(spacing: 10) {
                            Circle().fill(slice.2).frame(width: 10, height: 10)
                            Text(slice.0).foregroundStyle(Ink.foreground).lineLimit(1)
                            Spacer()
                            Text(Copy.money(slice.1, "HKD")).monospacedDigit().foregroundStyle(Ink.muted)
                            Text(total > 0 ? "\(Int((slice.1 / total * 100).rounded()))%" : "")
                                .font(.system(size: 12)).foregroundStyle(Ink.faint).frame(width: 36, alignment: .trailing)
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.faint)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 48)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .background(Ink.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, 16)
            if !spendLeaf.isEmpty {
                Text(Copy.zh ? "呢個分類嘅交易" : "Transactions in this category")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Ink.muted)
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                let txs = spendTransactions
                if txs.isEmpty {
                    Text(Copy.zh ? "呢段時間未有交易" : "No transactions in this period")
                        .font(.system(size: 14))
                        .foregroundStyle(Ink.muted)
                        .padding(.horizontal, 20)
                } else {
                    Card {
                        ForEach(Array(txs.enumerated()), id: \.element.id) { index, tx in
                            if index > 0 { Hairline() }
                            NavigationLink { TxDetail(tx: tx) } label: { TxLine(tx: tx) }.buttonStyle(PressStyle())
                        }
                    }
                }
            }
        }
    }
    private func spendShare(_ amount: Double, _ total: Double) -> String {
        guard total > 0.005 else { return "—" }
        let pct = amount / total
        if pct < 0.005 { return Copy.zh ? "很少" : "tiny" }
        return String(format: "%.0f%%", pct * 100)
    }
    private func spendStat(_ label: String, _ value: String, _ tone: Color) -> some View {
        HStack {
            Text(label).foregroundStyle(Ink.muted)
            Spacer()
            Text(value).font(.system(size: 15, weight: .semibold)).monospacedDigit().foregroundStyle(tone)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 44)
    }
    private func openSpend(_ id: String) {
        if spendFocus.isEmpty && book.categories.contains(where: { $0.parentId == id }) {
            spendFocus = id
            spendLeaf = ""
        } else {
            spendLeaf = spendLeaf == id ? "" : id
        }
    }
    private var spendTransactions: [Txn] {
        let bounds = spendBounds
        let ids = Set(book.categories.filter { $0.id == spendLeaf || $0.parentId == spendLeaf }.map(\.id) + [spendLeaf])
        return book.transactions.filter { tx in
            !tx.planned && inSpend(tx) && ids.contains(tx.categoryId) && (bounds.0.isEmpty || (tx.date >= bounds.0 && tx.date <= bounds.1))
        }.sorted { $0.date > $1.date }
    }
    private var spendRows: [(String, Double, Color, String)] {
        let bounds = spendBounds
        var totals: [String: Double] = [:]
        for tx in book.transactions where !tx.planned && inSpend(tx) && (bounds.0.isEmpty || (tx.date >= bounds.0 && tx.date <= bounds.1)) {
            let id = tx.categoryId.isEmpty ? "other" : tx.categoryId
            totals[id, default: 0] += book.toHKD(tx.amount, tx.currency)
        }
        if spendFocus.isEmpty {
            var rolled: [String: Double] = [:]
            for (id, value) in totals {
                let parent = book.categories.first { $0.id == id }?.parentId ?? ""
                let key = parent.isEmpty ? id : parent
                rolled[key, default: 0] += value
            }
            totals = rolled
        } else {
            totals = totals.filter { id, _ in
                id == spendFocus || book.categories.first { $0.id == id }?.parentId == spendFocus
            }
        }
        return totals.sorted { $0.value > $1.value }.enumerated().map { index, pair in
            let name = book.categories.first { $0.id == pair.key }.map { Copy.name($0.name, $0.nameZh) } ?? (Copy.zh ? "其他" : "Other")
            return (name, pair.value, Ink.chart[index % Ink.chart.count], pair.key)
        }
    }
    private func inSpend(_ tx: Txn) -> Bool {
        if spendTab == "income" { return tx.type == "income" }
        if spendTab == "both" { return tx.type == "income" || tx.type == "expense" }
        return tx.type == "expense"
    }
    private func periodSum(_ type: String) -> Double {
        let bounds = spendBounds
        return book.transactions.filter { tx in
            !tx.planned && tx.type == type && (bounds.0.isEmpty || (tx.date >= bounds.0 && tx.date <= bounds.1))
        }.reduce(0) { $0 + book.toHKD($1.amount, $1.currency) }
    }
    private var spendBounds: (String, String) {
        let today = TodayPage.dayKey(Date())
        let year = Int(today.prefix(4)) ?? 2026
        let month = Int(today.dropFirst(5).prefix(2)) ?? 1
        switch spendPreset {
        case "last":
            let prevYear = month == 1 ? year - 1 : year
            let prevMonth = month == 1 ? 12 : month - 1
            let key = String(format: "%04d-%02d", prevYear, prevMonth)
            return (key + "-01", key + "-31")
        case "year": return ("\(year)-01-01", "\(year)-12-31")
        case "lastYear": return ("\(year - 1)-01-01", "\(year - 1)-12-31")
        case "all": return ("", "")
        case "custom":
            let a = spendFrom.trimmingCharacters(in: .whitespaces)
            let b = spendTo.trimmingCharacters(in: .whitespaces)
            if a.count >= 10, b.count >= 10 { return (String(a.prefix(10)), String(b.prefix(10))) }
            return ReportSeriesCalc.bounds(preset: "custom", today: today, customFrom: spendFrom, customTo: spendTo)
        default:
            let key = String(today.prefix(7))
            return (key + "-01", key + "-31")
        }
    }
    private var flow: some View {
        let today = TodayPage.dayKey(Date())
        let range = ReportSeriesCalc.bounds(preset: flowPreset, today: today, customFrom: flowFrom, customTo: flowTo)
        let txs = book.transactions.map {
            (date: $0.date, type: $0.type, amount: $0.amount, currency: $0.currency, planned: $0.planned, categoryId: $0.categoryId)
        }
        let totals = ReportSeriesCalc.periodTotals(txs: txs, categories: book.categories, from: range.0, to: range.1) { book.toHKD($0, $1) }
        let drillRows: [(String, Double)] = {
            if flowDrill.isEmpty { return [] }
            var m: [String: Double] = [:]
            for tx in book.transactions where !tx.planned && tx.type == "expense" && ReportSeriesCalc.contains(tx.date, range) {
                let id = tx.categoryId
                let parent = book.categories.first { $0.id == id }?.parentId ?? ""
                let top = parent.isEmpty ? id : parent
                guard top == flowDrill || id == flowDrill else { continue }
                let key = id
                m[key, default: 0] += book.toHKD(tx.amount, tx.currency)
            }
            return m.sorted { $0.value > $1.value }.prefix(8).map { pair in
                let name = book.categories.first { $0.id == pair.key }.map { Copy.name($0.name, $0.nameZh) } ?? pair.key
                return (name, pair.value)
            }
        }()
        return VStack(alignment: .leading, spacing: 12) {
            Card {
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Copy.zh ? "開始" : "Start").font(.system(size: 11)).foregroundStyle(Ink.muted)
                        if flowPreset == "custom" {
                            TextField("yyyy-MM-dd", text: $flowFrom)
                                .textInputAutocapitalization(.never)
                                .font(.system(size: 14, weight: .medium))
                        } else {
                            Text(shortDate(range.0)).font(.system(size: 14, weight: .medium))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    Rectangle().fill(Ink.line).frame(width: 1).padding(.vertical, 8)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Copy.zh ? "結束" : "End").font(.system(size: 11)).foregroundStyle(Ink.muted)
                        if flowPreset == "custom" {
                            TextField("yyyy-MM-dd", text: $flowTo)
                                .textInputAutocapitalization(.never)
                                .font(.system(size: 14, weight: .medium))
                        } else {
                            Text(shortDate(range.1.isEmpty ? TodayPage.dayKey(Date()) : range.1)).font(.system(size: 14, weight: .medium))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                }
            }
            periodChips($flowPreset)
            statLine(Copy.zh ? "總開支" : "Total spend", Copy.money(totals.expense, "HKD"), Ink.foreground)
            statLine(totals.net < 0 ? (Copy.zh ? "淨逆差" : "Net deficit") : (Copy.zh ? "淨盈餘" : "Net surplus"), (totals.net >= 0 ? "+" : "−") + Copy.money(abs(totals.net), "HKD"), totals.net >= 0 ? Ink.income : Ink.expense)
            VStack(alignment: .leading, spacing: 4) {
                statLine(Copy.zh ? "儲蓄率" : "Savings rate", totals.savingsRate.map { String(format: "%.0f%%", $0 * 100) } ?? "—", (totals.savingsRate ?? 0) >= 0 ? Ink.income : Ink.expense)
                if totals.savingsRate == nil && totals.expense > 0.005 {
                    Text(Copy.zh ? "呢段時間未有收入，儲蓄率唔顯示。" : "No income in this period, so savings rate is blank.")
                        .font(.system(size: 11)).foregroundStyle(Ink.faint).padding(.horizontal, 20)
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(Copy.zh ? "收入" : "Income").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.income)
                        Spacer()
                        Text(Copy.zh ? "開支／儲蓄" : "Spend / save").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.muted)
                    }
                    .padding(.horizontal, 16).padding(.top, 12)
                    FlowRibbon(income: totals.income, spent: totals.expense).frame(height: 180).padding(.horizontal, 16).padding(.bottom, 12)
                }
            }
            fold(Copy.zh ? "收入來源" : "Income sources", Copy.money(totals.income, "HKD"), open: $openIncome, rows: totals.incomeRows.map { ($0.name, $0.amount) })
            VStack(spacing: 0) {
                Button { openExpense.toggle() } label: {
                    HStack {
                        Text(Copy.zh ? "開支分類" : "Expense categories").foregroundStyle(Ink.foreground)
                        Spacer()
                        Text(Copy.money(totals.expense, "HKD")).fontWeight(.semibold).monospacedDigit()
                        Image(systemName: "chevron.down").rotationEffect(.degrees(openExpense ? 180 : 0)).foregroundStyle(Ink.faint)
                    }
                    .padding(.horizontal, 16).frame(minHeight: 48)
                }
                .buttonStyle(PressStyle())
                if openExpense {
                    ForEach(Array(totals.expenseRows.enumerated()), id: \.offset) { _, row in
                        Button {
                            flowDrill = flowDrill == row.id ? "" : row.id
                        } label: {
                            HStack {
                                Text(row.name).foregroundStyle(flowDrill == row.id ? Ink.accent : Ink.muted)
                                Spacer()
                                Text(Copy.money(row.amount, "HKD")).monospacedDigit().foregroundStyle(Ink.foreground)
                                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.faint)
                            }
                            .font(.system(size: 14))
                            .padding(.horizontal, 28)
                            .frame(minHeight: 36)
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
            .background(Ink.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.horizontal, 16)
            if !flowDrill.isEmpty {
                Text(Copy.zh ? "分類明細" : "Category drill")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
                Card {
                    ForEach(Array(drillRows.enumerated()), id: \.offset) { i, row in
                        if i > 0 { Hairline() }
                        HStack {
                            Text(row.0)
                            Spacer()
                            Text(Copy.money(row.1, "HKD")).monospacedDigit().foregroundStyle(Ink.muted)
                        }
                        .padding(.horizontal, 16).frame(minHeight: 40)
                    }
                    if drillRows.isEmpty {
                        Text(Copy.zh ? "未有明細" : "No detail").foregroundStyle(Ink.muted).padding(16)
                    }
                }
            }
            flowMonthSeries
        }
    }
    private var flowMonthSeries: some View {
        let series = ReportSeriesCalc.monthsBack(6, income: { book.income(in: $0) }, spent: { book.spent(in: $0) })
        return Card {
            Text(Copy.zh ? "近 6 個月" : "Last 6 months").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 16).padding(.top, 12)
            ForEach(series, id: \.key) { pt in
                Hairline()
                HStack {
                    Text(pt.label).frame(width: 36, alignment: .leading).foregroundStyle(Ink.muted)
                    Text(Copy.money(pt.income, "HKD")).frame(maxWidth: .infinity, alignment: .trailing).foregroundStyle(Ink.income).monospacedDigit()
                    Text(Copy.money(pt.expense, "HKD")).frame(maxWidth: .infinity, alignment: .trailing).foregroundStyle(Ink.expense).monospacedDigit()
                    Text((pt.net >= 0 ? "+" : "−") + Copy.money(abs(pt.net), "HKD")).frame(maxWidth: .infinity, alignment: .trailing).foregroundStyle(pt.net >= 0 ? Ink.income : Ink.expense).monospacedDigit()
                }
                .font(.system(size: 13)).padding(.horizontal, 16).frame(minHeight: 36)
            }
        }
    }
    private func periodChips(_ preset: Binding<String>) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach([
                    ("month", Copy.zh ? "本月" : "This month"),
                    ("last", Copy.zh ? "上月" : "Last month"),
                    ("year", Copy.zh ? "今年" : "This year"),
                    ("lastYear", Copy.zh ? "去年" : "Last year"),
                    ("custom", Copy.zh ? "自訂" : "Custom"),
                    ("all", Copy.zh ? "全部" : "All"),
                ], id: \.0) { item in
                    Button { preset.wrappedValue = item.0 } label: {
                        Text(item.1)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(preset.wrappedValue == item.0 ? Color.white : Ink.foreground)
                            .padding(.horizontal, 12)
                            .frame(height: 36)
                            .background(preset.wrappedValue == item.0 ? Ink.accent : Ink.elevated)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, 16)
        }
    }
    private func statLine(_ label: String, _ value: String, _ tone: Color) -> some View {
        HStack {
            Text(label).font(.system(size: 13)).foregroundStyle(Ink.muted)
            Spacer()
            Text(value).font(.system(size: 16, weight: .semibold)).monospacedDigit().foregroundStyle(tone)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 48)
        .background(Ink.elevated)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 16)
    }
    private func fold(_ title: String, _ total: String, open: Binding<Bool>, rows: [(String, Double)]) -> some View {
        VStack(spacing: 0) {
            Button { open.wrappedValue.toggle() } label: {
                HStack {
                    Text(title).foregroundStyle(Ink.foreground)
                    Spacer()
                    Text(total).fontWeight(.semibold).monospacedDigit()
                    Image(systemName: "chevron.down").rotationEffect(.degrees(open.wrappedValue ? 180 : 0)).foregroundStyle(Ink.faint)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 48)
            }
            .buttonStyle(PressStyle())
            if open.wrappedValue {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack {
                        Text(row.0).foregroundStyle(Ink.muted)
                        Spacer()
                        Text(Copy.money(row.1, "HKD")).monospacedDigit()
                    }
                    .font(.system(size: 14))
                    .padding(.horizontal, 28)
                    .frame(minHeight: 36)
                }
            }
        }
        .background(Ink.elevated)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 16)
    }
    private func shortDate(_ iso: String) -> String {
        guard iso.count >= 10 else { return iso.isEmpty ? "—" : iso }
        let y = String(iso.prefix(4))
        let m = String(iso.dropFirst(5).prefix(2))
        let d = String(iso.dropFirst(8).prefix(2))
        if Copy.zh { return "\(Int(y) ?? 0)年\(Int(m) ?? 0)月\(Int(d) ?? 0)日" }
        return "\(y)-\(m)-\(d)"
    }
    private func bounds(_ preset: String) -> (String, String) {
        ReportSeriesCalc.bounds(preset: preset, today: TodayPage.dayKey(Date()), customFrom: flowFrom, customTo: flowTo)
    }
    private func contains(_ date: String, _ bounds: (String, String)) -> Bool {
        ReportSeriesCalc.contains(date, bounds)
    }
    private var trends: some View {
        let months = (0..<trendWindow).reversed().compactMap { offset -> (String, String, Double, Double, Double)? in
            let cal = Calendar.current
            guard let date = cal.date(byAdding: .month, value: -offset, to: Date()) else { return nil }
            let key = TodayPage.monthKey(date)
            let income = book.income(in: key)
            let spent = book.spent(in: key)
            return (key, String(key.suffix(2)), income, spent, income - spent)
        }
        let chartRows = months.map { ($0.1, $0.2, $0.3, $0.4) }
        let last = months.last?.3 ?? 0
        let avg = months.isEmpty ? 0 : months.reduce(0) { $0 + $1.3 } / Double(months.count)
        let lastInc = months.last?.2 ?? 0
        let rate: Double? = lastInc > 0 ? (lastInc - last) / lastInc : nil
        let half = max(1, months.count / 2)
        let firstHalf = months.prefix(half)
        let secondHalf = months.suffix(half)
        let avg1 = firstHalf.isEmpty ? 0 : firstHalf.reduce(0) { $0 + $1.3 } / Double(firstHalf.count)
        let avg2 = secondHalf.isEmpty ? 0 : secondHalf.reduce(0) { $0 + $1.3 } / Double(secondHalf.count)
        let growth = avg1 > 0 ? (avg2 - avg1) / avg1 : 0
        let pick = trendPick.isEmpty ? (months.last?.0 ?? "") : trendPick
        let pickSpent = months.first { $0.0 == pick }?.3 ?? last
        let movers = trendMovers(first: Array(firstHalf.map(\.0)), second: Array(secondHalf.map(\.0)))
        let peak = trendPeakDay(month: pick.isEmpty ? TodayPage.monthKey(Date()) : pick)
        return VStack(alignment: .leading, spacing: 12) {
            Text(Copy.zh ? "月開支走勢；點月份睇分類。下半段對上半段係窗口變化。" : "Monthly spend trend. Tap a month for categories. Window change compares second half to first.")
                .font(.system(size: 12)).foregroundStyle(Ink.muted).padding(.horizontal, 16)
            HStack(spacing: 8) {
                ForEach([3, 6, 12], id: \.self) { n in
                    Button { trendWindow = n } label: {
                        Text(Copy.zh ? "\(n) 個月" : "\(n) months")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(trendWindow == n ? Color.white : Ink.foreground)
                            .padding(.horizontal, 12)
                            .frame(height: 36)
                            .background(trendWindow == n ? Ink.accent : Ink.elevated)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, 16)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                miniStat(Copy.zh ? "平均開支" : "Avg spend", Copy.money(avg, "HKD"), Ink.foreground)
                miniStat(Copy.zh ? "最近一個月" : "Latest month", Copy.money(last, "HKD"), Ink.foreground)
                miniStat(Copy.zh ? "窗口變化" : "Window change", String(format: "%@%.0f%%", growth >= 0 ? "+" : "−", abs(growth) * 100), growth <= 0 ? Ink.income : Ink.expense)
                miniStat(Copy.zh ? "高峰日" : "Peak day", peak.0.isEmpty ? "—" : "\(peak.0.suffix(5)) · \(Copy.money(peak.1, "HKD"))", Ink.muted)
            }
            .padding(.horizontal, 16)
            Card { TrendChart(rows: chartRows).frame(height: 220).padding(16) }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(months, id: \.0) { row in
                        Button { trendPick = row.0 } label: {
                            Text(row.1)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(pick == row.0 ? Color.white : Ink.foreground)
                                .padding(.horizontal, 10)
                                .frame(height: 32)
                                .background(pick == row.0 ? Ink.accent : Ink.elevated)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(.horizontal, 16)
            }
            if !pick.isEmpty {
                Text((Copy.zh ? "\(pick) 開支 " : "\(pick) spend ") + Copy.money(pickSpent, "HKD"))
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 20)
                let pickCats = trendCategoryTotals(from: pick + "-01", to: pick + "-31").prefix(5)
                Card {
                    ForEach(Array(pickCats.enumerated()), id: \.offset) { index, row in
                        if index > 0 { Hairline() }
                        HStack {
                            Text(row.0).foregroundStyle(Ink.foreground)
                            Spacer()
                            Text(Copy.money(row.1, "HKD")).monospacedDigit()
                        }
                        .padding(.horizontal, 16).frame(minHeight: 40)
                    }
                }
            }
            statLine(Copy.zh ? "最近儲蓄率" : "Latest savings rate", rate.map { String(format: "%.0f%%", $0 * 100) } ?? "—", (rate ?? 0) >= 0 ? Ink.income : Ink.expense)
            if !movers.isEmpty {
                Text(Copy.zh ? "分類增減（窗口前後半）" : "Category movers (window halves)")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
                Card {
                    ForEach(Array(movers.enumerated()), id: \.offset) { index, row in
                        if index > 0 { Hairline() }
                        HStack {
                            Text(row.name).foregroundStyle(Ink.foreground)
                            Spacer()
                            Text((row.delta >= 0 ? "+" : "−") + Copy.money(abs(row.delta), "HKD"))
                                .foregroundStyle(row.delta > 0 ? Ink.expense : Ink.income)
                                .monospacedDigit()
                            Text(String(format: "%@%.0f%%", row.growth >= 0 ? "+" : "−", abs(row.growth) * 100))
                                .font(.system(size: 12)).foregroundStyle(Ink.muted).frame(width: 52, alignment: .trailing)
                        }
                        .padding(.horizontal, 16).frame(minHeight: 44)
                    }
                }
            }
        }
    }
    private struct TrendMover: Equatable {
        var name: String
        var delta: Double
        var growth: Double
    }
    private func miniStat(_ label: String, _ value: String, _ tone: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.system(size: 11)).foregroundStyle(Ink.muted)
            Text(value).font(.system(size: 15, weight: .semibold)).foregroundStyle(tone).monospacedDigit().lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Ink.elevated)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
    private func trendCategoryTotals(from: String, to: String) -> [(String, Double)] {
        var totals: [String: Double] = [:]
        for tx in book.transactions where !tx.planned && tx.type == "expense" && tx.date >= from && tx.date <= to {
            let id = tx.categoryId
            let parent = book.categories.first { $0.id == id }?.parentId ?? ""
            let key = parent.isEmpty ? id : parent
            totals[key, default: 0] += book.toHKD(tx.amount, tx.currency)
        }
        return totals.sorted { $0.value > $1.value }.map { key, value in
            let name = book.categories.first { $0.id == key }.map { Copy.name($0.name, $0.nameZh) } ?? (Copy.zh ? "其他" : "Other")
            return (name, value)
        }
    }
    private func trendMovers(first: [String], second: [String]) -> [TrendMover] {
        guard let f0 = first.first, let f1 = first.last, let s0 = second.first, let s1 = second.last else { return [] }
        let prev = Dictionary(uniqueKeysWithValues: trendCategoryTotals(from: f0 + "-01", to: f1 + "-31"))
        let now = Dictionary(uniqueKeysWithValues: trendCategoryTotals(from: s0 + "-01", to: s1 + "-31"))
        let keys = Set(prev.keys).union(now.keys)
        return keys.map { name -> TrendMover in
            let a = prev[name] ?? 0
            let b = now[name] ?? 0
            let g = a > 0 ? (b - a) / a : (b > 0 ? 1 : 0)
            return TrendMover(name: name, delta: b - a, growth: g)
        }
        .sorted { abs($0.delta) > abs($1.delta) }
        .prefix(6)
        .map { $0 }
    }
    private func trendPeakDay(month: String) -> (String, Double) {
        var daily: [String: Double] = [:]
        for tx in book.transactions where !tx.planned && tx.type == "expense" && tx.date.hasPrefix(month) {
            daily[tx.date, default: 0] += book.toHKD(tx.amount, tx.currency)
        }
        guard let peak = daily.max(by: { $0.value < $1.value }) else { return ("", 0) }
        return (peak.key, peak.value)
    }
    private func deltaLabel(_ p: Double?) -> String {
        guard let p else { return "—" }
        let sign = p >= 0 ? "+" : "−"
        return "\(sign)\(String(format: "%.0f", abs(p) * 100))%"
    }
    private func yoyLabel(_ yoy: Double) -> String {
        let sign = yoy >= 0 ? "+" : "−"
        let pct = String(format: "%.1f", abs(yoy) * 100)
        return Copy.zh ? "對比去年 \(sign)\(pct)%" : "\(sign)\(pct)% vs last year"
    }
    private var compare: some View {
        let today = TodayPage.dayKey(Date())
        let year = Int(today.prefix(4)) ?? Calendar.current.component(.year, from: Date())
        let ranges = ReportSeriesCalc.yearCompareRanges(today: today, mode: compareMode)
        let series = ReportSeriesCalc.yearCompare(year: year, spent: { book.spent(in: $0) }, income: { book.income(in: $0) })
        let txs = book.transactions.map {
            (date: $0.date, type: $0.type, amount: $0.amount, currency: $0.currency, planned: $0.planned, categoryId: $0.categoryId)
        }
        let projected = compareMode == "projected-year"
        let proj: YearProjectionCompare? = {
            guard projected else { return nil }
            let result = book.yearlyProjection(year: year, today: today)
            let posted = book.transactions.map {
                (date: $0.date, type: $0.type, amount: $0.amount, currency: $0.currency, planned: $0.planned, categoryId: $0.categoryId, payee: $0.payee)
            }
            let cats = book.categories.map { (id: $0.id, name: $0.name, nameZh: $0.nameZh) }
            return ReportSeriesCalc.yearProjectionCompare(
                projection: result, year: year, lastYearPosted: posted, categories: cats
            ) { book.toHKD($0, $1) }
        }()
        let catRows = projected ? [] : ReportSeriesCalc.categoryCompare(
            txs: txs, categories: book.categories,
            thisFrom: ranges.thisFrom, thisTo: ranges.thisTo,
            lastFrom: ranges.lastFrom, lastTo: ranges.lastTo,
            tab: compareTab
        ) { book.toHKD($0, $1) }
        let thisTotal = projected
            ? (compareTab == "income" ? (proj?.thisIncome ?? 0) : (proj?.thisExpense ?? 0))
            : catRows.reduce(0) { $0 + $1.thisYear }
        let lastTotal = projected
            ? (compareTab == "income" ? (proj?.lastIncome ?? 0) : (proj?.lastExpense ?? 0))
            : catRows.reduce(0) { $0 + $1.lastYear }
        let yoy: Double? = lastTotal > 0 ? (thisTotal - lastTotal) / lastTotal : nil
        let thisCol = projected
            ? (Copy.zh ? "推算 \(year)" : "Projected \(year)")
            : (Copy.zh ? "今年" : "This year")
        let lastCol = projected
            ? (Copy.zh ? "去年 \(year - 1)" : "Last year \(year - 1)")
            : (Copy.zh ? "去年" : "Last year")
        let chartRows: [CompareBars.Row] = {
            if projected, let proj {
                return proj.rows.map {
                    CompareBars.Row(
                        id: $0.id,
                        label: Copy.name($0.name, $0.nameZh),
                        thisYear: $0.thisYear,
                        lastYear: $0.lastYear
                    )
                }
            }
            return Array(catRows.prefix(8)).map {
                CompareBars.Row(id: $0.id, label: $0.name, thisYear: $0.thisYear, lastYear: $0.lastYear)
            }
        }()
        return VStack(spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach([
                        ("same-stage", Copy.zh ? "同期" : "Same stage"),
                        ("full-last-year", Copy.zh ? "對全年去年" : "Full last year"),
                        ("projected-year", Copy.zh ? "全年推算" : "Projected year"),
                    ], id: \.0) { item in
                        Button { compareMode = item.0 } label: {
                            Text(item.1)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(compareMode == item.0 ? Color.white : Ink.foreground)
                                .padding(.horizontal, 12).frame(height: 36)
                                .background(compareMode == item.0 ? Ink.accent : Ink.elevated)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(.horizontal, 16)
            }
            Text(compareMode == "same-stage"
                 ? (Copy.zh ? "今年到今日 對 去年同一日" : "This year to date vs same date last year")
                 : compareMode == "full-last-year"
                 ? (Copy.zh ? "今年到今日 對 去年全年" : "This year to date vs all of last year")
                 : (Copy.zh ? "今年推算全年 對 去年全年" : "Full projected this year vs all of last year"))
                .font(.system(size: 12)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
            HStack(spacing: 0) {
                ForEach([("expense", Copy.zh ? "開支" : "Expense"), ("income", Copy.zh ? "收入" : "Income")], id: \.0) { item in
                    Button { compareTab = item.0 } label: {
                        Text(item.1)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(compareTab == item.0 ? Ink.foreground : Ink.muted)
                            .frame(maxWidth: .infinity).frame(height: 36)
                            .background(compareTab == item.0 ? Ink.background : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(4).background(Ink.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.horizontal, 16)
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Text(compareTab == "income"
                         ? (Copy.zh ? "今年收入（選取範圍）" : "This year income (range)")
                         : (Copy.zh ? "今年開支（選取範圍）" : "This year spend (range)"))
                        .font(.system(size: 12)).foregroundStyle(Ink.muted)
                    Text(Copy.money(thisTotal, "HKD")).font(.system(size: 24, weight: .bold, design: .rounded)).monospacedDigit()
                    if let yoy {
                        Text(yoyLabel(yoy))
                            .font(.system(size: 13))
                            .foregroundStyle(yoy <= 0 ? Ink.income : Ink.expense)
                    }
                    Text("\(ranges.thisFrom) → \(ranges.thisTo)  ·  \(ranges.lastFrom) → \(ranges.lastTo)")
                        .font(.system(size: 11)).foregroundStyle(Ink.faint)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
            Card {
                if chartRows.isEmpty {
                    Text(Copy.zh ? "未有交易" : "No transactions yet")
                        .font(.system(size: 14))
                        .foregroundStyle(Ink.muted)
                        .frame(maxWidth: .infinity)
                        .padding(24)
                } else {
                    CompareBars(
                        rows: chartRows,
                        thisLabel: thisCol,
                        lastLabel: lastCol,
                        selectedId: $compareChartPick
                    )
                    .frame(height: 240)
                    .padding(16)
                }
            }
            .onChange(of: compareMode) { _, _ in compareChartPick = nil }
            .onChange(of: compareTab) { _, _ in compareChartPick = nil }
            Text(Copy.zh ? "「—」代表去年冇基數（今年先有）。" : "“—” means no last-year base for that row (new this year).")
                .font(.system(size: 11))
                .foregroundStyle(Ink.faint)
                .padding(.horizontal, 20)
            Card {
                Text(projected
                     ? (Copy.zh ? "推算對比（薪金／其他／利息／開支／儲蓄）" : "Projection compare (salary / other / interest / spend / saving)")
                     : (Copy.zh ? "分類對比" : "Category compare"))
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted)
                    .padding(.horizontal, 16).padding(.top, 12)
                if projected, let proj {
                    ForEach(Array(proj.rows.enumerated()), id: \.element.id) { i, row in
                        Hairline()
                        HStack {
                            Text(Copy.name(row.name, row.nameZh)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                            Text(Copy.money(row.lastYear, "HKD")).frame(width: 72, alignment: .trailing).foregroundStyle(Ink.faint).monospacedDigit()
                            Text(Copy.money(row.thisYear, "HKD")).frame(width: 72, alignment: .trailing).monospacedDigit()
                            Text(deltaLabel(row.pct))
                                .frame(width: 48, alignment: .trailing)
                                .font(.system(size: 12))
                                .foregroundStyle((row.pct ?? 0) > 0 ? Ink.expense : Ink.income)
                        }
                        .font(.system(size: 13)).padding(.horizontal, 16).frame(minHeight: 40)
                    }
                } else {
                    ForEach(Array(catRows.prefix(10).enumerated()), id: \.offset) { i, row in
                        Hairline()
                        HStack {
                            Text(row.name).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                            Text(Copy.money(row.lastYear, "HKD")).frame(width: 72, alignment: .trailing).foregroundStyle(Ink.faint).monospacedDigit()
                            Text(Copy.money(row.thisYear, "HKD")).frame(width: 72, alignment: .trailing).monospacedDigit()
                            Text(deltaLabel(row.pct))
                                .frame(width: 48, alignment: .trailing)
                                .font(.system(size: 12))
                                .foregroundStyle((row.pct ?? 0) > 0 ? Ink.expense : Ink.income)
                        }
                        .font(.system(size: 13)).padding(.horizontal, 16).frame(minHeight: 40)
                    }
                }
            }
            Card {
                HStack {
                    Text("").frame(width: 28)
                    Text(Copy.zh ? "去年" : "Last").frame(maxWidth: .infinity, alignment: .trailing).foregroundStyle(Ink.faint)
                    Text(Copy.zh ? "今年" : "This").frame(maxWidth: .infinity, alignment: .trailing).foregroundStyle(Ink.foreground)
                    Text("%").frame(width: 52, alignment: .trailing).foregroundStyle(Ink.muted)
                }
                .font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 16).padding(.top, 8)
                ForEach(series, id: \.month) { row in
                    Hairline()
                    HStack {
                        Text("\(row.month)").frame(width: 28, alignment: .leading).foregroundStyle(Ink.muted)
                        Text(Copy.money(compareTab == "income" ? row.lastInc : row.lastExp, "HKD")).frame(maxWidth: .infinity, alignment: .trailing).foregroundStyle(Ink.faint).monospacedDigit()
                        Text(Copy.money(compareTab == "income" ? row.thisInc : row.thisExp, "HKD")).frame(maxWidth: .infinity, alignment: .trailing).foregroundStyle(Ink.foreground).monospacedDigit()
                        Text(deltaLabel(compareMonthPct(row)))
                            .frame(width: 52, alignment: .trailing)
                            .font(.system(size: 12))
                            .foregroundStyle((compareMonthPct(row) ?? 0) > 0 ? Ink.expense : Ink.income)
                    }
                    .font(.system(size: 14)).padding(.horizontal, 16).frame(minHeight: 40)
                }
            }
        }
    }
    private func compareMonthPct(_ row: YearCompareModeRow) -> Double? {
        let last = compareTab == "income" ? row.lastInc : row.lastExp
        let thisY = compareTab == "income" ? row.thisInc : row.thisExp
        return last > 0 ? (thisY - last) / last : nil
    }
    private var balance: some View {
        let nw = book.netWorthPartsIncludingOutsideDeposits()
        let parts = book.netWorthBreakdown()
        let investable = book.investableNow()
        let debtRatio: Double? = nw.assets > 0 ? nw.liab / nw.assets : nil
        let typed: [WorthRow] = balanceFocus == "assets" ? parts.assets : (balanceFocus == "liab" ? parts.liabilities : [])
        let rootRows: [(id: String, name: String, value: Double, color: Color)] = [
            (id: "assets", name: Copy.zh ? "總資產" : "Assets", value: max(0, nw.assets), color: Ink.chart[0]),
            (id: "liab", name: Copy.zh ? "總負債" : "Liabilities", value: max(0, nw.liab), color: Ink.chart[1]),
        ].filter { $0.value > 0 }
        let typedRows: [(id: String, name: String, value: Double, color: Color)] = typed.enumerated().map { i, r in
            let name = r.id == "deposits"
                ? Copy.name(r.label, r.labelZh)
                : Copy.accountTypeTitle(r.type)
            return (id: r.id, name: name, value: r.amount, color: Ink.chart[i % Ink.chart.count])
        }
        let chartRows = balanceFocus.isEmpty ? rootRows : typedRows
        let listDenom = balanceFocus.isEmpty ? (nw.assets + nw.liab) : (balanceFocus == "assets" ? nw.assets : nw.liab)
        let centerValue = balanceFocus.isEmpty ? nw.net : (balanceFocus == "assets" ? nw.assets : nw.liab)
        let centerLabel = balanceFocus.isEmpty
            ? (Copy.zh ? "淨資產" : "Net worth")
            : (balanceFocus == "assets" ? (Copy.zh ? "總資產" : "Assets") : (Copy.zh ? "總負債" : "Liabilities"))
        return VStack(spacing: 12) {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    Text(Copy.zh ? "淨資產" : "Net worth")
                        .font(.system(size: 12))
                        .foregroundStyle(Ink.muted)
                    Text(Copy.money(nw.net, "HKD"))
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Ink.foreground)
                    Text(debtRatioText(debtRatio))
                    .font(.system(size: 12))
                    .foregroundStyle(Ink.muted)
                    HStack(spacing: 8) {
                        balanceSideTile(
                            title: Copy.zh ? "總資產" : "Assets",
                            amount: nw.assets,
                            tone: .assets,
                            selected: balanceFocus == "assets"
                        ) {
                            pickBalanceSide("assets")
                        }
                        balanceSideTile(
                            title: Copy.zh ? "總負債" : "Liabilities",
                            amount: nw.liab,
                            tone: .liab,
                            selected: balanceFocus == "liab"
                        ) {
                            pickBalanceSide("liab")
                        }
                    }
                    Text(
                        (Copy.zh ? "可投資 \(Copy.money(investable, "HKD"))" : "Investable \(Copy.money(investable, "HKD"))")
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(Ink.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Ink.background)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }

            if !balanceFocus.isEmpty {
                HStack(spacing: 8) {
                    Button {
                        balanceFocus = ""
                        balanceOpenRow = nil
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Ink.accent)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(PressStyle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(centerLabel).font(.system(size: 15, weight: .semibold)).foregroundStyle(Ink.foreground)
                        Text(Copy.money(centerValue, "HKD")).font(.system(size: 12)).foregroundStyle(Ink.muted).monospacedDigit()
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 4)
            }

            BalanceDonutChart(
                rows: chartRows.map { ($0.id, $0.value, $0.color) },
                centerValue: centerValue,
                centerLabel: centerLabel
            ) { id in
                if balanceFocus.isEmpty {
                    if id == "assets" || id == "liab" { pickBalanceSide(id) }
                } else if let row = typed.first(where: { $0.id == id }) {
                    balanceOpenRow = row
                }
            }
            .frame(height: 220)
            .padding(.vertical, 4)

            VStack(spacing: 0) {
                ForEach(Array(chartRows.enumerated()), id: \.element.id) { _, row in
                    Button {
                        if balanceFocus.isEmpty {
                            if row.id == "assets" || row.id == "liab" { pickBalanceSide(row.id) }
                        } else if let hit = typed.first(where: { $0.id == row.id }) {
                            balanceOpenRow = hit
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Circle().fill(row.color).frame(width: 10, height: 10)
                            Text(row.name).font(.system(size: 14)).foregroundStyle(Ink.foreground).lineLimit(1)
                            Spacer(minLength: 8)
                            Text(Copy.money(row.value, "HKD"))
                                .font(.system(size: 14))
                                .monospacedDigit()
                                .foregroundStyle(Ink.muted)
                            Text(listDenom > 0 ? Copy.pct(row.value / listDenom) : "—")
                                .font(.system(size: 12))
                                .foregroundStyle(Ink.faint)
                                .frame(minWidth: 40, alignment: .trailing)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Ink.faint)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .background(
                            (!balanceFocus.isEmpty && balanceOpenRow?.id == row.id)
                                || (balanceFocus.isEmpty && balanceFocus == row.id)
                                ? Ink.accentSoft : Color.clear
                        )
                    }
                    .buttonStyle(PressStyle())
                }
                if !balanceFocus.isEmpty && chartRows.isEmpty {
                    Text(Copy.zh ? "未有紀錄" : "Nothing yet")
                        .font(.system(size: 14))
                        .foregroundStyle(Ink.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                }
            }
        }
    }

    private enum BalanceTileTone { case assets, liab }


    private func debtRatioText(_ ratio: Double?) -> String {
        guard let ratio else {
            return Copy.zh ? "資產無對應負債" : "No liabilities against assets"
        }
        let pct = Copy.pct(ratio)
        return Copy.zh ? "負債／資產 \(pct)" : "Debt-to-asset \(pct)"
    }

    private func pickBalanceSide(_ side: String) {
        if balanceFocus == side {
            balanceFocus = ""
            balanceOpenRow = nil
        } else {
            balanceOpenRow = nil
            balanceFocus = side
        }
    }

    private func balanceSideTile(title: String, amount: Double, tone: BalanceTileTone, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(tone == .assets ? Ink.income : Ink.expense)
                Text(Copy.money(amount, "HKD"))
                    .font(.system(size: 14, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Ink.foreground)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(tone == .assets ? Ink.income.opacity(0.12) : Ink.expense.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(selected ? Ink.accent : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(PressStyle())
    }

    private var living: some View {
        let today = TodayPage.dayKey(Date())
        let row = book.rawRows("mortgage").first
        let m = MortgageCalc.parse(row)
        let mode = m?.livingMode ?? "own-mortgage"
        let modeLabel: String = {
            switch mode {
            case "own-outright": return Copy.zh ? "已供完" : "Owned outright"
            case "rent": return Copy.zh ? "租住" : "Renting"
            case "other": return Copy.zh ? "其他" : "Other"
            default: return Copy.zh ? "自住有按揭" : "Owned with a mortgage"
            }
        }()
        let housingIds = Set(book.categories.filter {
            let n = ($0.name + " " + $0.nameZh).lowercased()
            return n.contains("住") || n.contains("按揭") || n.contains("房租") || n.contains("housing") || n.contains("mortgage") || n.contains("rent") || $0.id.contains("hous") || $0.id.contains("mort")
        }.flatMap { cat in [cat.id] + book.categories.filter { $0.parentId == cat.id }.map(\.id) })
        let monthKey = String(today.prefix(7))
        let monthCost = book.transactions.filter {
            !$0.planned && $0.type == "expense" && $0.date.hasPrefix(monthKey) && housingIds.contains($0.categoryId)
        }.reduce(0) { $0 + book.toHKD($1.amount, $1.currency) }
        let property = m.flatMap { snap in
            book.accounts.first { $0.id == snap.propertyAccountId || $0.type == "property" || $0.group == "housing" }
        }
        let left = m.map { MortgageCalc.remainingFromStart($0, today: today) }
        let rate = m.map { MortgageCalc.annualRateNormalized($0) } ?? 0
        let pmt = m.map { MortgageCalc.installmentOf($0) } ?? 0
        let interestLeft = m.map { MortgageCalc.remainingInterest(principal: $0.outstanding, annualRate: MortgageCalc.annualRateNormalized($0), months: left?.remainingMonths ?? $0.remainingMonths) } ?? 0
        let end = m.map { MortgageCalc.endDateFromRemaining(fromIso: today, remainingMonths: left?.remainingMonths ?? $0.remainingMonths, paymentDay: $0.paymentDay) } ?? ""
        let paidPct = m.map { $0.startDate.isEmpty ? MortgageCalc.loanPrincipalProgress($0) : MortgageCalc.loanTimeProgress($0, today: today) } ?? 0
        let stress = m.map { MortgageCalc.stressRows($0) } ?? []
        let proj = m.map { MortgageCalc.projection12($0, today: today) } ?? []
        let showBalance = layout.roomy
        return VStack(alignment: .leading, spacing: 12) {
            Card {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(modeLabel).font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.accent)
                        Text(Copy.money(monthCost > 0 ? monthCost : pmt, "HKD")).font(.system(size: 28, weight: .semibold)).monospacedDigit()
                        Text(Copy.zh ? "本月住屋成本" : "Housing cost this month").font(.system(size: 12)).foregroundStyle(Ink.muted)
                    }
                    Spacer()
                    if m != nil {
                        ZStack {
                            Ring(paid: paidPct, size: 64, stroke: 5, tone: paidPct < 0.3 ? Ink.watch : Ink.income)
                            Text("\(Int((paidPct * 100).rounded()))%").font(.system(size: 11, weight: .semibold))
                        }
                    }
                }
                .padding(16)
                if m != nil {
                    HStack(spacing: 8) {
                        livingTile(Copy.zh ? "物業估值" : "Property value", property.map { Copy.money(book.toHKD($0.balance, $0.currency), "HKD") } ?? "—")
                        livingTile(Copy.zh ? "尚欠銀行" : "Owed to bank", Copy.money(m?.outstanding ?? 0, "HKD"))
                    }
                    .padding(.horizontal, 16)
                    HStack(spacing: 8) {
                        livingTile(Copy.zh ? "供款" : "Installment", Copy.money(pmt, "HKD"))
                        livingTile(Copy.zh ? "利率" : "Rate", m.map { MortgageCalc.rateLine($0) } ?? "—")
                    }
                    .padding(.horizontal, 16).padding(.bottom, 12)
                } else {
                    Text(Copy.zh ? "未設定住屋／按揭。可新增按揭資料。" : "No housing / mortgage set. Add mortgage details.")
                        .font(.system(size: 13)).foregroundStyle(Ink.muted).padding(16)
                }
            }

            if let m {
                Text(Copy.zh ? "按揭" : "Mortgage").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
                Card {
                    kv(Copy.zh ? "連結物業" : "Linked property", property.map { Copy.name($0.name, $0.nameZh) } ?? "—")
                    Hairline()
                    kv(Copy.zh ? "原本貸款" : "Original loan", Copy.money(m.original > 0 ? m.original : m.outstanding, "HKD"))
                    Hairline()
                    kv(Copy.zh ? "貸款開始" : "Loan start", m.startDate.isEmpty ? "—" : m.startDate)
                    Hairline()
                    kv(Copy.zh ? "尚欠" : "Outstanding", Copy.money(m.outstanding, "HKD"))
                    Hairline()
                    kv(Copy.zh ? "預計供完" : "Mortgage end", end.isEmpty ? "—" : end)
                    Hairline()
                    kv(Copy.zh ? "剩餘年期" : "Years left", left.map { String($0.remainingYears) } ?? "—")
                    Hairline()
                    kv(Copy.zh ? "剩餘期數" : "Payments left", left.map { String($0.paymentsLeft) } ?? "—")
                    Hairline()
                    kv(Copy.zh ? "剩餘利息" : "Remaining interest", Copy.money(interestLeft, "HKD"), last: true)
                }

                Text(Copy.zh ? "加息壓力" : "Rate stress").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
                Card {
                    ForEach(Array(stress.enumerated()), id: \.offset) { i, s in
                        if i > 0 { Hairline() }
                        HStack {
                            Text(s.shock == 0 ? (Copy.zh ? "而家" : "Now") : String(format: "+%.2f%%", s.shock * 100))
                                .foregroundStyle(Ink.muted)
                            Spacer()
                            Text(Copy.money(s.payment, "HKD")).monospacedDigit()
                            Text((s.delta >= 0 ? "+" : "−") + Copy.money(abs(s.delta), "HKD"))
                                .font(.system(size: 12))
                                .foregroundStyle(s.delta > 0 ? Ink.expense : Ink.income)
                                .frame(width: 72, alignment: .trailing)
                        }
                        .padding(.horizontal, 16).frame(minHeight: 40)
                    }
                }

                Text(Copy.zh ? "未來 12 期" : "Next 12 payments").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
                Card {
                    HStack {
                        Text(Copy.zh ? "月份" : "Month")
                            .frame(width: 64, alignment: .leading)
                        Text(Copy.zh ? "本金" : "Principal")
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        Text(Copy.zh ? "利息" : "Interest")
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        if showBalance {
                            Text(Copy.zh ? "尚欠" : "Balance")
                                .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Ink.muted)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 28)
                    ForEach(Array(proj.enumerated()), id: \.offset) { _, row in
                        Hairline()
                        HStack {
                            Text(row.month).frame(width: 64, alignment: .leading).foregroundStyle(Ink.muted)
                            Text(Copy.money(row.principal, "HKD")).frame(maxWidth: .infinity, alignment: .trailing).monospacedDigit()
                            Text(Copy.money(row.interest, "HKD")).frame(maxWidth: .infinity, alignment: .trailing).foregroundStyle(Ink.expense).monospacedDigit()
                            if showBalance {
                                Text(Copy.money(row.balance, "HKD")).frame(maxWidth: .infinity, alignment: .trailing).font(.system(size: 12)).monospacedDigit()
                            }
                        }
                        .font(.system(size: 13)).padding(.horizontal, 12).frame(minHeight: 36)
                    }
                }
            }

            Button(Copy.zh ? "更新按揭" : "Update mortgage") { editMortgage = true }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Ink.accent)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal, 16)
        }
        .sheet(isPresented: $editMortgage) {
            RecordEdit(storeKey: "mortgage", rowId: row?["id"] as? String)
        }
    }
    private func livingTile(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11)).foregroundStyle(Ink.muted)
            Text(value).font(.system(size: 14, weight: .semibold)).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Ink.background)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
    private func kv(_ title: String, _ value: String, last: Bool = false) -> some View {
        HStack {
            Text(title).foregroundStyle(Ink.muted)
            Spacer()
            Text(value).fontWeight(.semibold).monospacedDigit()
        }
        .font(.system(size: 14))
        .padding(.horizontal, 16)
        .frame(minHeight: 44)
    }
    private func summaryList(_ heading: String, _ key: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(heading).font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
            RecordBrowser(storeKey: key)
        }
    }
    private var storeKey: String {
        switch id {
        case "deposits": return "deposits"
        case "prices": return "holdings"
        case "yearly": return "yearlyPlans"
        case "living": return "mortgage"
        case "travel": return "trips"
        default: return "retirementAccounts"
        }
    }
}

struct Donut: View {
    var slices: [(Double, Color)]
    var body: some View {
        Canvas { context, size in
            let total = slices.reduce(0) { $0 + $1.0 }
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) * 0.36
            guard total > 0 else {
                var track = Path()
                track.addArc(center: center, radius: radius, startAngle: .zero, endAngle: .degrees(360), clockwise: false)
                context.stroke(track, with: .color(Ink.line), lineWidth: 28)
                return
            }
            var angle = -90.0
            for slice in slices {
                let sweep = slice.0 / total * 360
                var path = Path()
                path.addArc(center: center, radius: radius, startAngle: .degrees(angle), endAngle: .degrees(angle + sweep - 1.2), clockwise: false)
                context.stroke(path, with: .color(slice.1), style: StrokeStyle(lineWidth: 28, lineCap: .butt))
                angle += sweep
            }
        }
    }
}

struct FlowRibbon: View {
    var income: Double
    var spent: Double
    var body: some View {
        Canvas { context, size in
            let maxV = max(income, spent, 1)
            let inH = max(12, size.height * income / maxV * 0.7)
            let outH = max(12, size.height * spent / maxV * 0.7)
            let yIn = (size.height - inH) / 2
            let yOut = (size.height - outH) / 2
            var ribbon = Path()
            ribbon.move(to: CGPoint(x: 28, y: yIn))
            ribbon.addCurve(to: CGPoint(x: size.width - 28, y: yOut), control1: CGPoint(x: size.width * 0.45, y: yIn), control2: CGPoint(x: size.width * 0.55, y: yOut))
            ribbon.addLine(to: CGPoint(x: size.width - 28, y: yOut + outH))
            ribbon.addCurve(to: CGPoint(x: 28, y: yIn + inH), control1: CGPoint(x: size.width * 0.55, y: yOut + outH), control2: CGPoint(x: size.width * 0.45, y: yIn + inH))
            ribbon.closeSubpath()
            context.fill(ribbon, with: .color(Ink.accent.opacity(0.28)))
            context.fill(Path(roundedRect: CGRect(x: 8, y: yIn, width: 18, height: inH), cornerRadius: 3), with: .color(Ink.income))
            context.fill(Path(roundedRect: CGRect(x: size.width - 26, y: yOut, width: 18, height: outH), cornerRadius: 3), with: .color(Ink.expense))
        }
    }
}

struct TrendChart: View {
    var rows: [(String, Double, Double, Double)]
    var body: some View {
        Canvas { context, size in
            let maxV = max(rows.map { max($0.1, $0.2, abs($0.3)) }.max() ?? 1, 1)
            let plot = CGRect(x: 0, y: 8, width: size.width, height: size.height - 28)
            var grid = Path()
            for step in 1...3 {
                let y = plot.minY + plot.height * CGFloat(step) / 4
                grid.move(to: CGPoint(x: plot.minX, y: y))
                grid.addLine(to: CGPoint(x: plot.maxX, y: y))
            }
            context.stroke(grid, with: .color(Ink.line), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            let slot = plot.width / CGFloat(max(rows.count, 1))
            let bar = min(10, slot * 0.28)
            var line = Path()
            for (index, row) in rows.enumerated() {
                let cx = plot.minX + slot * (CGFloat(index) + 0.5)
                func barRect(_ value: Double, _ dx: CGFloat) -> CGRect {
                    let h = plot.height * CGFloat(value / maxV)
                    return CGRect(x: cx + dx, y: plot.maxY - h, width: bar, height: max(2, h))
                }
                context.fill(Path(roundedRect: barRect(row.1, -bar - 1), cornerRadius: 3), with: .color(Ink.income))
                context.fill(Path(roundedRect: barRect(row.2, 1), cornerRadius: 3), with: .color(Ink.expense))
                let y = plot.maxY - plot.height * CGFloat(max(0, row.3) / maxV)
                let p = CGPoint(x: cx, y: y)
                if index == 0 { line.move(to: p) } else { line.addLine(to: p) }
                context.draw(Text(row.0).font(.system(size: 11)).foregroundStyle(Ink.muted), at: CGPoint(x: cx, y: size.height - 8))
            }
            context.stroke(line, with: .color(Ink.accent), lineWidth: 2)
        }
    }
}

/// Web `reports-compare` BarChart: category (or projection) labels, legend, Y ticks, tap remark.
struct CompareBars: View {
    struct Row: Identifiable, Hashable {
        var id: String
        var label: String
        var thisYear: Double
        var lastYear: Double
        var tick: String {
            if label.count <= 6 { return label }
            return String(label.prefix(5)) + "…"
        }
    }

    private struct Point: Identifiable {
        var id: String { "\(rowId)|\(series)" }
        var rowId: String
        var tick: String
        var series: String
        var value: Double
    }

    var rows: [Row]
    var thisLabel: String
    var lastLabel: String
    @Binding var selectedId: String?

    private var points: [Point] {
        rows.flatMap { row in
            [
                Point(rowId: row.id, tick: row.tick, series: lastLabel, value: row.lastYear),
                Point(rowId: row.id, tick: row.tick, series: thisLabel, value: row.thisYear),
            ]
        }
    }

    private var selectedRow: Row? {
        guard let selectedId else { return nil }
        return rows.first { $0.id == selectedId }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Chart(points) { point in
                BarMark(
                    x: .value("Cat", point.tick),
                    y: .value("Amt", point.value)
                )
                .foregroundStyle(by: .value("Series", point.series))
                .position(by: .value("Series", point.series))
                .cornerRadius(3)
            }
            .chartForegroundStyleScale([
                lastLabel: Ink.faint,
                thisLabel: Ink.accent,
            ])
            .chartLegend(position: .bottom, alignment: .leading, spacing: 8)
            .chartXAxis {
                AxisMarks { _ in
                    AxisValueLabel()
                        .font(.system(size: 10))
                        .foregroundStyle(Ink.muted)
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        .foregroundStyle(Ink.line)
                    AxisValueLabel {
                        if let n = value.as(Double.self) {
                            Text(shortAxis(n))
                                .font(.system(size: 9))
                                .foregroundStyle(Ink.muted)
                        }
                    }
                }
            }
            .chartOverlay { proxy in
                GeometryReader { geo in
                    Rectangle()
                        .fill(Color.clear)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onEnded { drag in
                                    guard let plotFrame = proxy.plotFrame else { return }
                                    let frame = geo[plotFrame]
                                    let x = drag.location.x - frame.origin.x
                                    guard let tick: String = proxy.value(atX: x) else { return }
                                    if let row = rows.first(where: { $0.tick == tick }) {
                                        selectedId = selectedId == row.id ? nil : row.id
                                    }
                                }
                        )
                }
            }

            if let row = selectedRow {
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.label)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Ink.foreground)
                    HStack {
                        Text("\(thisLabel) \(Copy.money(row.thisYear, "HKD"))")
                        Spacer(minLength: 8)
                        Text("\(lastLabel) \(Copy.money(row.lastYear, "HKD"))")
                    }
                    .font(.system(size: 12))
                    .foregroundStyle(Ink.muted)
                    .monospacedDigit()
                    let delta = row.thisYear - row.lastYear
                    let pct: Double? = row.lastYear > 0 ? delta / row.lastYear : nil
                    Text(remarkLine(delta: delta, pct: pct, hasThisOnly: row.lastYear == 0 && row.thisYear > 0))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(delta > 0 ? Ink.expense : (delta < 0 ? Ink.income : Ink.muted))
                        .monospacedDigit()
                }
                .padding(.horizontal, 4)
                .padding(.top, 2)
            } else {
                Text(Copy.zh ? "點選柱條睇詳情" : "Tap a bar for details")
                    .font(.system(size: 11))
                    .foregroundStyle(Ink.faint)
                    .padding(.horizontal, 4)
            }
        }
    }

    private func shortAxis(_ n: Double) -> String {
        let absN = abs(n)
        if absN >= 1_000_000 { return String(format: "%.1fM", n / 1_000_000) }
        if absN >= 10_000 { return String(format: "%.0fK", n / 1_000) }
        if absN >= 1_000 { return String(format: "%.1fK", n / 1_000) }
        return String(format: "%.0f", n)
    }

    private func remarkLine(delta: Double, pct: Double?, hasThisOnly: Bool) -> String {
        let money = Copy.money(abs(delta), "HKD")
        let signed = delta > 0 ? "+\(money)" : (delta < 0 ? "−\(money)" : Copy.money(0, "HKD"))
        if let pct {
            let sign = pct >= 0 ? "+" : "−"
            return "\(signed) · \(sign)\(String(format: "%.0f", abs(pct) * 100))%"
        }
        if hasThisOnly { return "\(signed) · —" }
        return "\(signed) · 0%"
    }
}

struct Bars: View {
    var rows: [(String, Double)]
    var body: some View {
        Canvas { context, size in
            let maxV = max(rows.map(\.1).max() ?? 1, 1)
            let gap: CGFloat = 8
            let width = (size.width - gap * CGFloat(rows.count - 1)) / CGFloat(max(rows.count, 1))
            for (index, row) in rows.enumerated() {
                let h = max(4, (size.height - 22) * row.1 / maxV)
                let x = CGFloat(index) * (width + gap)
                let rect = CGRect(x: x, y: size.height - 18 - h, width: width, height: h)
                context.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(Ink.accent))
                context.draw(Text(row.0).font(.system(size: 11)).foregroundStyle(Ink.muted), at: CGPoint(x: x + width / 2, y: size.height - 8))
            }
        }
    }
}

struct BagList: View {
    var title: String
    var rows: [BagRow]
    var body: some View {
        Card {
            if rows.isEmpty {
                Text(Copy.zh ? "呢度未有資料" : "Nothing here yet").foregroundStyle(Ink.muted).frame(maxWidth: .infinity, alignment: .leading).padding(16)
            }
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 { Hairline() }
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.title).foregroundStyle(Ink.foreground)
                    if !row.detail.isEmpty { Text(row.detail).font(.system(size: 12)).foregroundStyle(Ink.muted) }
                }
                .padding(.horizontal, 16).frame(minHeight: 52).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

struct MorePage: View {
    @EnvironmentObject private var book: Book
    var body: some View {
        let _ = book.localeTick
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    PageTitle(title: Copy.zh ? "更多" : "More")
                    label(Copy.zh ? "每日" : "Daily")
                    links([
                        ("regulars", Copy.zh ? "固定收支" : "Regulars", "wallet.pass"),
                        ("adhoc", Copy.zh ? "一次性" : "One-off", "calendar"),
                        ("wishlist", Copy.zh ? "想買" : "Wishlist", "bag"),
                    ])
                    label(Copy.zh ? "資產" : "Assets")
                    links([
                        ("holdings", Copy.zh ? "持倉" : "Holdings", "chart.line.uptrend.xyaxis"),
                        ("retireAccounts", Copy.zh ? "退休帳戶" : "Retirement accounts", "building.columns"),
                        ("deposits", Copy.zh ? "定期存款" : "Deposits", "banknote"),
                        ("fx", Copy.zh ? "匯率" : "Exchange rates", "globe"),
                    ])
                    label(Copy.zh ? "設定" : "Setup")
                    links([
                        ("categories", Copy.zh ? "分類" : "Categories", "folder"),
                        ("appearance", Copy.appearance, "paintpalette"),
                        ("security", Copy.security, "lock.shield"),
                        ("prefs", Copy.setupPrefs, "slider.horizontal.3"),
                    ])
                    label(Copy.zh ? "資料" : "Data")
                    LedgerBridgeCard()
                    if !book.status.isEmpty {
                        Text(book.status)
                            .font(.system(size: 13))
                            .foregroundStyle(Ink.muted)
                            .padding(.horizontal, 20)
                    }
                    Button { book.flipLocale() } label: {
                        Text((Copy.zh ? "語言" : "Language") + ": " + (Copy.zh ? "繁體中文" : "English"))
                            .foregroundStyle(Ink.foreground)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(Ink.elevated)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                }
                .padding(.bottom, 24)
            }
            .background(Ink.background)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { key in
                MoreDetail(key: key)
            }
        }
    }
    private func label(_ text: String) -> some View {
        Text(text).font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
    }
    private func links(_ items: [(String, String, String)]) -> some View {
        Card {
            ForEach(Array(items.enumerated()), id: \.element.0) { index, item in
                if index > 0 { Hairline() }
                NavigationLink(value: item.0) {
                    HStack(spacing: 12) {
                        Image(systemName: item.2).font(.system(size: 16)).foregroundStyle(Ink.accent).frame(width: 22)
                        Text(item.1).foregroundStyle(Ink.foreground)
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.faint)
                    }.padding(.horizontal, 16).frame(minHeight: 52)
                }
            }
        }
    }
}

struct MoreDetail: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    var key: String
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button { dismiss() } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }.foregroundStyle(Ink.accent)
                    Text(title).font(.system(size: 28, weight: .bold)).lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 8)
                if key == "fx" {
                    FxEditor()
                } else if key == "categories" {
                    CategoryEditor()
                } else if key == "regulars" {
                    RegularsBoard()
                } else if key == "adhoc" {
                    AdhocBoard()
                } else if key == "wishlist" {
                    WishlistBoard()
                } else if key == "holdings" {
                    HoldingsPageView()
                } else if key == "retireAccounts" {
                    RetirementAccountsView()
                } else if key == "deposits" {
                    DepositsReportView()
                } else if key == "appearance" {
                    AppearanceSettingsView()
                } else if key == "security" {
                    SecuritySettingsView()
                } else if key == "prefs" {
                    PreferencesSettingsView()
                } else {
                    RecordBrowser(storeKey: storeKey)
                }
            }.padding(.bottom, 24)
        }
        .background(Ink.background)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
    }
    private var title: String {
        switch key {
        case "regulars": return Copy.zh ? "固定收支" : "Regulars"
        case "adhoc": return Copy.zh ? "一次性" : "One-off"
        case "wishlist": return Copy.zh ? "想買" : "Wishlist"
        case "holdings": return Copy.zh ? "持倉" : "Holdings"
        case "retireAccounts": return Copy.zh ? "退休帳戶" : "Retirement accounts"
        case "deposits": return Copy.zh ? "定期存款" : "Deposits"
        case "categories": return Copy.zh ? "分類" : "Categories"
        case "appearance": return Copy.appearance
        case "security": return Copy.security
        case "prefs": return Copy.setupPrefs
        default: return Copy.zh ? "匯率" : "Exchange rates"
        }
    }
    private var storeKey: String {
        switch key {
        case "regulars": return "recurring"
        case "adhoc": return "adhocBudgets"
        case "wishlist": return "wishlist"
        case "holdings": return "holdings"
        case "retireAccounts": return "retirementAccounts"
        case "deposits": return "deposits"
        default: return key
        }
    }
}

struct FxEditor: View {
    @EnvironmentObject private var book: Book
    @State private var code = "USD"
    @State private var rate = ""
    @State private var busy = false
    @State private var note = ""

    private var shown: [(code: String, per: Double)] {
        book.rates.keys.sorted().map { ($0, book.rates[$0] ?? 0) }
    }

    private var asOf: String {
        book.fxRateRows().map(\.asOf).filter { !$0.isEmpty }.sorted().last ?? ""
    }

    private var syncedLabel: String {
        if book.lastFxSyncAt.isEmpty {
            return Copy.zh ? "尚未同步" : "Not synced yet"
        }
        return formatFxSync(book.lastFxSyncAt)
    }

    var body: some View {
        let _ = book.localeTick
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(Copy.zh ? "僅供參考，信用卡實際匯率可能不同。" : "Indicative only. Card rates can differ.")
                    .font(.system(size: 12))
                    .foregroundStyle(Ink.muted)
                Spacer(minLength: 8)
                Button {
                    Task { await refresh() }
                } label: {
                    if busy {
                        ProgressView().controlSize(.small)
                    } else {
                        Text(Copy.zh ? "更新匯率" : "Refresh rates")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Ink.accent)
                    }
                }
                .disabled(busy)
                .frame(minHeight: 44)
            }
            .padding(.horizontal, 16)

            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Text(Copy.zh ? "預設交易貨幣" : "Default transaction currency")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Ink.accent)
                    Text(Copy.zh
                         ? "新增交易或固定收支項目時預設使用。每次仍可改選其他貨幣。"
                         : "Used when adding a transaction or scheduled item. You can still pick another currency on each entry.")
                        .font(.system(size: 12))
                        .foregroundStyle(Ink.muted)
                    Picker("", selection: Binding(
                        get: { book.defaultCurrency },
                        set: { book.defaultCurrency = $0 }
                    )) {
                        ForEach(Copy.fxCurrencies, id: \.self) { c in
                            Text(c).tag(c)
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
                    Text(syncLine)
                        .font(.system(size: 12))
                        .foregroundStyle(Ink.muted)
                        .padding(.top, 4)
                }
                .padding(16)
            }

            if !note.isEmpty {
                Text(note)
                    .font(.system(size: 12))
                    .foregroundStyle(note.contains("無法") || note.lowercased().contains("could") ? Ink.expense : Ink.income)
                    .padding(.horizontal, 20)
            }

            Card {
                ForEach(shown, id: \.code) { item in
                    Button {
                        code = item.code
                        rate = String(format: "%g", item.per)
                    } label: {
                        HStack(spacing: 12) {
                            Text(Self.flag(item.code)).font(.system(size: 22))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.code).foregroundStyle(Ink.foreground)
                                Text(Copy.zh ? "1 \(item.code) → 港元" : "1 \(item.code) → HKD")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Ink.muted)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(String(format: "%.4f", item.per))
                                    .monospacedDigit()
                                    .foregroundStyle(Ink.foreground)
                                Text("HKD").font(.system(size: 11)).foregroundStyle(Ink.muted)
                            }
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 56)
                    }
                    .buttonStyle(PressStyle())
                }
            }

            Card {
                HStack {
                    Text(code).foregroundStyle(Ink.foreground)
                    TextField(Copy.zh ? "1 \(code) → 港元" : "1 \(code) → HKD", text: $rate)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                .padding(16)
            }
            Button(Copy.zh ? "儲存匯率" : "Save rate") {
                let row: [String: Any] = [
                    "id": code,
                    "currency": code,
                    "perHkd": Double(rate.replacingOccurrences(of: ",", with: "")) ?? 0,
                    "source": "manual",
                    "asOf": TodayPage.dayKey(Date()),
                ]
                book.saveRow("fxRates", row)
                note = Copy.zh ? "已儲存 \(code)。" : "Saved \(code)."
            }
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(Ink.accent)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.horizontal, 16)
        }
    }

    private var syncLine: String {
        var parts: [String] = []
        if !asOf.isEmpty {
            parts.append((Copy.zh ? "截至 " : "As of ") + asOf)
        }
        parts.append((Copy.zh ? "上次同步" : "Last synced") + ": " + syncedLabel)
        return parts.joined(separator: " · ")
    }

    private func refresh() async {
        if busy { return }
        busy = true
        note = ""
        defer { busy = false }
        do {
            try await book.refreshFx()
            note = Copy.zh ? "已更新匯率。" : "Rates updated."
        } catch {
            note = Copy.zh ? "無法更新匯率。" : "Could not update rates."
        }
    }

    private func formatFxSync(_ iso: String) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var date = f.date(from: iso)
        if date == nil {
            f.formatOptions = [.withInternetDateTime]
            date = f.date(from: iso)
        }
        guard let date else { return String(iso.prefix(16)) }
        let out = DateFormatter()
        out.locale = Locale(identifier: Copy.zh ? "zh_HK" : "en_HK")
        out.timeZone = TimeZone(identifier: "Asia/Hong_Kong")
        out.dateStyle = .medium
        out.timeStyle = .short
        return out.string(from: date)
    }

    private static func flag(_ code: String) -> String {
        switch code {
        case "USD": return "🇺🇸"
        case "CNY": return "🇨🇳"
        case "JPY": return "🇯🇵"
        case "EUR": return "🇪🇺"
        case "GBP": return "🇬🇧"
        case "TWD": return "🇹🇼"
        case "SGD": return "🇸🇬"
        case "AUD": return "🇦🇺"
        case "CAD": return "🇨🇦"
        case "HKD": return "🇭🇰"
        case "THB": return "🇹🇭"
        case "CHF": return "🇨🇭"
        case "MOP": return "🇲🇴"
        case "KRW": return "🇰🇷"
        case "NZD": return "🇳🇿"
        case "INR": return "🇮🇳"
        default: return "💱"
        }
    }
}

struct CategoryEditor: View {
    @EnvironmentObject private var book: Book
    @State private var kind = "expense"
    @State private var parentId = ""
    @State private var editing: Cat? = nil
    @State private var creating = false
    var body: some View {
        let _ = book.localeTick
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Menu {
                    Button(Copy.zh ? "支出" : "Expense") { kind = "expense"; parentId = "" }
                    Button(Copy.zh ? "收入" : "Income") { kind = "income"; parentId = "" }
                } label: {
                    HStack(spacing: 4) {
                        Text(kind == "income" ? (Copy.zh ? "收入" : "Income") : (Copy.zh ? "支出" : "Expense"))
                        Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold))
                    }
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Ink.foreground)
                }
                Spacer()
                Button(Copy.zh ? "新增" : "New") { creating = true }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Ink.accent)
            }
            .padding(.horizontal, 20)
            if !parentId.isEmpty {
                Button { parentId = "" } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text(book.categories.first { $0.id == parentId }.map { Copy.name($0.name, $0.nameZh) } ?? (Copy.zh ? "返回" : "Back"))
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Ink.accent)
                }
                .padding(.horizontal, 20)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 18) {
                ForEach(shown) { cat in
                    Button { tap(cat) } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                Circle().fill(Ink.elevated).frame(width: 52, height: 52)
                                Image(systemName: CategoryGrid.symbol(for: cat, icon: book.categoryIcon(cat.id)))
                                    .font(.system(size: 20))
                                    .foregroundStyle(Ink.foreground)
                            }
                            Text(Copy.name(cat.name, cat.nameZh))
                                .font(.system(size: 11))
                                .foregroundStyle(Ink.foreground)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .frame(height: 28)
                        }
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, 12)
        }
        .sheet(item: $editing) { cat in CategoryForm(existing: cat) }
        .sheet(isPresented: $creating) { CategoryForm(existing: nil, kind: kind, parentId: parentId) }
    }
    private var shown: [Cat] {
        let pool = book.categories.filter { kind == "income" ? $0.kind != "expense" : $0.kind != "income" }
        let rows = parentId.isEmpty ? pool.filter { $0.parentId.isEmpty } : pool.filter { $0.parentId == parentId }
        return rows.sorted { $0.sortOrder < $1.sortOrder }
    }
    private func tap(_ cat: Cat) {
        if parentId.isEmpty && book.categories.contains(where: { $0.parentId == cat.id }) {
            parentId = cat.id
            return
        }
        editing = cat
    }
}

struct CategoryForm: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    var existing: Cat?
    var kind = "expense"
    var parentId = ""
    @State private var name = ""
    @State private var pickedKind = "expense"
    @State private var pickedParent = ""
    @State private var icon = "wallet"
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    TextField(Copy.zh ? "名稱" : "Name", text: $name)
                        .padding(16)
                        .background(Ink.elevated)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    Menu {
                        Button(Copy.zh ? "支出" : "Expense") { pickedKind = "expense" }
                        Button(Copy.zh ? "收入" : "Income") { pickedKind = "income" }
                    } label: {
                        HStack {
                            Text(Copy.zh ? "種類" : "Kind")
                            Spacer()
                            Text(pickedKind == "income" ? (Copy.zh ? "收入" : "Income") : (Copy.zh ? "支出" : "Expense")).foregroundStyle(Ink.accent)
                        }
                        .padding(16)
                        .background(Ink.elevated)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    Menu {
                        Button(Copy.zh ? "沒有上層" : "No parent") { pickedParent = "" }
                        ForEach(book.categories.filter { $0.parentId.isEmpty && $0.id != existing?.id }) { cat in
                            Button(Copy.name(cat.name, cat.nameZh)) { pickedParent = cat.id }
                        }
                    } label: {
                        HStack {
                            Text(Copy.zh ? "上層" : "Parent")
                            Spacer()
                            Text(book.categories.first { $0.id == pickedParent }.map { Copy.name($0.name, $0.nameZh) } ?? (Copy.zh ? "沒有上層" : "No parent")).foregroundStyle(Ink.accent)
                        }
                        .padding(16)
                        .background(Ink.elevated)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    HStack(spacing: 10) {
                        Image(systemName: CategoryIcons.symbol(icon))
                            .font(.system(size: 22))
                            .foregroundStyle(Ink.accent)
                            .frame(width: 44, height: 44)
                            .background(Ink.accentSoft)
                            .clipShape(Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Copy.zh ? "圖示" : "Icon").font(.system(size: 13, weight: .semibold))
                            Text(icon).font(.system(size: 12)).foregroundStyle(Ink.muted)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 4)
                    CategoryIconPicker(selection: $icon)
                }
                .padding(16)
            }
            .background(Ink.background)
            .navigationTitle(existing == nil ? (Copy.zh ? "新分類" : "New category") : (Copy.zh ? "編輯分類" : "Edit category"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.zh ? "取消" : "Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.zh ? "儲存" : "Save") {
                        book.saveCategory(id: existing?.id, name: name, kind: pickedKind, parentId: pickedParent, icon: icon)
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            name = existing.map { Copy.name($0.name, $0.nameZh) } ?? ""
            pickedKind = existing?.kind.isEmpty == false ? (existing?.kind ?? kind) : kind
            pickedParent = existing?.parentId ?? parentId
            icon = existing.flatMap { book.categoryIcon($0.id).isEmpty ? nil : book.categoryIcon($0.id) } ?? "wallet"
        }
    }
}


// MARK: - Balance donut + type sheet (web reports-balance)

struct BalanceDonutChart: View {
    var rows: [(id: String, value: Double, color: Color)]
    var centerValue: Double
    var centerLabel: String
    var onSelect: (String) -> Void

    var body: some View {
        let displayRows: [(id: String, value: Double, color: Color)] = rows.isEmpty
            ? [("empty", 1, Ink.line)]
            : rows
        let total = max(displayRows.reduce(0) { $0 + $1.value }, 0.0001)
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let ring = side * 0.88
            ZStack {
                ForEach(Array(rowSlices(displayRows, total: total).enumerated()), id: \.element.id) { _, slice in
                    BalanceDonutSlice(start: slice.start, end: slice.end)
                        .fill(slice.color)
                        .frame(width: ring, height: ring)
                        .contentShape(BalanceDonutSlice(start: slice.start, end: slice.end))
                        .onTapGesture {
                            if slice.id != "empty" { onSelect(slice.id) }
                        }
                }
                Circle()
                    .fill(Ink.background)
                    .frame(width: ring * 0.62, height: ring * 0.62)
                VStack(spacing: 4) {
                    Text(Copy.money(centerValue, "HKD"))
                        .font(.system(size: 16, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Ink.foreground)
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                    Text(centerLabel)
                        .font(.system(size: 11))
                        .foregroundStyle(Ink.muted)
                }
                .frame(width: ring * 0.55)
                .allowsHitTesting(false)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private func rowSlices(_ rows: [(id: String, value: Double, color: Color)], total: Double) -> [(id: String, start: Double, end: Double, color: Color)] {
        var angle = -90.0
        var out: [(id: String, start: Double, end: Double, color: Color)] = []
        let gap = rows.count > 1 ? 1.2 : 0.0
        for row in rows {
            let sweep = 360.0 * (row.value / total) - gap
            let start = angle
            let end = angle + max(sweep, 0.5)
            out.append((row.id, start, end, row.color))
            angle = end + gap
        }
        return out
    }
}

private struct BalanceDonutSlice: Shape {
    var start: Double
    var end: Double
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let inner = r * 0.62
        var p = Path()
        p.addArc(center: c, radius: r, startAngle: .degrees(start), endAngle: .degrees(end), clockwise: false)
        p.addArc(center: c, radius: inner, startAngle: .degrees(end), endAngle: .degrees(start), clockwise: true)
        p.closeSubpath()
        return p
    }
}

struct BalanceTypeSheet: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    var row: WorthRow
    var side: String

    private var title: String {
        row.id == "deposits" ? Copy.name(row.label, row.labelZh) : Copy.accountTypeTitle(row.type)
    }

    var body: some View {
        let _ = book.localeTick
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Card {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(side == "liab" ? (Copy.zh ? "總負債" : "Liabilities") : (Copy.zh ? "總資產" : "Assets"))
                                .font(.system(size: 12))
                                .foregroundStyle(Ink.muted)
                            Text(Copy.money(row.amount, "HKD"))
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                                .monospacedDigit()
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                    }
                    VStack(spacing: 0) {
                        ForEach(row.accounts, id: \.id) { acc in
                            let hkd = abs(NetWorthCalc.accountHkd(acc, toHKD: { book.toHKD($0, $1) }))
                            HStack {
                                Text(Copy.name(acc.name, acc.nameZh))
                                    .font(.system(size: 14))
                                    .foregroundStyle(Ink.foreground)
                                    .lineLimit(1)
                                Spacer(minLength: 8)
                                Text(Copy.money(hkd, "HKD"))
                                    .font(.system(size: 14))
                                    .monospacedDigit()
                                    .foregroundStyle(Ink.muted)
                                Text(row.amount > 0 ? Copy.pct(hkd / row.amount) : "—")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Ink.faint)
                                    .frame(minWidth: 40, alignment: .trailing)
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                        }
                        if row.id == "deposits" {
                            let outside = book.depositsOutsideBalances()
                            if !outside.isEmpty {
                                Text(Copy.zh ? "未計入帳戶結餘嘅定期存款" : "Time deposits outside balances")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Ink.muted)
                                    .padding(.horizontal, 16)
                                    .padding(.top, 12)
                                    .padding(.bottom, 4)
                                ForEach(Array(outside.enumerated()), id: \.offset) { _, dep in
                                    let amt = abs(book.toHKD(RawDict.number(dep["amount"]), RawDict.text(dep["currency"], "HKD")))
                                    let bank = RawDict.text(dep["bank"])
                                    let end = RawDict.text(dep["endDate"])
                                    HStack {
                                        HStack(spacing: 6) {
                                            Text(bank.isEmpty ? (Copy.zh ? "定期" : "Deposit") : bank)
                                                .font(.system(size: 14))
                                                .foregroundStyle(Ink.foreground)
                                                .lineLimit(1)
                                            if !end.isEmpty {
                                                Text(end).font(.system(size: 11)).foregroundStyle(Ink.faint)
                                            }
                                        }
                                        Spacer(minLength: 8)
                                        Text(Copy.money(amt, "HKD"))
                                            .font(.system(size: 14))
                                            .monospacedDigit()
                                            .foregroundStyle(Ink.muted)
                                    }
                                    .padding(.horizontal, 16)
                                    .frame(minHeight: 44)
                                }
                            }
                        }
                        if row.accounts.isEmpty && (row.id != "deposits" || book.depositsOutsideBalances().isEmpty) {
                            Text(Copy.zh ? "未有紀錄" : "Nothing yet")
                                .font(.system(size: 14))
                                .foregroundStyle(Ink.muted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 24)
                        }
                    }
                    .background(Ink.elevated)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .padding(16)
            }
            .background(Ink.background)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.zh ? "關閉" : "Close") { dismiss() }
                        .foregroundStyle(Ink.accent)
                }
            }
        }
    }
}
