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
                default: RecordBrowser(storeKey: storeKey)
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
    private var slices: [(String, Double, Color)] {
        var totals: [String: Double] = [:]
        for tx in book.transactions where !tx.planned && tx.type == "expense" && tx.date.hasPrefix(month) {
            totals[tx.categoryId, default: 0] += book.toHKD(tx.amount, tx.currency)
        }
        return totals.sorted { $0.value > $1.value }.prefix(8).enumerated().map { index, pair in
            let name = book.categories.first { $0.id == pair.key }.map { Copy.name($0.name, $0.nameZh) } ?? (Copy.zh ? "其他" : "Other")
            return (name, pair.value, Ink.chart[index % Ink.chart.count])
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
        VStack(spacing: 12) {
            Text(Copy.money(slices.reduce(0) { $0 + $1.1 }, "HKD"))
                .font(.system(size: 32, weight: .semibold)).monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
            Card {
                Donut(slices: slices.map { ($0.1, $0.2) }).frame(height: 220).padding(16)
            }
            Card {
                ForEach(Array(slices.enumerated()), id: \.offset) { index, slice in
                    if index > 0 { Hairline() }
                    HStack {
                        Circle().fill(slice.2).frame(width: 10, height: 10)
                        Text(slice.0).foregroundStyle(Ink.foreground)
                        Spacer()
                        Text(Copy.money(slice.1, "HKD")).monospacedDigit().foregroundStyle(Ink.muted)
                    }
                    .padding(.horizontal, 16).frame(minHeight: 48)
                }
            }
        }
    }
    private var flow: some View {
        let income = book.income(in: month)
        let spent = book.spent(in: month)
        return Card {
            FlowRibbon(income: income, spent: spent).frame(height: 220).padding(16)
            HStack {
                Text(Copy.zh ? "收入" : "Income").foregroundStyle(Ink.muted)
                Spacer(); Text(Copy.money(income, "HKD")).foregroundStyle(Ink.income).monospacedDigit()
            }.padding(.horizontal, 16)
            HStack {
                Text(Copy.zh ? "支出" : "Spent").foregroundStyle(Ink.muted)
                Spacer(); Text(Copy.money(spent, "HKD")).foregroundStyle(Ink.expense).monospacedDigit()
            }.padding(.horizontal, 16).padding(.bottom, 16)
        }
    }
    private var trends: some View {
        let months = (0..<6).reversed().compactMap { offset -> (String, Double, Double, Double)? in
            let cal = Calendar.current
            guard let date = cal.date(byAdding: .month, value: -offset, to: Date()) else { return nil }
            let key = TodayPage.monthKey(date)
            let income = book.income(in: key)
            let spent = book.spent(in: key)
            return (String(key.suffix(2)), income, spent, income - spent)
        }
        return Card { TrendChart(rows: months).frame(height: 220).padding(16) }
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
                        HStack {
                            Text(item).foregroundStyle(Ink.foreground)
                            Spacer()
                            Text(String(format: "%.4f", book.rates[item] ?? 0)).monospacedDigit().foregroundStyle(Ink.muted)
                        }
                        .padding(.horizontal, 16).frame(minHeight: 48)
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
}

struct CategoryEditor: View {
    @EnvironmentObject private var book: Book
    @State private var name = ""
    @State private var kind = "expense"
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Card {
                TextField(Copy.zh ? "新分類" : "New category", text: $name).padding(16)
                Hairline()
                HStack {
                    ForEach(["expense", "income"], id: \.self) { item in
                        Button(item == "expense" ? (Copy.zh ? "支出" : "Expense") : (Copy.zh ? "收入" : "Income")) { kind = item }
                            .foregroundStyle(kind == item ? Ink.accent : Ink.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                }
            }
            Button(Copy.zh ? "加入分類" : "Add category") {
                let trimmed = name.trimmingCharacters(in: .whitespaces)
                guard !trimmed.isEmpty else { return }
                book.addCategory(name: trimmed, kind: kind)
                name = ""
            }
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(Ink.accent)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.horizontal, 16)
            Card {
                ForEach(book.categories.filter { $0.parentId.isEmpty }) { cat in
                    HStack {
                        Text(Copy.name(cat.name, cat.nameZh)).foregroundStyle(Ink.foreground)
                        Spacer()
                        Text(cat.kind == "income" ? (Copy.zh ? "收入" : "Income") : (Copy.zh ? "支出" : "Expense")).foregroundStyle(Ink.muted)
                    }
                    .padding(.horizontal, 16).frame(minHeight: 48)
                }
            }
        }
    }
}
