import SwiftUI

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
                        ("compare", Copy.zh ? "今年對去年" : "This year vs last", "rectangle.split.2x1"),
                    ])
                    section(Copy.zh ? "資產" : "Worth", [
                        ("balance", Copy.zh ? "資產負債" : "Balance", "scalemass"),
                        ("deposits", Copy.zh ? "定期存款" : "Deposits", "building.columns"),
                        ("prices", Copy.zh ? "價格" : "Prices", "dollarsign.circle"),
                    ])
                    section(Copy.zh ? "長線" : "Long term", [
                        ("yearly", Copy.zh ? "年度" : "Yearly", "calendar"),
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
    var id: String
    @State private var spendPreset = "month"
    @State private var spendTab = "expense"
    @State private var spendFocus = ""
    @State private var spendLeaf = ""
    @State private var flowPreset = "month"
    @State private var trendWindow = 6
    @State private var openIncome = true
    @State private var openExpense = true
    @State private var editMortgage = false
    @State private var editTrip: String? = nil
    @State private var addTrip = false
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
                case "travel": travel
                case "deposits": summaryList(Copy.zh ? "定期存款" : "Deposits", "deposits")
                case "prices": summaryList(Copy.zh ? "持倉" : "Holdings", "holdings")
                case "yearly": summaryList(Copy.zh ? "年度推算" : "Yearly plan", "yearlyPlans")
                default: summaryList(Copy.zh ? "退休" : "Retirement", "retirementAccounts")
                }
            }
            .padding(.bottom, 24)
        }
        .background(Ink.background)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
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
        case "yearly": return Copy.zh ? "年度" : "Yearly"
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
        return VStack(spacing: 12) {
            Card {
                VStack(alignment: .leading, spacing: 4) {
                    Text((cap > 0 ? (Copy.zh ? "尚可花" : "Left to spend") : (Copy.zh ? "收入減開支" : "Income left")) + " · " + month)
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.accent)
                    Text((left >= 0 ? "+" : "−") + Copy.money(abs(left), "HKD"))
                        .font(.system(size: 32, weight: .semibold)).monospacedDigit()
                        .foregroundStyle(left >= 0 ? Ink.income : Ink.expense)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                Hairline()
                dashRow(Copy.zh ? "本月開支" : "Spent this month", cap > 0 ? "\(Copy.money(spent, "HKD")) / \(Copy.money(cap, "HKD"))" : Copy.money(spent, "HKD"))
                dashRow(Copy.zh ? "本月收入" : "Income this month", Copy.money(income, "HKD"))
                dashRow(Copy.zh ? "淨資產" : "Net worth", Copy.money(book.netWorth(), "HKD"))
                dashRow(Copy.zh ? "本月儲蓄率" : "Saved this month", income > 0 ? String(format: "%.0f%%", save * 100) : "—")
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
            Card {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Copy.zh ? "旅程" : "Travel").font(.system(size: 16, weight: .semibold))
                        Text(book.trips.first.map { Copy.name($0.name, $0.nameZh) } ?? (Copy.zh ? "未有旅程" : "No trip")).font(.system(size: 12)).foregroundStyle(Ink.muted)
                    }
                    Spacer()
                    Ring(paid: 0, size: 36, stroke: 3)
                }
                .padding(16)
            }
        }
    }
    private var mortgageOutstanding: Double {
        book.rawRows("mortgage").reduce(0) { $0 + (($1["outstanding"] as? NSNumber)?.doubleValue ?? 0) }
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
        default:
            let key = String(today.prefix(7))
            return (key + "-01", key + "-31")
        }
    }
    private var flow: some View {
        let income = flowSum("income")
        let spent = flowSum("expense")
        let net = income - spent
        let rate = income > 0 ? net / income : nil
        return VStack(alignment: .leading, spacing: 12) {
            periodChips($flowPreset)
            statLine(Copy.zh ? "總開支" : "Total spend", Copy.money(spent, "HKD"), Ink.foreground)
            statLine(net < 0 ? (Copy.zh ? "淨逆差" : "Net deficit") : (Copy.zh ? "淨盈餘" : "Net surplus"), (net >= 0 ? "+" : "−") + Copy.money(abs(net), "HKD"), net >= 0 ? Ink.income : Ink.expense)
            statLine(Copy.zh ? "儲蓄率" : "Savings rate", rate.map { String(format: "%.0f%%", $0 * 100) } ?? "—", (rate ?? 0) >= 0 ? Ink.income : Ink.expense)
            Card {
                FlowRibbon(income: income, spent: spent).frame(height: 180).padding(16)
            }
            fold(Copy.zh ? "收入來源" : "Income sources", Copy.money(income, "HKD"), open: $openIncome, rows: flowCats("income"))
            fold(Copy.zh ? "開支分類" : "Expense categories", Copy.money(spent, "HKD"), open: $openExpense, rows: flowCats("expense"))
        }
    }
    private func flowSum(_ type: String) -> Double {
        let bounds = bounds(flowPreset)
        return book.transactions.filter { !$0.planned && $0.type == type && contains($0.date, bounds) }.reduce(0) { $0 + book.toHKD($1.amount, $1.currency) }
    }
    private func flowCats(_ type: String) -> [(String, Double)] {
        let bounds = bounds(flowPreset)
        var totals: [String: Double] = [:]
        for tx in book.transactions where !tx.planned && tx.type == type && contains(tx.date, bounds) {
            let id = tx.categoryId.isEmpty ? "other" : tx.categoryId
            let parent = book.categories.first { $0.id == id }?.parentId ?? ""
            let key = parent.isEmpty ? id : parent
            totals[key, default: 0] += book.toHKD(tx.amount, tx.currency)
        }
        return totals.sorted { $0.value > $1.value }.prefix(6).map { pair in
            let name = book.categories.first { $0.id == pair.key }.map { Copy.name($0.name, $0.nameZh) } ?? (Copy.zh ? "其他" : "Other")
            return (name, pair.value)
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
    private func bounds(_ preset: String) -> (String, String) {
        let today = TodayPage.dayKey(Date())
        let year = Int(today.prefix(4)) ?? 2026
        let month = Int(today.dropFirst(5).prefix(2)) ?? 1
        switch preset {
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
    private func contains(_ date: String, _ bounds: (String, String)) -> Bool {
        bounds.0.isEmpty || (date >= bounds.0 && date <= bounds.1)
    }
    private var trends: some View {
        let months = (0..<trendWindow).reversed().compactMap { offset -> (String, Double, Double, Double)? in
            let cal = Calendar.current
            guard let date = cal.date(byAdding: .month, value: -offset, to: Date()) else { return nil }
            let key = TodayPage.monthKey(date)
            let income = book.income(in: key)
            let spent = book.spent(in: key)
            return (String(key.suffix(2)), income, spent, income - spent)
        }
        let last = months.last?.2 ?? 0
        let avg = months.isEmpty ? 0 : months.reduce(0) { $0 + $1.2 } / Double(months.count)
        return VStack(alignment: .leading, spacing: 12) {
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
            Card { TrendChart(rows: months).frame(height: 220).padding(16) }
            statLine(Copy.zh ? "最近一個月" : "Latest month", Copy.money(last, "HKD"), Ink.foreground)
            statLine(Copy.zh ? "平均開支" : "Average spend", Copy.money(avg, "HKD"), Ink.muted)
        }
    }
    private var compare: some View {
        let year = Calendar.current.component(.year, from: Date())
        let months = (1...12).map { m -> (String, Double, Double) in
            let key = String(format: "%04d-%02d", year, m)
            let prev = String(format: "%04d-%02d", year - 1, m)
            return ("\(m)", book.spent(in: prev), book.spent(in: key))
        }
        return VStack(spacing: 12) {
            Card { CompareBars(rows: months).frame(height: 180).padding(16) }
            Card {
                HStack {
                    Text("").frame(width: 28)
                    Text(Copy.zh ? "去年" : "Last year").frame(maxWidth: .infinity, alignment: .trailing).foregroundStyle(Ink.faint)
                    Text(Copy.zh ? "今年" : "This year").frame(maxWidth: .infinity, alignment: .trailing).foregroundStyle(Ink.foreground)
                }
                .font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 16)
                .padding(.top, 8)
                ForEach(1...12, id: \.self) { m in
                    let key = String(format: "%04d-%02d", year, m)
                    let prev = String(format: "%04d-%02d", year - 1, m)
                    Hairline()
                    HStack {
                        Text("\(m)").frame(width: 28, alignment: .leading).foregroundStyle(Ink.muted)
                        Text(Copy.money(book.spent(in: prev), "HKD")).frame(maxWidth: .infinity, alignment: .trailing).foregroundStyle(Ink.faint).monospacedDigit()
                        Text(Copy.money(book.spent(in: key), "HKD")).frame(maxWidth: .infinity, alignment: .trailing).foregroundStyle(Ink.foreground).monospacedDigit()
                    }
                    .font(.system(size: 14)).padding(.horizontal, 16).frame(minHeight: 40)
                }
            }
        }
    }
    private var balance: some View {
        VStack(spacing: 12) {
            Card {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Copy.zh ? "淨資產" : "Net worth").font(.system(size: 12)).foregroundStyle(Ink.muted)
                    Text(Copy.money(book.netWorth(), "HKD")).font(.system(size: 28, weight: .bold, design: .rounded)).monospacedDigit()
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(16)
            }
            Card {
                ForEach(Array(Copy.groups.enumerated()), id: \.element) { index, group in
                    let rows = book.accounts.filter { Copy.groupFor($0.type) == group && $0.includeInNetWorth }
                    let total = rows.reduce(0) { $0 + book.toHKD($1.balance, $1.currency) }
                    if index > 0 { Hairline() }
                    HStack {
                        Text(Copy.groupTitle(group)).foregroundStyle(Ink.foreground)
                        Spacer()
                        Text(Copy.money(total, "HKD")).monospacedDigit()
                    }
                    .padding(.horizontal, 16).frame(minHeight: 48)
                }
            }
        }
    }
    private var living: some View {
        let row = book.rawRows("mortgage").first
        let owed = (row?["outstanding"] as? NSNumber)?.doubleValue ?? 0
        let original = (row?["original"] as? NSNumber)?.doubleValue ?? 0
        let rate = (row?["rate"] as? NSNumber)?.doubleValue ?? 0
        let pay = (row?["paymentOverride"] as? NSNumber)?.doubleValue ?? 0
        let paid = original > 0 ? min(1, max(0, (original - owed) / original)) : 0
        let mode = (row?["livingMode"] as? String) ?? "own-mortgage"
        let modeLabel: String = {
            switch mode {
            case "own-outright": return Copy.zh ? "已供完" : "Owned outright"
            case "rent": return Copy.zh ? "租住" : "Renting"
            case "other": return Copy.zh ? "其他" : "Other"
            default: return Copy.zh ? "自住有按揭" : "Owned with a mortgage"
            }
        }()
        return VStack(alignment: .leading, spacing: 12) {
            Card {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(modeLabel).font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.accent)
                        Text(Copy.money(owed, "HKD")).font(.system(size: 28, weight: .semibold)).monospacedDigit()
                        Text(Copy.zh ? "尚欠銀行" : "Still owed").font(.system(size: 12)).foregroundStyle(Ink.muted)
                    }
                    Spacer()
                    ZStack {
                        Ring(paid: paid, size: 64, stroke: 5, tone: paid < 0.3 ? Ink.watch : Ink.income)
                        Text("\(Int((paid * 100).rounded()))%").font(.system(size: 11, weight: .semibold))
                    }
                }
                .padding(16)
                HStack(spacing: 8) {
                    livingTile(Copy.zh ? "原額" : "Original", Copy.money(original, "HKD"))
                    livingTile(Copy.zh ? "供款" : "Installment", pay > 0 ? Copy.money(pay, "HKD") : "—")
                }
                .padding(.horizontal, 16)
                HStack {
                    Text(Copy.zh ? "利率" : "Rate").foregroundStyle(Ink.muted)
                    Spacer()
                    Text(rate > 0 ? String(format: "%.2f%%", rate * (rate < 1 ? 100 : 1)) : "—").fontWeight(.semibold).monospacedDigit()
                }
                .padding(16)
            }
            if owed > 0 {
                Text(Copy.zh ? "利率壓力測試" : "Rate stress")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
                Card {
                    stressHeader
                    ForEach(Array(stressRows(owed: owed, rate: rate, pay: pay).enumerated()), id: \.offset) { index, item in
                        if index > 0 { Hairline() }
                        HStack(spacing: 8) {
                            Text(item.0).frame(width: 72, alignment: .leading)
                            Text(Copy.money(item.1, "HKD")).frame(maxWidth: .infinity, alignment: .trailing)
                            Text((item.2 >= 0 ? "+" : "−") + Copy.money(abs(item.2), "HKD"))
                                .foregroundStyle(Ink.expense)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                        .font(.system(size: 13, weight: .medium)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                        .padding(.horizontal, 12).frame(minHeight: 44)
                    }
                }
                Text(Copy.zh ? "未來 12 期" : "Next 12 payments")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
                ViewThatFits(in: .horizontal) {
                    monthTable(owed: owed, rate: rate, pay: pay, showBalance: true).fixedSize(horizontal: true, vertical: false)
                    monthTable(owed: owed, rate: rate, pay: pay, showBalance: false)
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
    private var stressHeader: some View {
        HStack(spacing: 8) {
            Text(Copy.zh ? "加息" : "Rise").frame(width: 72, alignment: .leading)
            Text(Copy.zh ? "新供款" : "New payment").frame(maxWidth: .infinity, alignment: .trailing)
            Text(Copy.zh ? "增幅" : "Change").frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.muted)
        .padding(.horizontal, 12).padding(.top, 10).padding(.bottom, 4)
    }
    private func stressRows(owed: Double, rate: Double, pay: Double) -> [(String, Double, Double)] {
        let annual = rate > 1 ? rate / 100 : rate
        let base = installment(owed: owed, annual: annual, pay: pay)
        return [0.005, 0.01, 0.015, 0.02].map { shock in
            let next = installment(owed: owed, annual: annual + shock, pay: 0)
            return (String(format: "+%.2f%%", shock * 100), next, next - base)
        }
    }
    private func installment(owed: Double, annual: Double, pay: Double) -> Double {
        let months = monthsLeft()
        let stored = normalizedRate(book.rawRows("mortgage").first)
        if pay > 0, abs(annual - stored) < 0.000001 { return pay }
        let r = annual / 12
        if r == 0 { return owed / months }
        return owed * r / (1 - pow(1 + r, -months))
    }
    private func monthsLeft() -> Double {
        let n = (book.rawRows("mortgage").first?["remainingMonths"] as? NSNumber)?.doubleValue ?? 0
        return n > 0 ? n : 240
    }
    private func normalizedRate(_ row: [String: Any]?) -> Double {
        let rate = (row?["rate"] as? NSNumber)?.doubleValue ?? 0
        return rate > 1 ? rate / 100 : rate
    }
    private func monthTable(owed: Double, rate: Double, pay: Double, showBalance: Bool) -> some View {
        let rows = schedule(owed: owed, rate: rate, pay: pay)
        return Card {
            HStack(spacing: 8) {
                Text(Copy.zh ? "月份" : "Month").frame(width: 72, alignment: .leading)
                Text(Copy.zh ? "供款" : "Payment").frame(width: 108, alignment: .trailing)
                Text(Copy.zh ? "利息" : "Interest").frame(width: 108, alignment: .trailing)
                if showBalance { Text(Copy.zh ? "尚欠" : "Balance").frame(width: 132, alignment: .trailing) }
            }
            .font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.muted)
            .padding(.horizontal, 12).padding(.top, 10)
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                Hairline()
                HStack(spacing: 8) {
                    Text(row.0).foregroundStyle(Ink.muted).frame(width: 72, alignment: .leading)
                    Text(Copy.money(row.1, "HKD")).frame(width: 108, alignment: .trailing)
                    Text(Copy.money(row.2, "HKD")).foregroundStyle(Ink.expense).frame(width: 108, alignment: .trailing)
                    if showBalance { Text(Copy.money(row.3, "HKD")).frame(width: 132, alignment: .trailing) }
                }
                .font(.system(size: 13)).monospacedDigit().lineLimit(1)
                .padding(.horizontal, 12).frame(minHeight: 40)
            }
        }
    }
    private func schedule(owed: Double, rate: Double, pay: Double) -> [(String, Double, Double, Double)] {
        let annual = rate > 1 ? rate / 100 : rate
        let payment = installment(owed: owed, annual: annual, pay: pay)
        let r = annual / 12
        var balance = owed
        var rows: [(String, Double, Double, Double)] = []
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM"
        for i in 0..<12 {
            guard balance > 0.5 else { break }
            let interest = balance * r
            let principal = min(max(0, payment - interest), balance)
            balance = max(0, balance - principal)
            let date = Calendar.current.date(byAdding: .month, value: i, to: Date()) ?? Date()
            rows.append((formatter.string(from: date), payment, interest, balance))
        }
        return rows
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
    private var travel: some View {
        let today = TodayPage.dayKey(Date())
        let year = String(today.prefix(4))
        let current = book.trips.filter { $0.end >= today }.sorted { $0.start < $1.start }
        let past = book.trips.filter { $0.end < today }.sorted { $0.end > $1.end }
        let budget = book.trips.filter { $0.start.hasPrefix(year) || $0.end.hasPrefix(year) }.reduce(0) { $0 + $1.cashBudget }
        let linked = book.transactions.filter { !$0.planned && $0.type == "expense" && $0.date.hasPrefix(year) && !book.tripId(of: $0.id).isEmpty }.reduce(0) { $0 + book.toHKD($1.amount, $1.currency) }
        let travelIds = Set(book.categories.filter { Copy.name($0.name, $0.nameZh).contains("旅") || $0.name.lowercased().contains("travel") }.flatMap { cat in [cat.id] + book.categories.filter { $0.parentId == cat.id }.map(\.id) })
        let unlinked = book.transactions.filter { !$0.planned && $0.type == "expense" && $0.date.hasPrefix(year) && book.tripId(of: $0.id).isEmpty && travelIds.contains($0.categoryId) }.reduce(0) { $0 + book.toHKD($1.amount, $1.currency) }
        let ytd = linked + unlinked
        return VStack(alignment: .leading, spacing: 12) {
            Card {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Copy.zh ? "今年旅費" : "Travel this year").font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.accent)
                        Text(Copy.money(ytd, "HKD")).font(.system(size: 28, weight: .semibold)).monospacedDigit()
                        Text("/ " + (budget > 0 ? Copy.money(budget, "HKD") : (Copy.zh ? "未設定" : "Not set"))).font(.system(size: 12)).foregroundStyle(Ink.muted)
                    }
                    Spacer()
                    ZStack {
                        Ring(paid: budget > 0 ? min(ytd / budget, 1) : 0, size: 64, stroke: 5, tone: budget > 0 && ytd > budget ? Ink.expense : Ink.income)
                        Text(budget > 0 ? "\(Int((ytd / budget * 100).rounded()))%" : "—").font(.system(size: 11, weight: .semibold))
                    }
                }
                .padding(16)
                HStack(spacing: 8) {
                    livingTile(Copy.zh ? "已連結" : "Linked", Copy.money(linked, "HKD"))
                    livingTile(Copy.zh ? "未連結" : "Unlinked", Copy.money(unlinked, "HKD"))
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            HStack {
                Text(Copy.zh ? "旅程" : "Trips").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted)
                Spacer()
                Button { addTrip = true } label: { Image(systemName: "plus").frame(width: 44, height: 44) }.foregroundStyle(Ink.accent)
            }
            .padding(.horizontal, 16)
            ForEach(current) { trip in tripCard(trip, today: today) }
            if current.isEmpty { Text(Copy.zh ? "未有行程" : "No trips").foregroundStyle(Ink.muted).padding(.horizontal, 20) }
            if !past.isEmpty {
                Text(Copy.zh ? "已完結" : "Past trips").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20).padding(.top, 8)
                ForEach(past) { trip in tripCard(trip, today: today) }
            }
        }
        .sheet(isPresented: $addTrip) { RecordEdit(storeKey: "trips", rowId: nil) }
        .sheet(item: Binding(get: { editTrip.map { RowPick(id: $0) } }, set: { editTrip = $0?.id })) { pick in
            RecordEdit(storeKey: "trips", rowId: pick.id)
        }
    }
    private func tripCard(_ trip: Trip, today: String) -> some View {
        let paid = book.transactions.filter { book.tripId(of: $0.id) == trip.id && !$0.planned && $0.type == "expense" }.reduce(0) { $0 + book.toHKD($1.amount, $1.currency) }
        let scheduled = book.rawRows("adhocBudgets").filter { ($0["tripId"] as? String) == trip.id && $0["paidOn"] == nil }.reduce(0.0) { sum, row in
            let amount = (row["amount"] as? NSNumber)?.doubleValue ?? 0
            let currency = (row["currency"] as? String) ?? "HKD"
            return sum + book.toHKD(amount, currency)
        }
        let left = max(0, trip.cashBudget - paid - scheduled)
        let live = trip.start <= today && today <= trip.end
        return Button { editTrip = trip.id } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(Copy.name(trip.name, trip.nameZh)).font(.system(size: 16, weight: .semibold)).foregroundStyle(Ink.foreground)
                            if live { Text(Copy.zh ? "出發中" : "On trip").font(.system(size: 10, weight: .semibold)).padding(.horizontal, 6).padding(.vertical, 2).background(Color(red: 0.89, green: 0.97, blue: 0.91)).foregroundStyle(Ink.income).clipShape(Capsule()) }
                        }
                        Text("\(trip.start) – \(trip.end)").font(.system(size: 12)).foregroundStyle(Ink.muted)
                    }
                    Spacer()
                    if trip.cashBudget > 0 {
                        Text("\(Int(((paid + scheduled) / trip.cashBudget * 100).rounded()))%").font(.system(size: 13, weight: .semibold)).foregroundStyle(paid + scheduled > trip.cashBudget ? Ink.expense : Ink.income)
                    }
                }
                HStack {
                    Text((Copy.zh ? "已付 " : "Paid ") + Copy.money(paid, "HKD")).font(.system(size: 12)).foregroundStyle(Ink.expense)
                    Spacer()
                    Text((Copy.zh ? "預留 " : "Planned ") + Copy.money(scheduled, "HKD")).font(.system(size: 12)).foregroundStyle(Ink.watch)
                    Spacer()
                    Text((Copy.zh ? "尚餘 " : "Left ") + Copy.money(left, "HKD")).font(.system(size: 12)).foregroundStyle(Ink.income)
                }
            }
            .padding(16)
            .background(Ink.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, 16)
        }
        .buttonStyle(PressStyle())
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

struct CompareBars: View {
    var rows: [(String, Double, Double)]
    var body: some View {
        Canvas { context, size in
            let maxV = max(rows.map { max($0.1, $0.2) }.max() ?? 1, 1)
            let slot = size.width / CGFloat(max(rows.count, 1))
            let bar = min(8, slot * 0.28)
            for (index, row) in rows.enumerated() {
                let cx = slot * (CGFloat(index) + 0.5)
                func rect(_ value: Double, _ dx: CGFloat) -> CGRect {
                    let h = max(2, (size.height - 18) * value / maxV)
                    return CGRect(x: cx + dx, y: size.height - 16 - h, width: bar, height: h)
                }
                context.fill(Path(roundedRect: rect(row.1, -bar - 1), cornerRadius: 2), with: .color(Ink.faint))
                context.fill(Path(roundedRect: rect(row.2, 1), cornerRadius: 2), with: .color(Ink.accent))
            }
        }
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
                        ("regulars", Copy.zh ? "定期" : "Regulars", "wallet.pass"),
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
                    ])
                    label(Copy.zh ? "資料" : "Data")
                    Card {
                        HStack(spacing: 12) {
                            Image(systemName: "icloud").foregroundStyle(Ink.accent).frame(width: 22)
                            Text("iCloud").foregroundStyle(Ink.foreground)
                            Spacer()
                            Text(book.icloudOn ? (Copy.zh ? "已開啟" : "On") : (Copy.zh ? "未開啟" : "Off")).foregroundStyle(Ink.muted)
                        }.padding(.horizontal, 16).frame(minHeight: 52)
                        Hairline()
                        Button { backup() } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "arrow.up.icloud").frame(width: 22)
                                Text(Copy.zh ? "備份到 iCloud" : "Back up to iCloud")
                                Spacer()
                            }
                            .padding(.horizontal, 16).frame(minHeight: 52)
                        }.foregroundStyle(Ink.accent)
                        if !book.status.isEmpty {
                            Hairline()
                            Text(book.status).font(.system(size: 13)).foregroundStyle(Ink.muted).padding(16)
                        }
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
    private func backup() {
        guard let vc = topController() else { book.backupNow(); return }
        if LedgerStore.cloudAllowed { book.backupNow(); return }
        ICloudPrompt.ask(from: vc, force: LedgerStore.accessChoice() == "deny") { allowed in
            if allowed {
                LedgerStore.warmUp()
                if FileManager.default.ubiquityIdentityToken == nil { ICloudPrompt.askSettings(from: vc) }
                book.backupNow()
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
        case "regulars": return Copy.zh ? "定期" : "Regulars"
        case "adhoc": return Copy.zh ? "一次性" : "One-off"
        case "wishlist": return Copy.zh ? "想買" : "Wishlist"
        case "holdings": return Copy.zh ? "持倉" : "Holdings"
        case "retireAccounts": return Copy.zh ? "退休帳戶" : "Retirement accounts"
        case "deposits": return Copy.zh ? "定期存款" : "Deposits"
        case "categories": return Copy.zh ? "分類" : "Categories"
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
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Card {
                ForEach(book.rates.keys.sorted(), id: \.self) { item in
                    Button {
                        code = item
                        rate = String(format: "%g", book.rates[item] ?? 0)
                    } label: {
                        HStack(spacing: 12) {
                            Text(Self.flag(item)).font(.system(size: 22))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item).foregroundStyle(Ink.foreground)
                                Text(Copy.zh ? "每 1 港元" : "Per 1 HKD").font(.system(size: 11)).foregroundStyle(Ink.muted)
                            }
                            Spacer()
                            Text(String(format: "%.4f", book.rates[item] ?? 0)).monospacedDigit().foregroundStyle(Ink.foreground)
                        }
                        .padding(.horizontal, 16).frame(minHeight: 56)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            Card {
                HStack {
                    Text(code).foregroundStyle(Ink.foreground)
                    TextField(Copy.zh ? "每港元" : "Per HKD", text: $rate).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                }
                .padding(16)
            }
            Button(Copy.zh ? "儲存匯率" : "Save rate") {
                let row: [String: Any] = ["id": code, "currency": code, "perHkd": Double(rate.replacingOccurrences(of: ",", with: "")) ?? 0, "source": "manual"]
                book.saveRow("fxRates", row)
            }
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(Ink.accent)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.horizontal, 16)
        }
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
    private let icons = ["utensils", "train", "plane", "home", "wallet", "shield", "graduation", "piggy", "user", "film", "heart", "briefcase", "gift", "shopping", "car", "coffee"]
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
                    Text(Copy.zh ? "圖示" : "Icon").font(.system(size: 13)).foregroundStyle(Ink.muted).padding(.horizontal, 4)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                        ForEach(icons, id: \.self) { name in
                            Button { icon = name } label: {
                                Image(systemName: CategoryGrid.symbol(name))
                                    .font(.system(size: 20))
                                    .frame(width: 52, height: 52)
                                    .background(icon == name ? Ink.accentSoft : Ink.elevated)
                                    .clipShape(Circle())
                                    .foregroundStyle(icon == name ? Ink.accent : Ink.foreground)
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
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
