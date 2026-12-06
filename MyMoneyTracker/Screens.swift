import SwiftUI
import UIKit

struct AppShell: View {
    @EnvironmentObject private var book: Book
    @ObservedObject private var settings = AppSettings.shared
    @State private var tab: NavSlot = .today
    @State private var adding = false
    @State private var isExternal = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let _ = settings.paintTick
        GeometryReader { geo in
            let layout = LayoutMetrics.resolve(size: geo.size, isExternal: isExternal)
            ZStack {
                Ink.background.ignoresSafeArea()
                wallpaperLayer
                systemTabShell
                    .environment(\.layoutMetrics, layout)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background(ExternalWindowReader { isExternal = $0 })
            .environment(\.layoutMetrics, layout)
        }
        .scaleEffect(settings.effectiveScale, anchor: .top)
        .sheet(isPresented: $adding) { AddSheet() }
        .overlay { if !book.ready { gate } }
        .overlay { if settings.appLockEnabled && !settings.unlocked { LockGateView() } }
        .onAppear {
            if !book.ready { book.bootstrap() }
            if book.pendingAdd != nil { adding = true }
            if !tabSlots.contains(tab) { tab = tabSlots.first ?? .today }
        }
        .onChange(of: book.pendingAdd) { _, _ in
            if book.pendingAdd != nil { adding = true }
        }
        .sheet(isPresented: Binding(
            get: { book.pendingTripEstimate != nil || book.pendingTripProposal != nil || book.pendingTripLink != nil },
            set: { if !$0 { book.pendingTripEstimate = nil; book.pendingTripProposal = nil; book.pendingTripLink = nil } }
        )) {
            TripPlannerInboxSheet()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { settings.lockNow() }
        }
        .onChange(of: settings.accessMode) { _, _ in
            if !tabSlots.contains(tab) { tab = tabSlots.first ?? .today }
            settings.bumpPaint()
        }
        .onReceive(NotificationCenter.default.publisher(for: .moneyTrackerOpenURL)) { note in
            if let url = note.object as? URL { book.applyAddLink(url) }
        }
    }

    /// System `TabView` only — Duo moves tabs into the vertical system toolbar on the
    /// outer cover and on landscape inner. Do not use `.sidebarAdaptable` / `.sidebar`
    /// placement: that is a leading sidebar and can hide the bottom tab bar in portrait.
    @ViewBuilder
    private var systemTabShell: some View {
        if #available(iOS 18.0, *) {
            TabView(selection: $tab) {
                ForEach(tabSlots) { slot in
                    Tab(slot.title, systemImage: settings.icon(for: slot), value: slot) {
                        tabRoot(for: slot)
                    }
                }
            }
        } else {
            TabView(selection: $tab) {
                ForEach(tabSlots) { slot in
                    tabRoot(for: slot)
                        .tabItem { Label(slot.title, systemImage: settings.icon(for: slot)) }
                        .tag(slot)
                }
            }
        }
    }

    @ViewBuilder
    private func tabRoot(for slot: NavSlot) -> some View {
        switch slot {
        case .today:
            TodayPage(adding: $adding)
        case .assets:
            AssetsPage(adding: $adding)
        case .budget:
            BudgetPage()
        case .reports:
            ReportsPage()
        case .more:
            MorePage()
        }
    }

    private var tabSlots: [NavSlot] {
        settings.accessMode == .kid
            ? [.today, .assets, .budget, .more]
            : [.today, .assets, .budget, .reports, .more]
    }

    @ViewBuilder
    private var wallpaperLayer: some View {
        if settings.wallpaperMode != .none, let img = settings.loadWallpaperImage() {
            Image(uiImage: img)
                .resizable()
                .scaledToFill()
                .opacity(settings.wallpaperOpacity)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
    }

    private var gate: some View {
        ZStack {
            Ink.background.ignoresSafeArea()
            Text("HK Life Money").font(.system(size: 15)).foregroundStyle(Ink.muted)
        }
    }

}

struct TodayPage: View {
    @EnvironmentObject private var book: Book
    @Binding var adding: Bool
    @State private var month = Self.monthKey(Date())
    @State private var day = Self.dayKey(Date())
    @State private var showSummary = false
    @State private var searching = false
    @State private var scheduleOpen = true
    @State private var postConfirm: PlanRow? = nil
    @State private var systemVerticalBar = false
    @Environment(\.layoutMetrics) private var layout
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    /// Duo vertical toolbar pose: system edge, external screen, or landscape.
    private var useToolbarAdd: Bool {
        if systemVerticalBar { return true }
        if layout.prefersVerticalSystemChrome { return true }
        if verticalSizeClass == .compact { return true }
        return false
    }

    var body: some View {
        let _ = book.localeTick
        let _ = book.bagTick
        let spent = book.spent(in: month)
        let income = book.income(in: month)
        let cap = book.monthCap
        let thisMonth = month == Self.monthKey(Date())
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        header
                        if layout.todaySpread {
                            todaySpread(spent: spent, income: income, cap: cap, thisMonth: thisMonth)
                        } else {
                            todayStack(spent: spent, income: income, cap: cap, thisMonth: thisMonth)
                        }
                    }
                    .padding(.bottom, useToolbarAdd ? 24 : 96)
                }
                .background(Ink.background)
                // Phone / inner portrait: content FAB. Vertical Duo bar: system toolbar item instead.
                if !searching && !useToolbarAdd && layout.showsContentFAB {
                    DuoSafeFAB(action: { adding = true }) {
                        Image(systemName: "plus")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 56, height: 56)
                            .background(Ink.accent)
                            .clipShape(Circle())
                            .shadow(color: .black.opacity(0.16), radius: 8, y: 4)
                            .accessibilityLabel(Copy.zh ? "記一筆" : "Add")
                    }
                }
                if searching { SearchCover(open: $searching) }
            }
            .background(ToolbarVerticalBarProbe(active: $systemVerticalBar))
            // Keep navigation chrome available so Duo can lift toolbar items into the vertical bar.
            // Custom month header stays in content; hide only the default title chrome when using the FAB pose.
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(useToolbarAdd ? .automatic : .hidden, for: .navigationBar)
            .toolbar {
                if useToolbarAdd {
                    ToolbarItem(placement: .primaryAction) {
                        Button { adding = true } label: {
                            Label(Copy.zh ? "記一筆" : "Add", systemImage: "plus")
                        }
                    }
                }
            }
            .confirmationDialog(
                Copy.zh ? "入帳？" : "Post this?",
                isPresented: Binding(get: { postConfirm != nil }, set: { if !$0 { postConfirm = nil } }),
                titleVisibility: .visible,
                presenting: postConfirm
            ) { row in
                Button(Copy.zh ? "入帳" : "Post") { postPlanned(row) }
                Button(Copy.zh ? "取消" : "Cancel", role: .cancel) { postConfirm = nil }
            } message: { row in
                Text(row.title + " · " + Copy.money(row.amount, row.currency))
            }
        }
    }

    @ViewBuilder
    private func todayStack(spent: Double, income: Double, cap: Double, thisMonth: Bool) -> some View {
        ForEach(tripsOnSelectedDay) { trip in
            tripCard(trip).padding(.top, 8)
        }
        Card {
            MonthCalendar(month: month, selected: day, marks: marks, plannedMarks: plannedMarks) { picked in
                day = picked
                month = String(picked.prefix(7))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 10)
        }
        .padding(.top, 12)
        monthSummaryBlock(spent: spent, income: income, cap: cap, thisMonth: thisMonth)
        dayBlock
    }

    @ViewBuilder
    private func todaySpread(spent: Double, income: Double, cap: Double, thisMonth: Bool) -> some View {
        let trips = tripsOnSelectedDay
        if !trips.isEmpty, !layout.short {
            ForEach(trips) { trip in
                tripCard(trip).padding(.top, 8)
            }
        }
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                if !trips.isEmpty, layout.short {
                    ForEach(trips) { trip in tripCard(trip).padding(.top, 8) }
                }
                Card {
                    MonthCalendar(month: month, selected: day, marks: marks, plannedMarks: plannedMarks) { picked in
                        day = picked
                        month = String(picked.prefix(7))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 10)
                }
                .padding(.top, 12)
                monthSummaryBlock(spent: spent, income: income, cap: cap, thisMonth: thisMonth)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            dayBlock
                .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .padding(.horizontal, 4)
    }

    @ViewBuilder
    private func monthSummaryBlock(spent: Double, income: Double, cap: Double, thisMonth: Bool) -> some View {
        Button { showSummary.toggle() } label: {
            HStack(spacing: 4) {
                Text(showSummary ? (Copy.zh ? "隱藏本月摘要" : "Hide month summary") : (Copy.zh ? "顯示本月摘要" : "Show month summary"))
                Image(systemName: "chevron.down").rotationEffect(.degrees(showSummary ? 180 : 0))
            }
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Ink.accent)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
        }
        .buttonStyle(PressStyle())
        if showSummary {
            summaryCard(income: income, spent: spent)
            if thisMonth {
                summaryCard(rows: budgetRows(spent: spent, cap: cap))
                Text(Copy.zh ? "幫你控制節奏嘅參考數，唔係現金結餘。" : "A guide to pace yourself — not your cash balance.")
                    .font(.system(size: 12))
                    .foregroundStyle(Ink.faint)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 4)
            }
        }
        if thisMonth {
            // Web SectionLabel — muted, not uppercase (EN title overflowed).
            Text(Copy.zh ? "本月預算" : "This month’s budget")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Ink.muted)
                .padding(.horizontal, 20)
                .padding(.top, 12)
            goalRow(spent: spent, cap: cap)
                .padding(.horizontal, 16)
                .padding(.top, 8)
        }
    }

    private var header: some View {
        VStack(spacing: 0) {
            HStack(alignment: .lastTextBaseline) {
                Text(monthTitle).font(.system(size: 30, weight: .heavy)).foregroundStyle(Ink.foreground).lineLimit(1)
                Spacer(minLength: 8)
                Button { book.flipLocale() } label: { Text(Copy.zh ? "繁" : "EN").font(.system(size: 15, weight: .bold)).frame(width: 44, height: 44) }
                Button { searching = true } label: { Image(systemName: "magnifyingglass").font(.system(size: 20)).frame(width: 44, height: 44) }
                if !useToolbarAdd {
                    Button { adding = true } label: { Image(systemName: "plus").font(.system(size: 24)).frame(width: 44, height: 44) }
                }
            }
            .foregroundStyle(Ink.accent)
            .padding(.horizontal, 12)
            HStack {
                Button { shift(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                Button {
                    month = Self.monthKey(Date())
                    day = Self.dayKey(Date())
                } label: {
                    Text(Copy.zh ? "今天" : "Today")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(month == Self.monthKey(Date()) ? Ink.muted : Ink.accent)
                        .frame(minWidth: 64)
                }
                .disabled(month == Self.monthKey(Date()))
                Button { shift(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }
            }
            .foregroundStyle(Ink.accent)
            .frame(maxWidth: .infinity)
        }
    }

    private func summaryCard(income: Double, spent: Double) -> some View {
        let net = income - spent
        return Card {
            summaryLine(Copy.zh ? "本月收入" : "Income this month", Copy.money(income, "HKD"), Ink.income)
            Hairline()
            summaryLine(Copy.zh ? "本月開支" : "Expense this month", Copy.money(spent, "HKD"), Ink.expense)
            Hairline()
            summaryLine(Copy.zh ? "淨現金流" : "Net cash flow", (net >= 0 ? "+" : "−") + Copy.money(abs(net), "HKD"), net >= 0 ? Ink.income : Ink.expense)
        }
        .padding(.bottom, 8)
    }

    private func summaryCard(rows: [(String, String)]) -> some View {
        Card {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 { Hairline() }
                summaryLine(row.0, row.1, Ink.foreground)
            }
        }
        .padding(.bottom, 8)
    }

    private func summaryLine(_ label: String, _ value: String, _ tone: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .foregroundStyle(Ink.foreground)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(value)
                .font(.system(size: 16, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(tone)
                .fixedSize()
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(minHeight: 48, alignment: .center)
    }

    private func budgetRows(spent: Double, cap: Double) -> [(String, String)] {
        // Web today.tsx: remaining (+ noCapSet), daily when capped, always remainingDisc.
        let a = book.monthBudgetActuals(month: month, spent: spent, cap: cap)
        let leftLabel = cap > 0
            ? (Copy.zh ? "本月尚可花" : "Left to spend")
            : (Copy.zh ? "本月尚可花 · 未設本月上限" : "Left to spend · No monthly cap set")
        var rows: [(String, String)] = [(leftLabel, cap > 0 ? Copy.money(a.remaining, "HKD") : "—")]
        if cap > 0, a.daysRemaining > 0 {
            rows.append((
                Copy.zh ? "每日尚可花 · 尚餘 \(a.daysRemaining) 日" : "Per day left · \(a.daysRemaining) days left",
                Copy.money(max(0, a.dailyAllowed), "HKD")
            ))
        }
        rows.append((Copy.zh ? "預計仲會使" : "Still expected to spend", Copy.money(a.remainingDisc, "HKD")))
        return rows
    }

    private func goalRow(spent: Double, cap: Double) -> some View {
        let tone: Color = cap > 0 && spent > cap ? Ink.expense : cap > 0 && spent > cap * 0.9 ? Ink.watch : Ink.income
        let a = book.monthBudgetActuals(month: month, spent: spent, cap: cap)
        let expected = a.expected
        let expectedLabel = Copy.zh ? "預計本月開支" : "Expected this month"
        let capLabel = Copy.zh ? "每月上限" : "Monthly total"
        return HStack(alignment: .top, spacing: 12) {
            ZStack {
                Ring(paid: cap > 0 ? spent / cap : 0, size: 40, stroke: 3, tone: tone)
                Image(systemName: "wallet.pass").font(.system(size: 13)).foregroundStyle(tone)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.zh ? "本月開支" : "Expense this month")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Ink.foreground)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(expectedLabel): \(Copy.money(expected, "HKD"))")
                    .font(.system(size: 12))
                    .foregroundStyle(Ink.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if cap > 0 {
                    Text("\(capLabel) \(Copy.money(cap, "HKD"))")
                        .font(.system(size: 12))
                        .foregroundStyle(Ink.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(Copy.money(spent, "HKD"))
                .font(.system(size: 18, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Ink.foreground)
                .fixedSize()
                .layoutPriority(1)
        }
        .padding(14)
        .background(Ink.elevated)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func expectedSpend() -> Double {
        let spent = book.spent(in: month)
        return book.monthBudgetActuals(month: month, spent: spent, cap: book.monthCap).expected
    }

    private var dayBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(Copy.zh ? "當日交易" : "This date")
                    .font(.system(size: 15, weight: .heavy))
                    .textCase(.uppercase)
                    .foregroundStyle(Ink.accent)
                Spacer()
                if !dayRows.isEmpty {
                    Text(signed(dayNet)).font(.system(size: 14, weight: .semibold)).monospacedDigit()
                        .foregroundStyle(dayNet > 0 ? Ink.income : dayNet < 0 ? Ink.expense : Ink.muted)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            Hairline().padding(.top, 4)
            Text(longDay).font(.system(size: 12)).foregroundStyle(Ink.muted).padding(.horizontal, 20).padding(.top, 8)
            if dayRows.isEmpty {
                VStack(spacing: 12) {
                    Text(Copy.zh ? "呢日未有紀錄。" : "Nothing recorded for this day.").foregroundStyle(Ink.muted)
                    Button { adding = true } label: {
                        Text(Copy.zh ? "記一筆" : "Add one")
                            .font(.system(size: 14, weight: .bold))
                            .textCase(.uppercase)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 20)
                            .frame(height: 52)
                            .background(Ink.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                }
                .frame(maxWidth: .infinity)
                .padding(20)
                .background(Ink.elevated)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .padding(16)
            } else {
                ForEach(Array(dayRows.enumerated()), id: \.element.id) { index, tx in
                    if index > 0 { Hairline() }
                    NavigationLink { TxDetail(tx: tx) } label: { TxLine(tx: tx) }.buttonStyle(PressStyle())
                }
            }
            if !planned.isEmpty {
                Button { scheduleOpen.toggle() } label: {
                    HStack {
                        Text(Copy.zh ? "本月預定" : "Still to come")
                            .font(.system(size: 15, weight: .heavy))
                            .textCase(.uppercase)
                            .foregroundStyle(Ink.accent)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .rotationEffect(.degrees(scheduleOpen ? 180 : 0))
                            .foregroundStyle(Ink.accent)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .frame(minHeight: 44)
                }
                .buttonStyle(PressStyle())
                if scheduleOpen {
                    ForEach(planned) { row in
                        Button { postConfirm = row } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.title).foregroundStyle(Ink.foreground)
                                    Text(row.date + " · " + row.kind).font(.system(size: 12)).foregroundStyle(Ink.muted)
                                }
                                Spacer()
                                let income = row.txnType == "income"
                                AmountWithHkd(
                                    amount: income ? row.amount : -row.amount,
                                    currency: row.currency,
                                    sign: true,
                                    font: .system(size: 16, weight: .regular),
                                    color: income ? Ink.income : Ink.expense
                                )
                            }
                            .padding(.horizontal, 20)
                            .frame(minHeight: 56)
                        }
                        .buttonStyle(PressStyle())
                        Hairline()
                    }
                }
            }
        }
    }

    private func signed(_ n: Double) -> String {
        if n > 0 { return "+" + Copy.money(n, "HKD") }
        if n < 0 { return "−" + Copy.money(abs(n), "HKD") }
        return Copy.money(0, "HKD")
    }
    private var dayNet: Double { dayIncome - daySpent }
    private var dayIncome: Double { dayRows.filter { $0.type == "income" }.reduce(0) { $0 + book.toHKD($1.amount, $1.currency) } }
    private var daySpent: Double { dayRows.filter { $0.type == "expense" }.reduce(0) { $0 + book.toHKD($1.amount, $1.currency) } }
    private var longDay: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: Copy.zh ? "zh_HK" : "en_US")
        f.dateFormat = Copy.zh ? "M月d日 EEEE" : "EEEE, d MMM yyyy"
        let p = DateFormatter()
        p.locale = Locale(identifier: "en_US_POSIX")
        p.dateFormat = "yyyy-MM-dd"
        return p.date(from: day).map { f.string(from: $0) } ?? day
    }
    private func daysLeft() -> Int {
        guard month == Self.monthKey(Date()) else { return 0 }
        let cal = Calendar.current
        let today = Date()
        let dayNo = cal.component(.day, from: today)
        let count = cal.range(of: .day, in: .month, for: today)?.count ?? 30
        return max(1, count - dayNo + 1)
    }
    private func double(_ value: Any?) -> Double {
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String, let n = Double(s) { return n }
        return 0
    }

    private func tripCard(_ trip: Trip) -> some View {
        // Web ActiveTripCard — chip, date range · day index, spent today/total, budget left/over.
        let split = book.tripMoneySplit(for: trip.id)
        let budget = max(0, trip.cashBudget)
        let used = TripsCalc.budgetUsed(spent: split.total, budget: budget)
        let hasBudget = budget > 0
        let over = hasBudget && split.total > budget
        let tone: Color = over ? Ink.expense : (hasBudget && used.pct > 0.9 ? Ink.watch : Ink.income)
        let pct = Int((used.pct * 100).rounded())
        let daySpend = book.transactions.filter {
            !$0.planned && book.tripId(of: $0.id) == trip.id && $0.date == day && $0.type == "expense"
        }
        .reduce(0.0) { $0 + book.toHKD($1.amount, $1.currency) }
        let idx = TripsCalc.dayIndex(start: trip.start, end: trip.end, iso: day)
        let todayKey = Self.dayKey(Date())
        let dayLabel: String = {
            if day == todayKey { return Copy.zh ? "今日花費" : "Spent today" }
            return Copy.zh ? "\(Copy.mdLabel(day)) 花費" : "Spent \(Copy.mdLabel(day))"
        }()
        let budgetLine: String = {
            if !hasBudget { return Copy.zh ? "未設旅程預算" : "No trip budget set" }
            let amount = Copy.money(abs(used.remaining), "HKD")
            let top = Copy.money(budget, "HKD")
            if over {
                return Copy.zh ? "預算 \(top)，超出 \(amount)" : "\(amount) over \(top)"
            }
            return Copy.zh ? "預算 \(top)，尚餘 \(amount)" : "\(amount) left of \(top)"
        }()
        let scheduledExtra = split.scheduled > 0
            ? (Copy.zh ? " · 另有 \(Copy.money(split.scheduled, "HKD")) 已排程" : " · +\(Copy.money(split.scheduled, "HKD")) scheduled")
            : ""
        return NavigationLink {
            TripDetailView(tripId: trip.id)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .center, spacing: 6) {
                            Text(Copy.name(trip.name, trip.nameZh))
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Ink.foreground)
                                .lineLimit(2)
                            Text(Copy.zh ? "進行中" : "On trip")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Ink.accent)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Ink.accentSoft)
                                .clipShape(Capsule())
                        }
                        Text(
                            "\(Copy.dateRangeLabel(start: trip.start, end: trip.end)) · "
                            + (Copy.zh ? "第 \(idx.day) 日／共 \(idx.total) 日" : "Day \(idx.day) of \(idx.total)")
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(Ink.muted)
                        .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Ink.faint)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)

                HStack(alignment: .center, spacing: 14) {
                    ZStack {
                        Ring(
                            paid: hasBudget ? split.paid / budget : 0,
                            extra: hasBudget ? split.scheduled / budget : 0,
                            size: 64,
                            stroke: 5,
                            tone: tone
                        )
                        Text(hasBudget ? "\(pct)%" : "—")
                            .font(.system(size: 12, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(over ? Ink.expense : (hasBudget ? Ink.foreground : Ink.faint))
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top, spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(dayLabel)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Ink.muted)
                                    .lineLimit(1)
                                Text(Copy.money(daySpend, "HKD"))
                                    .font(.system(size: 16, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Ink.foreground)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(Copy.zh ? "旅程已花" : "Spent so far")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Ink.muted)
                                    .lineLimit(1)
                                Text(Copy.money(split.paid, "HKD"))
                                    .font(.system(size: 16, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Ink.foreground)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        Text(budgetLine + scheduledExtra)
                            .font(.system(size: 12))
                            .foregroundStyle(over ? Ink.expense : Ink.muted)
                            .lineLimit(2)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Ink.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, 16)
        }
        .buttonStyle(PressStyle())
    }

    private var tripsOnSelectedDay: [Trip] {
        book.trips.filter {
            $0.status != "cancelled" && !$0.start.isEmpty && !$0.end.isEmpty && $0.start <= day && day <= $0.end
        }
    }
    private var marks: Set<String> {
        Set(book.transactions.filter { !$0.planned && $0.date.hasPrefix(month) }.map(\.date))
    }
    private var plannedMarks: Set<String> {
        Set(planned.map(\.date)).subtracting(marks)
    }

    private func postPlanned(_ row: PlanRow) {
        let account = row.accountId.isEmpty ? (book.accounts.first { !$0.hidden }?.id ?? "") : row.accountId
        let type = row.txnType == "income" ? "income" : "expense"
        book.addTransaction(
            type: type,
            amount: row.amount,
            accountId: account,
            toAccountId: "",
            categoryId: row.categoryId,
            date: row.date,
            note: row.title,
            recurringId: row.kind.contains("Regular") || row.kind.contains("固定") ? row.sourceId : ""
        )
        if row.kind.contains("One-off") || row.kind.contains("一次性") {
            // mark adhoc paidOn via raw bag when possible
            var rows = book.rawRows("adhocBudgets")
            if let idx = rows.firstIndex(where: { RegularsCalc.string($0["id"]) == row.sourceId }) {
                rows[idx]["paidOn"] = row.date
                book.replaceRawRows("adhocBudgets", rows)
            }
        }
        postConfirm = nil
    }
    private var dayRows: [Txn] {
        book.transactions.filter { !$0.planned && $0.date == day }
    }
    private var planned: [PlanRow] {
        let today = Self.dayKey(Date())
        var rows: [PlanRow] = []
        for row in book.rawRows("recurring") {
            let type = (row["type"] as? String) ?? "expense"
            guard type == "expense" || type == "income" else { continue }
            for next in RegularsCalc.dueDatesInMonth(row, month: month) where next >= today {
                let amount = RegularsCalc.number(row["amount"])
                let title = Copy.name((row["label"] as? String) ?? "", (row["labelZh"] as? String) ?? "")
                let label = type == "income" ? (Copy.zh ? "固定收入" : "Regular income") : (Copy.zh ? "固定收支" : "Regular")
                let sid = (row["id"] as? String) ?? next
                rows.append(PlanRow(id: "r-\(sid)-\(next)", title: title.isEmpty ? label : title, date: next, amount: amount, currency: (row["currency"] as? String) ?? "HKD", categoryId: (row["categoryId"] as? String) ?? "", kind: label, txnType: type, sourceId: sid, accountId: (row["accountId"] as? String) ?? ""))
            }
        }
        for row in book.rawRows("adhocBudgets") {
            if row["paidOn"] != nil { continue }
            let date = (row["date"] as? String) ?? ""
            let when = (row["month"] as? String) ?? String(date.prefix(7))
            guard when == month, date.isEmpty || date >= today else { continue }
            let amount = (row["amount"] as? NSNumber)?.doubleValue ?? 0
            let title = Copy.name((row["label"] as? String) ?? "", (row["labelZh"] as? String) ?? "")
            let sid = (row["id"] as? String) ?? date
            rows.append(PlanRow(id: "a-\(sid)", title: title, date: date.isEmpty ? month + "-01" : date, amount: amount, currency: (row["currency"] as? String) ?? "HKD", categoryId: (row["categoryId"] as? String) ?? "", kind: Copy.zh ? "一次性" : "One-off", txnType: "expense", sourceId: sid, accountId: (row["accountId"] as? String) ?? ""))
        }
        return rows.sorted { $0.date < $1.date }
    }
    private var monthTitle: String { Copy.monthTitle(month) }
    private func shift(_ delta: Int) {
        var c = DateComponents(); c.year = Int(month.prefix(4)); c.month = Int(month.suffix(2)); c.day = 1
        let cal = Calendar.current
        guard let date = cal.date(from: c), let next = cal.date(byAdding: .month, value: delta, to: date) else { return }
        month = Self.monthKey(next)
        day = Self.dayKey(next)
    }
    static func monthKey(_ date: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM"; return f.string(from: date)
    }
    static func dayKey(_ date: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"; return f.string(from: date)
    }
}

struct PlanRow: Identifiable {
    var id, title, date: String
    var amount: Double
    var currency, categoryId, kind: String
    var txnType: String
    var sourceId: String
    var accountId: String
}

struct SearchCover: View {
    @EnvironmentObject private var book: Book
    @Binding var open: Bool
    @State private var query = ""
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { open = false } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }.foregroundStyle(Ink.accent)
                Text(Copy.zh ? "搜尋" : "Search").font(.system(size: 20, weight: .bold)).foregroundStyle(Ink.foreground)
                Spacer()
            }
            .padding(.horizontal, 8)
            .background(Ink.background)
            TextField(Copy.zh ? "搜尋" : "Search", text: $query)
                .padding(12)
                .background(Ink.elevated)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            ScrollView {
                if !extraHits.isEmpty {
                    Text(Copy.zh ? "相關" : "Matches").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted)
                        .padding(.horizontal, 20).padding(.top, 12)
                    Card {
                        ForEach(Array(extraHits.enumerated()), id: \.offset) { index, row in
                            if index > 0 { Hairline() }
                            HStack {
                                Text(row.0).font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.accent).frame(width: 64, alignment: .leading)
                                Text(row.1).foregroundStyle(Ink.foreground).lineLimit(2)
                                Spacer()
                            }
                            .padding(.horizontal, 16).frame(minHeight: 48)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                if hits.isEmpty && extraHits.isEmpty {
                    Text(Copy.zh ? "搵唔到" : "No matches").foregroundStyle(Ink.muted).frame(maxWidth: .infinity).padding(.top, 32)
                } else if !hits.isEmpty {
                    ForEach(grouped, id: \.0) { month, rows in
                        Text(month).font(.system(size: 15, weight: .heavy)).textCase(.uppercase).foregroundStyle(Ink.accent)
                            .padding(.horizontal, 20).padding(.top, 16)
                        Hairline()
                        ForEach(Array(rows.enumerated()), id: \.element.id) { index, tx in
                            if index > 0 { Hairline() }
                            NavigationLink { TxDetail(tx: tx) } label: { TxLine(tx: tx) }.buttonStyle(PressStyle())
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Ink.background)
    }
    private var hits: [Txn] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let list = book.transactions.filter { tx in
            if tx.planned { return false }
            if q.isEmpty { return true }
            let cat = book.categories.first { $0.id == tx.categoryId }
            let acc = book.accounts.first { $0.id == tx.accountId }
            let hay = [tx.note, tx.payee, tx.payeeZh, cat?.name ?? "", cat?.nameZh ?? "", acc?.name ?? "", acc?.nameZh ?? "", tx.amount.description, tx.date]
                .joined(separator: " ").lowercased()
            return hay.contains(q)
        }
        return list.sorted { $0.date > $1.date }
    }
    private var extraHits: [(String, String)] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        var rows: [(String, String)] = []
        for a in book.accounts where !a.hidden {
            let title = Copy.name(a.name, a.nameZh)
            if title.lowercased().contains(q) {
                rows.append((Copy.zh ? "帳戶" : "Account", "\(title) · \(Copy.money(a.balance, a.currency))"))
            }
        }
        for c in book.categories {
            let title = Copy.name(c.name, c.nameZh)
            if title.lowercased().contains(q) {
                rows.append((Copy.zh ? "分類" : "Category", title))
            }
        }
        for row in book.rawRows("recurring") {
            let title = (row["label"] as? String) ?? (row["name"] as? String) ?? ""
            let titleZh = (row["labelZh"] as? String) ?? (row["nameZh"] as? String) ?? ""
            let name = Copy.name(title, titleZh)
            if name.lowercased().contains(q) {
                rows.append((Copy.zh ? "固定收支" : "Regular", name))
            }
        }
        for h in HoldingsCalc.parse(book.rawRows("holdings")) {
            if h.symbol.lowercased().contains(q) || h.name.lowercased().contains(q) {
                rows.append((Copy.holdings, "\(h.title) · \(Copy.money(h.lastPrice, h.currency))"))
            }
        }
        return Array(rows.prefix(12))
    }
    private var grouped: [(String, [Txn])] {
        var order: [String] = []
        var map: [String: [Txn]] = [:]
        for tx in hits {
            let key = String(tx.date.prefix(7))
            if map[key] == nil { order.append(key) }
            map[key, default: []].append(tx)
        }
        return order.map { ($0, map[$0] ?? []) }
    }
}

struct TxLine: View {
    @EnvironmentObject private var book: Book
    let tx: Txn
    var body: some View {
        let transfer = tx.type == "transfer"
        let spend = tx.type == "expense"
        let signedAmt: Double = {
            if transfer { return tx.amount }
            if spend { return -tx.amount }
            return tx.amount
        }()
        let tone: Color = {
            if transfer { return Ink.muted }
            if spend { return Ink.expense }
            return Ink.income
        }()
        let fx = book.txnFxToHkd(of: tx.id)
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 15, weight: .medium)).foregroundStyle(Ink.foreground).lineLimit(1)
                Text(meta).font(.system(size: 12)).foregroundStyle(Ink.muted).lineLimit(1)
            }
            Spacer(minLength: 8)
            AmountWithHkd(
                amount: signedAmt,
                currency: tx.currency,
                fxToHkd: fx > 0 ? fx : nil,
                sign: !transfer,
                font: .system(size: 16, weight: .semibold),
                color: tone
            )
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 56)
    }
    private var title: String {
        let note = Copy.name(tx.payee, tx.payeeZh)
        if !note.isEmpty { return note }
        if let cat = book.categories.first(where: { $0.id == tx.categoryId }) { return Copy.name(cat.name, cat.nameZh) }
        return tx.type == "income" ? (Copy.zh ? "收入" : "Income") : tx.type == "transfer" ? (Copy.zh ? "轉帳" : "Transfer") : (Copy.zh ? "支出" : "Expense")
    }
    private var meta: String {
        if tx.type == "transfer" {
            let from = book.accounts.first { $0.id == tx.accountId }.map { Copy.name($0.name, $0.nameZh) } ?? ""
            let to = book.accounts.first { $0.id == tx.toAccountId }.map { Copy.name($0.name, $0.nameZh) } ?? ""
            return "\(from) → \(to)"
        }
        if let cat = book.categories.first(where: { $0.id == tx.categoryId }) { return Copy.name(cat.name, cat.nameZh) }
        return book.accounts.first { $0.id == tx.accountId }.map { Copy.name($0.name, $0.nameZh) } ?? ""
    }
}

struct TxDetail: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var settings = AppSettings.shared
    let tx: Txn

    @State private var kind = "expense"
    @State private var amount = ""
    @State private var currency = "HKD"
    @State private var accountId = ""
    @State private var toAccountId = ""
    @State private var categoryId = ""
    @State private var note = ""
    @State private var day = ""
    @State private var time = clockNow()
    @State private var paid = true
    @State private var tripId = ""
    @State private var adhoc = false
    @State private var housing = false
    @State private var doSplit = false
    @State private var principal = ""
    @State private var interest = ""
    @State private var destAmount = ""
    @State private var amountField = "amount"
    @State private var extra = ""
    @State private var pickCat = false
    @State private var pickAccount = false
    @State private var pickTo = false
    @State private var pickCurrency = false
    @State private var pickTrip = false
    @State private var seeded = false

    private var kid: Bool { settings.accessMode == .kid }

    var body: some View {
        let _ = book.localeTick
        ZStack {
            if pickCat && kind != "transfer" && kind != "miles" {
                CategoryPickPage(
                    kind: kind == "income" ? "income" : "expense",
                    selectedId: $categoryId,
                    txKind: $kind,
                    onCancel: { pickCat = false },
                    onPicked: { cat in
                        pickCat = false
                        if book.infersAdhoc(categoryId: cat.id) { adhoc = true }
                    },
                    showEdit: true
                )
            } else {
                composer
            }
        }
        .background(Ink.background)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear(perform: seed)
        .sheet(isPresented: $pickAccount) { accountPicker($accountId, $pickAccount) }
        .sheet(isPresented: $pickTo) { accountPicker($toAccountId, $pickTo) }
        .sheet(isPresented: $pickCurrency) { currencyPicker }
        .sheet(isPresented: $pickTrip) { tripPicker }
        .onChange(of: kind) { _, _ in
            if kind == "transfer" || kind == "miles" { pickCat = false }
            if kind == "income" { doSplit = false; adhoc = false }
        }
    }

    private var composer: some View {
        ComposerShellView(
            header: ComposerHeaderBar(
                center: AnyView(ComposerTypeMenu(kind: $kind)),
                onCancel: { dismiss() },
                onSave: save
            ),
            keypad: AnyView(
                AmountKeypad(value: activeAmount, currency: currency, onCurrencyTap: { pickCurrency = true }, short: false)
            )
        ) {
            if kind == "transfer" {
                ComposerAccountLine(label: Copy.zh ? "由" : "From", accountId: $accountId, onPick: { pickAccount = true }, amount: amount, currency: currency, amountActive: amountField == "amount", onAmount: { amountField = "amount" })
                ComposerAccountLine(label: Copy.zh ? "到" : "To", accountId: $toAccountId, onPick: { pickTo = true }, amount: destAmount.isEmpty ? amount : destAmount, currency: currency, amountActive: amountField == "dest", onAmount: { amountField = "dest" })
            } else if kind == "miles" {
                ComposerAccountLine(label: Copy.zh ? "里程帳戶" : "Miles account", accountId: $accountId, onPick: { pickAccount = true }, amount: amount, currency: "MILES", amountActive: true, onAmount: { amountField = "amount" })
            } else {
                ComposerAccountLine(label: ComposerCopy.account, accountId: $accountId, onPick: { pickAccount = true })
                ComposerCategoryAmountRow(categoryId: categoryId, amount: $amount, currency: currency, active: amountField == "amount", onCategory: { pickCat = true }, onAmount: { amountField = "amount" })
            }
            ComposerDatePaidRow(day: $day, time: $time, paid: $paid, showTime: true)
            if doSplit {
                HStack {
                    Text(Copy.zh ? "本金" : "Principal").foregroundStyle(Ink.muted)
                    Spacer()
                    Button { amountField = "principal" } label: {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(displayAmount(principal, currency)).font(.system(size: 17, weight: .semibold)).foregroundStyle(amountField == "principal" ? Ink.accent : Ink.foreground).monospacedDigit()
                            HkdTypingRemark(raw: principal, currency: currency)
                        }
                    }
                }
                .padding(.horizontal, 16).frame(minHeight: 44)
                .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
                HStack {
                    Text(Copy.zh ? "利息" : "Interest").foregroundStyle(Ink.muted)
                    Spacer()
                    Button { amountField = "interest" } label: {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(displayAmount(interest, currency)).font(.system(size: 17, weight: .semibold)).foregroundStyle(amountField == "interest" ? Ink.accent : Ink.foreground).monospacedDigit()
                            HkdTypingRemark(raw: interest, currency: currency)
                        }
                    }
                }
                .padding(.horizontal, 16).frame(minHeight: 44)
                .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
            }
            ComposerExtraBar(
                noteOn: extra == "note" || !note.isEmpty,
                tripOn: !tripId.isEmpty || extra == "trip",
                housingOn: housing,
                splitOn: doSplit,
                adhocOn: adhoc,
                showTrip: kind != "miles",
                showHousing: kind == "expense" || kind == "transfer",
                showSplit: kind == "expense" || kind == "transfer",
                showAdhoc: kind == "expense",
                onNote: { extra = extra == "note" ? "" : "note" },
                onTrip: { pickTrip = true },
                onHousing: { housing.toggle() },
                onSplit: { doSplit.toggle() },
                onAdhoc: { adhoc.toggle() }
            )
            if extra == "note" || !note.isEmpty {
                TextField(ComposerCopy.notePayee, text: $note)
                    .padding(.horizontal, 16)
                    .frame(height: 48)
                    .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
                    .onAppear { if extra.isEmpty { extra = "note" } }
                if extra == "note" {
                    let suggestions = kind == "expense" ? book.recentNoteLabels(categoryId: categoryId) : []
                    if !suggestions.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(ComposerCopy.recentNotes)
                                .font(.system(size: 11))
                                .foregroundStyle(Ink.muted)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(suggestions, id: \.self) { label in
                                        Button {
                                            note = label
                                        } label: {
                                            Text(label)
                                                .font(.system(size: 12, weight: .medium))
                                                .lineLimit(1)
                                                .padding(.horizontal, 12)
                                                .frame(height: 32)
                                                .background(note == label ? Ink.accent : Ink.elevated)
                                                .foregroundStyle(note == label ? Color.white : Ink.foreground)
                                                .clipShape(Capsule())
                                        }
                                        .buttonStyle(PressStyle())
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 4)
                    }
                }
            }
            Button {
                book.deleteTransaction(tx.id)
                dismiss()
            } label: {
                Text(Copy.zh ? "刪除" : "Delete")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Ink.expense)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(Ink.elevated)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .buttonStyle(PressStyle())
        }
    }

    private var activeAmount: Binding<String> {
        Binding(
            get: {
                switch amountField {
                case "dest": return destAmount
                case "principal": return principal
                case "interest": return interest
                default: return amount
                }
            },
            set: { v in
                switch amountField {
                case "dest": destAmount = v
                case "principal": principal = v
                case "interest": interest = v
                default: amount = v
                }
            }
        )
    }

    private func seed() {
        guard !seeded else { return }
        seeded = true
        kind = tx.type
        amount = tx.amount == tx.amount.rounded() ? String(Int(tx.amount)) : String(tx.amount)
        currency = tx.currency.isEmpty || tx.currency == "MILES" ? (book.accounts.first { $0.id == tx.accountId }?.currency ?? "HKD") : tx.currency
        if tx.type == "miles" { currency = "MILES" }
        accountId = tx.accountId
        toAccountId = tx.toAccountId
        categoryId = tx.categoryId
        note = tx.note.isEmpty ? tx.payee : tx.note
        if !note.isEmpty { extra = "note" }
        day = tx.date
        let savedTime = book.txnTime(of: tx.id)
        time = savedTime.isEmpty ? clockNow() : savedTime
        paid = !tx.planned
        tripId = book.tripId(of: tx.id)
        adhoc = book.txnIsAdhoc(tx.id) || book.infersAdhoc(categoryId: tx.categoryId)
        housing = book.txnIsHousing(tx.id)
        let dest = book.txnDestAmount(of: tx.id)
        if dest > 0 { destAmount = dest == dest.rounded() ? String(Int(dest)) : String(dest) }
        if toAccountId.isEmpty {
            toAccountId = book.accounts.first { $0.type == "mortgage" }?.id
                ?? moneyAccounts(book).first { $0.id != accountId }?.id ?? ""
        }
    }

    private func save() {
        let amt = PadMath.resolve(amount)
        guard amt > 0 else { return }
        guard !accountId.isEmpty else { return }
        if doSplit {
            let p = PadMath.resolve(principal)
            let i = PadMath.resolve(interest)
            let pAmt = p > 0 ? p : max(0, amt - i)
            let iAmt = i > 0 ? i : max(0, amt - pAmt)
            book.deleteTransaction(tx.id)
            book.addMortgageSplit(principal: pAmt, interest: iAmt, accountId: accountId, toAccountId: toAccountId, date: day, note: note, principalCategoryId: categoryId, interestCategoryId: categoryId)
            dismiss()
            return
        }
        let ccy = kind == "miles" ? "MILES" : currency
        let dest = PadMath.resolve(destAmount)
        book.updateTransaction(
            tx.id,
            amount: amt,
            date: day,
            note: note,
            categoryId: kind == "transfer" ? "" : categoryId,
            accountId: accountId,
            toAccountId: kind == "transfer" ? toAccountId : "",
            type: kind,
            currency: ccy,
            tripId: tripId,
            time: time,
            planned: !paid,
            adhoc: kind == "expense" ? adhoc : false,
            housing: housing,
            destAmount: kind == "transfer" && dest > 0 ? dest : nil,
            setDestAmount: kind == "transfer"
        )
        dismiss()
    }

    private func accountPicker(_ binding: Binding<String>, _ show: Binding<Bool>) -> some View {
        let accounts = kind == "miles"
            ? book.accounts.filter { !$0.hidden && ($0.type == "miles" || $0.currency == "MILES") }
            : moneyAccounts(book, kid: kid)
        let groups: [ComposerChoiceGroup] = {
            if kind == "miles" {
                return [ComposerChoiceGroup(
                    id: "miles",
                    title: "",
                    items: accounts.map { ComposerChoiceItem(id: $0.id, title: Copy.name($0.name, $0.nameZh)) }
                )]
            }
            return ComposerChoiceSheet.accountGroups(from: book).map { g in
                ComposerChoiceGroup(
                    id: g.id,
                    title: g.title,
                    items: g.items.filter { id in accounts.contains { $0.id == id.id } }
                )
            }.filter { !$0.items.isEmpty }
        }()
        return ComposerChoiceSheet(
            title: ComposerCopy.account,
            selectedId: binding.wrappedValue,
            groups: groups,
            onCancel: { show.wrappedValue = false },
            onSelect: { id in
                binding.wrappedValue = id
                if let acc = book.accounts.first(where: { $0.id == id }), acc.currency != "MILES", kind != "miles" {
                    currency = acc.currency
                }
                show.wrappedValue = false
            }
        )
    }

    private var currencyPicker: some View {
        ComposerChoiceSheet(
            title: Copy.zh ? "貨幣" : "Currency",
            selectedId: currency,
            items: Copy.fxCurrencies.map { ComposerChoiceItem(id: $0, title: $0) },
            onCancel: { pickCurrency = false },
            onSelect: { currency = $0; pickCurrency = false }
        )
    }

    private var tripPicker: some View {
        var items = [ComposerChoiceItem(id: "", title: Copy.zh ? "無" : "None")]
        items += book.trips.map {
            ComposerChoiceItem(
                id: $0.id,
                title: Copy.name($0.name, $0.nameZh),
                detail: [$0.start, $0.end].filter { !$0.isEmpty }.joined(separator: " → ")
            )
        }
        return ComposerChoiceSheet(
            title: ComposerCopy.trip,
            selectedId: tripId,
            items: items,
            onCancel: { pickTrip = false },
            onSelect: { id in
                tripId = id
                pickTrip = false
            }
        )
    }
}

struct AssetsPage: View {
    @EnvironmentObject private var book: Book
    @Binding var adding: Bool
    @State private var editing = false
    @State private var creating = false
    @State private var editingAccount: Account? = nil
    var body: some View {
        let _ = book.localeTick
        let worth = netParts()
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    PageTitle(title: Copy.zh ? "資產" : "Assets", trailing: AnyView(HStack(spacing: 0) {
                        Button(editing ? (Copy.zh ? "完成" : "Done") : (Copy.zh ? "編輯" : "Edit")) { editing.toggle() }
                            .font(.system(size: 15, weight: .semibold))
                        Button { creating = true } label: { Image(systemName: "plus").font(.system(size: 22)).frame(width: 44, height: 44) }
                    }.foregroundStyle(Ink.accent)))
                    NavigationLink {
                        ReportDetail(id: "balance")
                    } label: {
                        VStack(alignment: .leading, spacing: 16) {
                            HStack {
                                Text(Copy.zh ? "淨資產" : "Net worth").font(.system(size: 14)).foregroundStyle(Ink.muted)
                                Spacer()
                                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.faint)
                            }
                            Text(Copy.money(worth.net, "HKD")).font(.system(size: 32, weight: .semibold)).monospacedDigit().foregroundStyle(Ink.foreground)
                            HStack(spacing: 12) {
                                worthTile(Copy.zh ? "資產" : "Assets", Copy.money(worth.assets, "HKD"), Ink.income, Color(red: 0.894, green: 0.973, blue: 0.914))
                                worthTile(Copy.zh ? "負債" : "Liabilities", Copy.money(worth.liab, "HKD"), Ink.expense, Color(red: 1, green: 0.925, blue: 0.925))
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Ink.elevated)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                    .padding(.horizontal, 16)
                    .padding(.bottom, 20)
                    ForEach(Copy.groups.filter { $0 != "loyalty" }, id: \.self) { group in
                        let rows = visible(group)
                        if editing || !rows.isEmpty || (group == "cash" && !book.bag("deposits").isEmpty) {
                            HStack {
                                Text(Copy.groupTitle(group)).font(.system(size: 14)).foregroundStyle(Ink.muted)
                                Spacer()
                                Text(Copy.money(groupTotal(rows), "HKD")).font(.system(size: 12)).monospacedDigit().foregroundStyle(Ink.muted)
                            }
                            .padding(.horizontal, 20)
                            .padding(.bottom, 8)
                            VStack(spacing: 8) {
                                ForEach(Array(rows.enumerated()), id: \.element.id) { index, account in
                                    accountCard(account, group)
                                }
                                if group == "cash" {
                                    ForEach(book.bag("deposits")) { row in
                                        depositCard(row)
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 20)
                        }
                    }
                    let hidden = book.accounts.filter(\.hidden).sorted { $0.sortOrder < $1.sortOrder }
                    if !hidden.isEmpty {
                        Text(Copy.zh ? "已隱藏" : "Hidden")
                            .font(.system(size: 14)).foregroundStyle(Ink.muted)
                            .padding(.horizontal, 20)
                            .padding(.bottom, 8)
                        VStack(spacing: 8) {
                            ForEach(hidden) { account in
                                accountCard(account, Copy.groupFor(account.type))
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 20)
                    }
                }
                .padding(.bottom, 24)
            }
            .background(Ink.background)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $creating) { NewAccountSheet() }
            .sheet(item: $editingAccount) { account in AccountEdit(account: account) }
        }
    }

    private func worthTile(_ title: String, _ value: String, _ ink: Color, _ fill: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11)).foregroundStyle(ink)
            Text(value).font(.system(size: 14, weight: .semibold)).monospacedDigit().foregroundStyle(ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(fill)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func accountCard(_ account: Account, _ group: String) -> some View {
        let tone = accountTone(account.type)
        return HStack(spacing: 12) {
            if editing {
                VStack(spacing: 4) {
                    Button { move(account, group, -1) } label: { Image(systemName: "chevron.up") }
                    Button { move(account, group, 1) } label: { Image(systemName: "chevron.down") }
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Ink.accent)
            }
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(tone.0)
                Image(systemName: accountSymbol(account.type)).font(.system(size: 18)).foregroundStyle(tone.1)
            }
            .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.name(account.name, account.nameZh)).font(.system(size: 15, weight: .semibold)).foregroundStyle(Ink.foreground).lineLimit(1)
                Text(accountMeta(account)).font(.system(size: 11)).foregroundStyle(Ink.muted).lineLimit(1)
            }
            Spacer(minLength: 8)
            AmountWithHkd(
                amount: account.balance,
                currency: account.currency,
                font: .system(size: 16, weight: .semibold),
                color: account.balance < 0 ? Ink.expense : Ink.foreground
            )
            if editing {
                Menu { ForEach(Copy.groups, id: \.self) { g in Button(Copy.groupTitle(g)) { book.place(account.id, before: nil, group: g) } } } label: {
                    Image(systemName: "arrow.left.arrow.right").frame(width: 32, height: 44)
                }
                .foregroundStyle(Ink.accent)
            }
        }
        .padding(12)
        .background(Ink.elevated)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { if !editing { editingAccount = account } }
    }

    private func depositCard(_ row: BagRow) -> some View {
        let raw = book.rawRows("deposits").first { RegularsCalc.string($0["id"]) == row.id }
        let amount = RegularsCalc.number(raw?["amount"])
        let ccy: String = {
            let c = RegularsCalc.string(raw?["currency"] as Any?, "HKD")
            return c.isEmpty ? "HKD" : c
        }()
        return NavigationLink {
            ReportDetail(id: "deposits")
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(red: 0.91, green: 0.973, blue: 0.933))
                    Image(systemName: "banknote").foregroundStyle(Ink.income)
                }
                .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.title).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                    Text(Copy.zh ? "定期存款" : "Time deposit").font(.system(size: 11)).foregroundStyle(Ink.muted)
                }
                Spacer()
                AmountWithHkd(
                    amount: amount,
                    currency: ccy,
                    font: .system(size: 16, weight: .semibold),
                    color: Ink.foreground
                )
                Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Ink.faint)
            }
            .padding(12)
            .background(Ink.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PressStyle())
    }

    private func netParts() -> (assets: Double, liab: Double, net: Double) {
        book.netWorthPartsIncludingOutsideDeposits()
    }
    private func counts(_ account: Account) -> Bool {
        if account.hidden { return false }
        if account.currency == "MILES" || account.type == "miles" { return false }
        if Copy.groupFor(account.type) == "cash" { return true }
        return account.includeInNetWorth
    }
    private func groupTotal(_ rows: [Account]) -> Double {
        rows.filter(counts).reduce(0) { $0 + book.toHKD($1.balance, $1.currency) }
    }
    private func accountMeta(_ account: Account) -> String {
        var bits = [Copy.groupTitle(Copy.groupFor(account.type))]
        if account.currency != "HKD" { bits.append(account.currency) }
        if !counts(account) { bits.append(Copy.zh ? "未計入" : "Excluded") }
        return bits.joined(separator: " · ")
    }
    private func accountSymbol(_ type: String) -> String {
        switch type {
        case "savings": return "banknote"
        case "credit", "debit": return "creditcard"
        case "investment", "mpf": return "chart.line.uptrend.xyaxis"
        case "property", "mortgage": return "house"
        case "miles": return "airplane"
        case "loan": return "building.columns"
        default: return "wallet.pass"
        }
    }
    private func accountTone(_ type: String) -> (Color, Color) {
        switch type {
        case "credit", "loan", "mortgage": return (Color(red: 1, green: 0.925, blue: 0.925), Ink.expense)
        case "savings", "cash": return (Color(red: 0.910, green: 0.973, blue: 0.933), Ink.income)
        case "property": return (Color(red: 1, green: 0.957, blue: 0.878), Ink.watch)
        case "fx": return (Color(red: 0.953, green: 0.910, blue: 1), Color(red: 0.478, green: 0.239, blue: 0.722))
        default: return (Ink.accentSoft, Ink.accent)
        }
    }
    private func visible(_ group: String) -> [Account] {
        book.accounts.filter {
            !$0.hidden
                && Copy.groupFor($0.type) == group
                && $0.type != "miles"
                && $0.currency != "MILES"
        }.sorted { $0.sortOrder < $1.sortOrder }
    }
    private func move(_ account: Account, _ group: String, _ dir: Int) {
        var rows = visible(group)
        guard let i = rows.firstIndex(where: { $0.id == account.id }) else { return }
        let j = i + dir
        guard rows.indices.contains(j) else { return }
        rows.swapAt(i, j)
        book.reorder(group: group, ids: rows.map(\.id))
    }
}

struct NewAccountSheet: View {
    var body: some View { AccountComposerSheet(account: nil) }
}

struct AccountEdit: View {
    var account: Account
    var body: some View { AccountComposerSheet(account: account) }
}

/// Web `assets.tsx` AccountEditor — composer shell, one name, keypad balance, group chips, localized type.
struct AccountComposerSheet: View {
    @EnvironmentObject private var book: Book
    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.dismiss) private var dismiss

    var account: Account?

    @State private var name = ""
    @State private var balance = "0"
    @State private var include = true
    @State private var hidden = false
    @State private var type = "current"
    @State private var group = "cash"
    @State private var currency = "HKD"
    @State private var holdingSyncOn = false
    @State private var fx = ""
    @State private var showPad = true
    @State private var showMore = false
    @State private var pickCurrency = false
    @State private var pickType = false
    @State private var deleteFailed = false

    private var isNew: Bool { account == nil }
    private var kid: Bool { settings.accessMode == .kid }
    private var chipId: String { type == "fx" ? "fx" : group }
    private var keypadCcy: String { type == "miles" || currency == "MILES" ? "HKD" : currency }

    private var groupChips: [(id: String, label: String)] {
        if kid {
            return [
                ("cash", Copy.zh ? "現金" : "Cash"),
                ("credit", Copy.zh ? "信用卡" : "Credit"),
                ("fx", Copy.zh ? "外幣" : "Foreign"),
            ]
        }
        return [
            ("cash", Copy.zh ? "現金" : "Cash"),
            ("credit", Copy.zh ? "信用卡" : "Credit"),
            ("assets", Copy.zh ? "投資" : "Investments"),
            ("housing", Copy.zh ? "房屋" : "Housing"),
            ("fx", Copy.zh ? "外幣" : "Foreign"),
        ]
    }

    private var subtypeIds: [String] {
        typesInGroup(group).filter { $0 != "fx" && $0 != "miles" }
    }

    var body: some View {
        ComposerShellView(
            header: ComposerHeaderBar(
                title: isNew ? (Copy.zh ? "新帳戶" : "New account") : (Copy.zh ? "帳戶" : "Account"),
                onCancel: { dismiss() },
                onSave: { save() }
            ),
            keypad: AnyView(
                Group {
                    if showPad && type != "miles" {
                        AmountKeypad(
                            value: $balance,
                            currency: keypadCcy,
                            onCurrencyTap: { pickCurrency = true },
                            short: false
                        )
                    } else {
                        Color.clear.frame(height: 0)
                    }
                }
            )
        ) {
            // Group chips (web AccountEditor)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(groupChips, id: \.id) { chip in
                        Button { pickGroup(chip.id) } label: {
                            Text(chip.label)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(chipId == chip.id ? Color.white : Ink.muted)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 36)
                                .background(chipId == chip.id ? Ink.accent : Ink.elevated)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }

            ComposerTextLine(text: $name, placeholder: Copy.zh ? "名稱" : "Name")
                .simultaneousGesture(TapGesture().onEnded { showPad = false })

            if type != "fx" {
                Button {
                    showPad = false
                    pickType = true
                } label: {
                    HStack {
                        Text(Copy.zh ? "類型" : "Type")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Ink.muted)
                        Spacer()
                        Text(Copy.accountTypeTitle(type))
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Ink.foreground)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12))
                            .foregroundStyle(Ink.faint)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 52)
                }
                .buttonStyle(PressStyle())
                .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
            }

            Button {
                if type != "miles" { showPad = true }
            } label: {
                HStack(alignment: .center) {
                    Text(Copy.zh ? "結餘" : "Balance")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Ink.muted)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(displayAmount(balance, keypadCcy))
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(showPad && type != "miles" ? Ink.accent : Ink.foreground)
                            .monospacedDigit()
                        HkdTypingRemark(raw: balance, currency: keypadCcy)
                    }
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 56)
            }
            .buttonStyle(PressStyle())
            .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }

            Button {
                showPad = false
                showMore.toggle()
            } label: {
                Text(showMore ? (Copy.zh ? "收起" : "Hide more") : (Copy.zh ? "更多" : "More"))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Ink.accent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
            }
            .buttonStyle(PressStyle())

            if showMore {
                toggleRow(
                    Copy.zh ? "計入淨資產" : "Include in net worth",
                    isOn: (group == "cash" || Copy.groupFor(type) == "cash") ? true : (type == "miles" ? false : include),
                    forced: group == "cash" || Copy.groupFor(type) == "cash" || type == "miles"
                ) {
                    if group != "cash" && Copy.groupFor(type) != "cash" && type != "miles" { include.toggle() }
                }
                toggleRow(Copy.zh ? "隱藏帳戶" : "Hidden", isOn: hidden) { hidden.toggle() }
                if type == "investment" {
                    toggleRow(
                        Copy.zh ? "同步持股" : "Sync holdings",
                        isOn: holdingSyncOn
                    ) { holdingSyncOn.toggle() }
                }
                if currency != "HKD" && type != "miles" {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(Copy.zh ? "每單位港元（選填）" : "HKD per unit (optional)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Ink.muted)
                            .padding(.horizontal, 16)
                            .padding(.top, 10)
                        TextField("0", text: $fx)
                            .keyboardType(.decimalPad)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                    }
                    .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
                }
            }

            if !isNew {
                Button(role: .destructive) {
                    guard let id = account?.id else { return }
                    if book.deleteAccount(id) {
                        dismiss()
                    } else {
                        deleteFailed = true
                    }
                } label: {
                    Text(Copy.zh ? "刪除帳戶" : "Delete account")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Ink.expense)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                }
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .sheet(isPresented: $pickCurrency) {
            ComposerChoiceSheet(
                title: Copy.zh ? "貨幣" : "Currency",
                selectedId: currency,
                items: Copy.fxCurrencies.map { ComposerChoiceItem(id: $0, title: $0) },
                onCancel: { pickCurrency = false },
                onSelect: { currency = $0; pickCurrency = false }
            )
        }
        .sheet(isPresented: $pickType) {
            ComposerChoiceSheet(
                title: Copy.zh ? "類型" : "Type",
                selectedId: type,
                items: subtypeIds.map { ComposerChoiceItem(id: $0, title: Copy.accountTypeTitle($0)) },
                onCancel: { pickType = false },
                onSelect: { id in
                    type = id
                    group = Copy.groupFor(id)
                    if group == "cash" { include = true }
                    if id == "miles" {
                        currency = "MILES"
                        include = false
                        showPad = false
                    } else if currency == "MILES" {
                        currency = "HKD"
                    }
                    pickType = false
                }
            )
        }
        .alert(Copy.zh ? "無法刪除" : "Can't delete", isPresented: $deleteFailed) {
            Button(Copy.zh ? "好" : "OK", role: .cancel) {}
        } message: {
            Text(Copy.zh ? "呢個帳戶仍有交易，請先移走或刪除相關交易。" : "This account still has transactions. Move or delete them first.")
        }
        .onAppear(perform: seed)
    }

    private func toggleRow(_ title: String, isOn: Bool, forced: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(Ink.foreground)
                Spacer()
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(forced ? Ink.faint : Ink.accent)
            }
            .padding(16)
        }
        .buttonStyle(PressStyle())
        .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
    }

    private func typesInGroup(_ g: String) -> [String] {
        switch g {
        case "credit": return ["credit", "loan", "debit"]
        case "assets": return ["investment", "mpf", "other_asset"]
        case "housing": return ["property", "mortgage"]
        case "loyalty": return ["miles"]
        default: return ["current", "savings", "cash", "ewallet", "debit"]
        }
    }

    private func pickGroup(_ next: String) {
        showPad = type != "miles"
        if next == "fx" {
            group = "cash"
            type = "fx"
            if currency == "MILES" { currency = "USD" }
            include = true
            return
        }
        group = next
        let keep = type != "fx" && typesInGroup(next).contains(type)
        let nextType = keep ? type : (typesInGroup(next).first { $0 != "fx" } ?? typesInGroup(next).first ?? "current")
        type = nextType
        if nextType == "miles" {
            currency = "MILES"
            include = false
            showPad = false
        } else {
            if currency == "MILES" { currency = "HKD" }
            if next == "cash" { include = true }
        }
    }

    private func seed() {
        guard let account else {
            name = ""
            balance = "0"
            include = true
            hidden = false
            type = "current"
            group = "cash"
            currency = "HKD"
            holdingSyncOn = false
            fx = ""
            showPad = true
            showMore = false
            return
        }
        name = Copy.name(account.name, account.nameZh)
        balance = String(format: "%g", account.balance)
        include = account.includeInNetWorth
        hidden = account.hidden
        type = account.type
        group = account.group.isEmpty ? Copy.groupFor(account.type) : account.group
        currency = account.currency
        holdingSyncOn = account.holdingSync ?? false
        fx = account.fxToHkd > 0 ? String(format: "%g", account.fxToHkd) : ""
        showPad = false
        showMore = true
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let n = trimmed.isEmpty ? (Copy.zh ? "帳戶" : "Account") : trimmed
        let bal = PadMath.resolve(balance)
        let forcedInclude = type == "miles" ? false : (Copy.groupFor(type) == "cash" ? true : include)
        let finalGroup = Copy.groupFor(type)
        let finalCcy = type == "miles" ? "MILES" : (currency == "MILES" ? "HKD" : currency)
        if let account {
            let enName: String
            let zhName: String
            if Copy.zh {
                zhName = n
                enName = (account.name.isEmpty || account.name == account.nameZh) ? n : account.name
            } else {
                enName = n
                zhName = (account.nameZh.isEmpty || account.nameZh == account.name) ? n : account.nameZh
            }
            book.updateAccount(
                account.id,
                name: enName,
                nameZh: zhName,
                balance: bal,
                include: forcedInclude,
                type: type,
                group: finalGroup,
                currency: finalCcy,
                hidden: hidden,
                holdingSync: type == "investment" ? holdingSyncOn : nil,
                setHoldingSync: true,
                fxToHkd: PadMath.resolve(fx)
            )
        } else {
            book.addAccount(name: n, type: type, currency: finalCcy, balance: bal)
            if let created = book.accounts.last(where: { $0.name == n && $0.type == type }) {
                book.updateAccount(
                    created.id,
                    name: n,
                    nameZh: n,
                    balance: bal,
                    include: forcedInclude,
                    type: type,
                    group: finalGroup,
                    currency: finalCcy,
                    hidden: hidden,
                    holdingSync: type == "investment" ? holdingSyncOn : nil,
                    setHoldingSync: true,
                    fxToHkd: PadMath.resolve(fx)
                )
            }
        }
        dismiss()
    }
}

struct BudgetPage: View {
    @EnvironmentObject private var book: Book
    @State private var editing = false
    @State private var capText = ""
    @State private var editingCap = false
    @State private var addingBudget = false
    @State private var showBreakdown = false
    @State private var newRecord: RowPick? = nil
    @State private var editAdhoc: RowPick? = nil
    @State private var editAdhocMonth = TodayPage.monthKey(Date())
    @State private var editRegular: RowPick? = nil
    @State private var showAdhocBoard = false
    @State private var showRegularsBoard = false
    @State private var editCapRow: Cap? = nil
    @State private var showLeftInfo = false
    @State private var regularsCollapsed = true
    @State private var wishlistCollapsed = true
    @State private var travelAdhocCollapsed: Bool? = nil
    @State private var postAdhoc: BagDictPick? = nil
    @State private var convertWish: BagDictPick? = nil
    @State private var editWish: RowPick? = nil
    @Environment(\.layoutMetrics) private var layout
    private var month: String { TodayPage.monthKey(Date()) }
    private var rows: [Cap] { book.budgets.filter { $0.id != "b-month-total" }.sorted { $0.sortOrder < $1.sortOrder } }
    var body: some View {
        let _ = book.localeTick
        let _ = book.bagTick
        let spent = book.spent(in: month)
        let cap = book.monthCap
        let actuals = book.monthBudgetActuals(month: month, spent: spent, cap: cap)
        let remain = actuals.remaining
        let days = actuals.daysRemaining
        let expected = actuals.expected
        NavigationStack {
        GeometryReader { geo in
        let topInset = geo.safeAreaInsets.top
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(Copy.zh ? "預算" : "BUDGET")
                        .font(.system(size: 13, weight: .bold))
                        .tracking(1.5)
                        .foregroundStyle(.white.opacity(0.78))
                    Text(monthTitle).font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.78))
                    Text(Copy.money(cap > 0 ? remain : spent, "HKD"))
                        .font(.system(size: 40, weight: .heavy))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    HStack(spacing: 6) {
                        Text(cap > 0 ? (Copy.zh ? "尚可花" : "Left to spend") : (Copy.zh ? "已用" : "Spent"))
                            .font(.system(size: 14))
                            .foregroundStyle(.white.opacity(0.78))
                        Button { showLeftInfo = true } label: {
                            Image(systemName: "info.circle").font(.system(size: 14)).foregroundStyle(.white.opacity(0.85))
                        }
                    }
                    Text(cap > 0 ? (days > 1 ? (Copy.zh ? "尚餘 \(days) 日" : "\(days) days left") : (Copy.zh ? "最後一日" : "Last day")) : (Copy.zh ? "設定上限" : "Set a cap"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.16))
                        .clipShape(Capsule())
                        .padding(.top, 6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.top, topInset + 12)
                .padding(.bottom, 20)
                .background(
                    LinearGradient(colors: [Ink.accent, Ink.accent.opacity(0.72)], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                VStack(alignment: .leading, spacing: 12) {
                    if cap > 0 {
                        Button {
                            capText = cap == 0 ? "0" : String(format: "%g", cap)
                            editingCap = true
                        } label: {
                            HStack(spacing: 4) {
                                Text(Copy.zh ? "已用" : "Spent").foregroundStyle(Ink.muted)
                                Text(Copy.money(spent, "HKD")).fontWeight(.semibold).foregroundStyle(Ink.foreground)
                                Text("/").foregroundStyle(Ink.faint)
                                Text(Copy.money(cap, "HKD")).foregroundStyle(Ink.muted)
                                Image(systemName: "pencil").font(.system(size: 11)).foregroundStyle(Ink.faint)
                            }
                            .font(.system(size: 14))
                            .monospacedDigit()
                        }
                        .buttonStyle(PressStyle())
                        Track(value: min(1.2, expected / max(cap, 0.01)), tint: {
                            switch BudgetActualsCalc.forecastTone(ratio: expected / max(cap, 0.01)) {
                            case "expense": return Ink.expense
                            case "watch": return Ink.watch
                            default: return Ink.income
                            }
                        }())
                    } else {
                        Button {
                            capText = "0"
                            editingCap = true
                        } label: {
                            Text(Copy.zh ? "設定上限" : "Set a cap")
                                .font(.system(size: 14, weight: .bold))
                                .textCase(.uppercase)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(Ink.accent)
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(PressStyle())
                    }
                    HStack(spacing: 8) {
                        tile(cap > 0 ? (Copy.zh ? "每日尚可花" : "Per day") : (Copy.zh ? "每日平均" : "Daily average"), Copy.money(cap > 0 ? max(0, actuals.dailyAllowed) : actuals.avgDaily, "HKD"), hot: cap > 0)
                        tile(Copy.zh ? "預計本月" : "Expected", Copy.money(expected, "HKD"), hot: false, tone: BudgetActualsCalc.forecastTone(ratio: cap > 0 ? expected / cap : 0))
                    }
                    HStack(spacing: 8) {
                        Text(Copy.zh ? "目標模式" : "Target mode")
                            .font(.system(size: 11)).foregroundStyle(Ink.muted)
                        Text(book.budgetTargetMode == "regular"
                             ? (Copy.zh ? "以固定為主" : "Regulars-first")
                             : (Copy.zh ? "全部開支" : "All spending"))
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Ink.elevated)
                            .clipShape(Capsule())
                        Spacer()
                    }
                    Button { showBreakdown.toggle() } label: {
                        HStack(spacing: 4) {
                            Text(showBreakdown ? (Copy.zh ? "隱藏明細" : "Hide breakdown") : (Copy.zh ? "顯示明細" : "Show breakdown"))
                            Image(systemName: "chevron.down").rotationEffect(.degrees(showBreakdown ? 180 : 0))
                        }
                        .font(.system(size: 12, weight: .bold))
                        .textCase(.uppercase)
                        .foregroundStyle(Ink.accent)
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PressStyle())
                    if showBreakdown {
                        Text((Copy.zh ? "已入帳 " : "Posted ") + Copy.money(spent, "HKD")).font(.system(size: 12)).foregroundStyle(Ink.muted)
                        Text((Copy.zh ? "已預留固定 " : "Reserved regulars ") + Copy.money(actuals.reserved, "HKD")).font(.system(size: 12)).foregroundStyle(Ink.muted)
                        Text((Copy.zh ? "已預留一次性 " : "Reserved one-offs ") + Copy.money(actuals.reservedAdhoc, "HKD")).font(.system(size: 12)).foregroundStyle(Ink.muted)
                        Text((Copy.zh ? "預計仲會使（預留） " : "Still held ") + Copy.money(actuals.hold, "HKD")).font(.system(size: 12)).foregroundStyle(Ink.muted)
                        Text((Copy.zh ? "按節奏預計剩餘日 " : "Projected at pace ") + Copy.money(actuals.projected, "HKD")).font(.system(size: 12)).foregroundStyle(Ink.muted)
                        Text((Copy.zh ? "預計全月 " : "Expected ") + Copy.money(expected, "HKD")).font(.system(size: 12)).foregroundStyle(Ink.muted)
                        Text((Copy.zh ? "平均每日（非固定）" : "Avg daily (non-regular)") + " " + Copy.money(actuals.avgDaily, "HKD")).font(.system(size: 12)).foregroundStyle(Ink.muted)
                    }
                }
                .padding(16)
                .background(Ink.elevated)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .padding(.horizontal, 16)
                .padding(.top, 16)
                adhocBudgetSection
                HStack {
                    Text(Copy.zh ? "分類預算" : "By category").font(.system(size: 15, weight: .bold)).foregroundStyle(Ink.foreground)
                    Spacer()
                    Button(editing ? (Copy.zh ? "完成" : "Done") : (Copy.zh ? "編輯" : "Edit")) { editing.toggle() }
                    Button { addingBudget = true } label: {
                        HStack(spacing: 2) { Image(systemName: "plus"); Text(Copy.zh ? "新增" : "Add") }
                    }
                }
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Ink.accent)
                .padding(.horizontal, 20)
                .padding(.top, 18)
                if rows.isEmpty {
                    Text(Copy.zh ? "未有分類預算" : "No category budgets yet")
                        .foregroundStyle(Ink.muted)
                        .frame(maxWidth: .infinity)
                        .padding(20)
                        .background(Ink.elevated)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                } else {
                    Card {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { index, cap in
                            if index > 0 { Hairline() }
                            budgetCapRow(cap, editing: editing)

                        }
                    }
                    .padding(.top, 8)
                }
                travelBudgetStrip
                foldHead(
                    Copy.zh ? "固定收支" : "Regulars",
                    collapsed: regularsCollapsed,
                    toggle: { regularsCollapsed.toggle() },
                    total: regularsLump.text,
                    totalColor: regularsLump.color,
                    more: { showRegularsBoard = true },
                    add: { newRecord = RowPick(id: "recurring") }
                )
                if !regularsCollapsed {
                    recordPreview("recurring") { id in
                        editRegular = RowPick(id: id)
                    }
                }
                wishlistBlock
            }
            .padding(.bottom, 24)
        }
        .background(Ink.background)
        .sheet(isPresented: $addingBudget) { AddBudgetSheet() }
        .sheet(item: $editCapRow) { cap in CapEditorSheet(cap: cap) }
        .alert(Copy.zh ? "尚可花" : "Left to spend", isPresented: $showLeftInfo) {
            Button(Copy.zh ? "好" : "OK", role: .cancel) {}
        } message: {
            Text(Copy.zh
                 ? "尚可花＝上限 − 已入帳 − 已預留（未到期固定收支＋未入帳一次性）。每日尚可花會按餘下日子攤分。"
                 : "Left to spend = cap − posted − reserved (upcoming regulars + unpaid one-offs). Per-day splits that across remaining days.")
        }
        .sheet(item: $newRecord) { pick in
            if pick.id == "recurring" { RegularComposerSheet(rowId: nil) }
            else if pick.id == "adhocBudgets" { AdhocComposerSheet(rowId: nil, lockMonth: TodayPage.monthKey(Date())) }
            else { RecordEdit(storeKey: pick.id, rowId: nil) }
        }
        .sheet(item: $editAdhoc) { pick in
            AdhocComposerSheet(rowId: pick.id, lockMonth: editAdhocMonth)
        }
        .sheet(item: $postAdhoc) { pick in
            PostAdhocSheet(row: pick.row)
        }
        .sheet(item: $convertWish) { pick in
            WishlistConvertSheet(row: pick.row)
        }
        .sheet(item: $editWish) { pick in
            RecordEdit(storeKey: "wishlist", rowId: pick.id)
        }
        .sheet(item: $editRegular) { pick in
            RegularComposerSheet(rowId: pick.id)
        }
        .sheet(isPresented: $showAdhocBoard) {
            NavigationStack {
                ScrollView {
                    AdhocBoard().padding(.bottom, 24)
                }
                .background(Ink.background)
                .navigationTitle(Copy.zh ? "一次性" : "One-offs")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button(Copy.zh ? "完成" : "Done") { showAdhocBoard = false } } }
            }
        }
        .sheet(isPresented: $showRegularsBoard) {
            NavigationStack {
                ScrollView {
                    RegularsBoard().padding(.bottom, 24)
                }
                .background(Ink.background)
                .navigationTitle(Copy.zh ? "固定收支" : "Regulars")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button(Copy.zh ? "完成" : "Done") { showRegularsBoard = false } } }
            }
        }
        .overlay {
            if editingCap {
                VStack {
                    Spacer()
                    VStack(spacing: 8) {
                        HStack {
                            Button(Copy.zh ? "取消" : "Cancel") { editingCap = false }.foregroundStyle(Ink.muted)
                            Spacer()
                            Text(Copy.money(PadMath.resolve(capText), "HKD")).font(.system(size: 22, weight: .bold, design: .rounded)).monospacedDigit()
                            Spacer()
                            Button(Copy.zh ? "儲存" : "Save") {
                                book.setMonthCap(PadMath.resolve(capText))
                                editingCap = false
                            }.foregroundStyle(Ink.accent)
                        }
                        .padding(.horizontal, 16)
                        AmountKeypad(value: $capText, currency: "HKD", onCurrencyTap: {}, short: false)
                    }
                    .background(Ink.background)
                }
                .background(Color.black.opacity(0.32).ignoresSafeArea())
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(Ink.background)
        } // GeometryReader
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .toolbar(.hidden, for: .navigationBar)
        } // NavigationStack
    }
    private func wishlistCurrency(_ row: [String: Any]) -> String {
        let c = RegularsCalc.string(row["currency"], "HKD")
        return c.isEmpty ? "HKD" : c
    }

    private var duringTripNow: Bool {
        let today = TodayPage.dayKey(Date())
        return book.trips.contains { $0.status != "cancelled" && !$0.start.isEmpty && !$0.end.isEmpty && $0.start <= today && today <= $0.end }
    }

    /// Web `regularsNetInMonth` next to 固定收支 when there are rows.
    private var regularsLump: (text: String?, color: Color) {
        let rows = book.rawRows("recurring")
        guard !rows.isEmpty else { return (nil, Ink.muted) }
        let net = RegularsCalc.netInMonth(
            rows: rows,
            rates: book.rates,
            month: month,
            toHKD: { amount, ccy in book.toHKD(amount, ccy) }
        )
        let lump = signedLump(net)
        return (lump.text, lump.color)
    }

    private var travelAdhocOpen: Bool {
        travelAdhocCollapsed.map { !$0 } ?? duringTripNow
    }

    private var adhocBudgetSection: some View {
        let monthRows = book.rawRows("adhocBudgets").filter { row in
            let when = {
                let d = RawDict.text(row["date"])
                if !d.isEmpty { return d }
                return RawDict.text(row["month"])
            }()
            // Web AdhocBlock: all month rows, paid and unpaid (paid shows 已入帳 badge).
            return when.hasPrefix(month)
        }
        let travelRows = monthRows.filter { book.isTravelAdhoc($0) }
        let otherRows = monthRows.filter { !book.isTravelAdhoc($0) }
        let allLump = signedLump(adhocSum(monthRows), forceExpense: true)
        let otherLump = signedLump(adhocSum(otherRows), forceExpense: true)
        let travelLump = signedLump(adhocSum(travelRows), forceExpense: true)
        return VStack(alignment: .leading, spacing: 0) {
            sectionHead(
                Copy.zh ? "本月一次性" : "One-off this month",
                total: monthRows.isEmpty ? nil : allLump.text,
                totalColor: allLump.color,
                more: { showAdhocBoard = true }
            ) {
                newRecord = RowPick(id: "adhocBudgets")
            }
            if otherRows.isEmpty && travelRows.isEmpty {
                Text(Copy.zh ? "未有紀錄" : "Nothing yet")
                    .font(.system(size: 13)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
            } else {
                if !otherRows.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(Copy.zh ? "其他" : "Other")
                            .font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.muted)
                        Text(otherLump.text)
                            .font(.system(size: 12, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(otherLump.color)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 20).padding(.top, 4)
                    adhocCard(otherRows, travel: false)
                }
                if !travelRows.isEmpty {
                    Button {
                        let open = travelAdhocOpen
                        travelAdhocCollapsed = open
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "chevron.down")
                                .rotationEffect(.degrees(travelAdhocOpen ? 0 : -90))
                                .font(.system(size: 12, weight: .semibold))
                            Text(Copy.zh ? "旅遊" : "Travel")
                                .font(.system(size: 12, weight: .semibold))
                            Spacer()
                            Text(travelLump.text)
                                .font(.system(size: 12, weight: .semibold)).monospacedDigit()
                                .foregroundStyle(travelLump.color)
                        }
                        .foregroundStyle(Ink.muted)
                        .padding(.horizontal, 20)
                        .padding(.top, 10)
                        .frame(minHeight: 36)
                    }
                    .buttonStyle(PressStyle())
                    if travelAdhocOpen {
                        adhocCard(travelRows, travel: true)
                    }
                }
            }
        }
    }

    private func adhocSum(_ rows: [[String: Any]]) -> Double {
        // Web `adhocTotal`: sum of abs HKD of all one-offs in the month.
        rows.reduce(0.0) { sum, row in
            sum + abs(book.toHKD(RawDict.number(row["amount"]), RawDict.text(row["currency"], "HKD")))
        }
    }

    private func adhocCard(_ rows: [[String: Any]], travel: Bool) -> some View {
        Card {
            ForEach(Array(rows.prefix(8).enumerated()), id: \.offset) { index, row in
                if index > 0 { Hairline() }
                let id = RawDict.text(row["id"])
                let paid = !RawDict.text(row["paidOn"]).isEmpty
                VStack(alignment: .leading, spacing: 8) {
                    Button {
                        editAdhocMonth = RawDict.adhocMonth(of: row)
                        editAdhoc = RowPick(id: id)
                    } label: {
                        HStack {
                            Text(Copy.name(RawDict.text(row["label"]), RawDict.text(row["labelZh"])))
                                .foregroundStyle(Ink.foreground)
                            Spacer()
                            let ccy = RawDict.text(row["currency"], "HKD")
                            Text(Copy.money(RawDict.number(row["amount"]), ccy.isEmpty ? "HKD" : ccy))
                                .monospacedDigit().foregroundStyle(Ink.foreground)
                        }
                    }
                    .buttonStyle(PressStyle())
                    if paid {
                        Text(Copy.zh ? "已入帳" : "Charged")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Ink.income)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Ink.income.opacity(0.12))
                            .clipShape(Capsule())
                    } else {
                        HStack(spacing: 8) {
                            Button {
                                postAdhoc = BagDictPick(id: id, row: row)
                            } label: {
                                Text(Copy.zh ? "入帳" : "Post")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Ink.accent)
                                    .padding(.horizontal, 12)
                                    .frame(height: 32)
                                    .background(Ink.accent.opacity(0.12))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(PressStyle())
                            if !travel {
                                Button {
                                    moveAdhocToWishlist(row)
                                } label: {
                                    Text(Copy.zh ? "願望清單" : "Wishlist")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Ink.foreground)
                                        .padding(.horizontal, 12)
                                        .frame(height: 32)
                                        .background(Ink.elevated)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(PressStyle())
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
        }
        .padding(.top, 6)
    }

    private func moveAdhocToWishlist(_ row: [String: Any]) {
        let id = RawDict.text(row["id"])
        guard !id.isEmpty else { return }
        let wid = "w-" + String(Int(Date().timeIntervalSince1970 * 1000))
        let ccyRaw = RawDict.text(row["currency"], "HKD")
        let ccy = ccyRaw.isEmpty ? "HKD" : ccyRaw
        var wish: [String: Any] = [
            "id": wid,
            "name": RawDict.text(row["label"]),
            "nameZh": RawDict.text(row["labelZh"]),
            "price": RawDict.number(row["amount"]),
            "currency": ccy,
        ]
        let cat = RawDict.text(row["categoryId"])
        if !cat.isEmpty { wish["categoryId"] = cat }
        book.saveRow("wishlist", wish)
        book.deleteAdhocBudget(id)
    }

    private func foldHead(_ title: String, collapsed: Bool, toggle: @escaping () -> Void, total: String? = nil, totalColor: Color = Ink.muted, more: (() -> Void)?, add: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Button(action: toggle) {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.down")
                        .rotationEffect(.degrees(collapsed ? -90 : 0))
                        .font(.system(size: 13, weight: .semibold))
                    Text(title).font(.system(size: 15, weight: .bold))
                    if let total, !total.isEmpty {
                        Text(total)
                            .font(.system(size: 12, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(totalColor)
                    }
                }
                .foregroundStyle(Ink.foreground)
            }
            .buttonStyle(PressStyle())
            Spacer()
            if let more {
                Button(action: more) {
                    Text(Copy.zh ? "管理" : "Manage").font(.system(size: 14, weight: .bold)).foregroundStyle(Ink.accent)
                }
            }
            Button(action: add) {
                HStack(spacing: 2) { Image(systemName: "plus"); Text(Copy.zh ? "新增" : "Add") }
                    .font(.system(size: 14, weight: .bold)).foregroundStyle(Ink.accent)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
    }

    private var wishlistBlock: some View {
        let rows = book.rawRows("wishlist")
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                wishlistCollapsed.toggle()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.down")
                        .rotationEffect(.degrees(wishlistCollapsed ? -90 : 0))
                        .font(.system(size: 13, weight: .semibold))
                    Text(Copy.zh ? "願望清單" : "Wishlist")
                        .font(.system(size: 15, weight: .bold))
                    Spacer()
                    if !rows.isEmpty {
                        Text("\(rows.count)")
                            .font(.system(size: 12)).foregroundStyle(Ink.muted)
                    }
                }
                .foregroundStyle(Ink.foreground)
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .frame(minHeight: 44)
            }
            .buttonStyle(PressStyle())
            if !wishlistCollapsed {
                if rows.isEmpty {
                    Text(Copy.zh ? "未有願望" : "Wishlist is empty")
                        .font(.system(size: 13)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
                } else {
                    Card {
                        ForEach(Array(rows.prefix(8).enumerated()), id: \.offset) { index, row in
                            if index > 0 { Hairline() }
                            let id = RawDict.text(row["id"])
                            HStack(spacing: 8) {
                                Button {
                                    if !id.isEmpty { editWish = RowPick(id: id) }
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(RegularsCalc.string(row["name"]).isEmpty ? RegularsCalc.string(row["label"]) : RegularsCalc.string(row["name"]))
                                                .foregroundStyle(Ink.foreground)
                                                .lineLimit(1)
                                            Text(Copy.money(RegularsCalc.number(row["price"]), wishlistCurrency(row)))
                                                .font(.system(size: 12))
                                                .foregroundStyle(Ink.muted)
                                                .monospacedDigit()
                                        }
                                        Spacer(minLength: 0)
                                    }
                                }
                                .buttonStyle(PressStyle())
                                Button {
                                    convertWish = BagDictPick(id: id.isEmpty ? "w-\(index)" : id, row: row)
                                } label: {
                                    Text(Copy.zh ? "轉成開支紀錄" : "Record as expense")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Ink.accent)
                                        .padding(.horizontal, 10)
                                        .frame(height: 36)
                                        .background(Ink.accent.opacity(0.12))
                                        .clipShape(Capsule())
                                        .lineLimit(1)
                                }
                                .buttonStyle(PressStyle())
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .frame(minHeight: 48)
                        }
                    }
                    .padding(.top, 6)
                }
            }
        }
    }

    private var travelBudgetStrip: some View {
        let year = Int(month.prefix(4)) ?? Calendar.current.component(.year, from: Date())
        let eff = TripsCalc.effectiveAnnualBudget(annual: book.annualTravelBudget, trips: book.trips, year: year)
        let ids = book.travelCategoryIds()
        let ytdRows = book.transactions.map {
            (date: $0.date, type: $0.type, planned: $0.planned, categoryId: $0.categoryId,
             tripId: book.tripId(of: $0.id), amount: $0.amount, currency: $0.currency)
        }
        let ytd = TripsCalc.travelSpendYtd(txs: ytdRows, year: year, travelIds: ids) { book.toHKD($0, $1) }.total
        let pct = eff.budget > 0 ? min(1, ytd / eff.budget) : 0
        return NavigationLink {
            TravelHubView()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(Copy.zh ? "本年旅遊合計" : "Travel this year")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Ink.foreground)
                    Spacer()
                    Text(Copy.money(ytd, "HKD") + " / " + (eff.budget > 0 ? Copy.money(eff.budget, "HKD") : "—"))
                        .font(.system(size: 12))
                        .foregroundStyle(Ink.muted)
                        .monospacedDigit()
                    Image(systemName: "chevron.right").foregroundStyle(Ink.faint)
                }
                if eff.fromTrips {
                    Text(Copy.zh ? "預算來自行程合計" : "Budget from trip totals")
                        .font(.system(size: 11)).foregroundStyle(Ink.faint)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Ink.line)
                        Capsule().fill(Ink.accent).frame(width: max(4, geo.size.width * pct))
                    }
                }
                .frame(height: 8)
            }
            .padding(14)
            .background(Ink.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
        .buttonStyle(PressStyle())
    }


    private func budgetCapRow(_ cap: Cap, editing: Bool) -> some View {
        let used = book.spent(in: month, category: cap.categoryId.isEmpty ? nil : cap.categoryId, theme: cap.theme.isEmpty ? nil : cap.theme)
        let left = cap.monthly - used
        return Button {
            if !editing { editCapRow = cap }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    if editing {
                        Button { nudge(cap, -1) } label: { Image(systemName: "chevron.up") }
                        Button { nudge(cap, 1) } label: { Image(systemName: "chevron.down") }
                    }
                    Text(title(cap)).foregroundStyle(Ink.foreground)
                    if !cap.theme.isEmpty {
                        Text(cap.theme).font(.system(size: 11)).foregroundStyle(Ink.muted)
                    }
                    Spacer()
                    Text(Copy.money(used, "HKD")).foregroundStyle(Ink.foreground).monospacedDigit()
                    if !editing {
                        Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Ink.faint)
                    }
                }
                Track(value: cap.monthly > 0 ? min(used / max(cap.monthly, 0.01), 1.5) : 0, tint: used > cap.monthly ? Ink.expense : Ink.income)
                HStack {
                    Text(Copy.zh ? "上限 \(Copy.money(cap.monthly, "HKD"))" : "Cap \(Copy.money(cap.monthly, "HKD"))")
                    Spacer()
                    if cap.monthly > 0 {
                        Text(left >= 0 ? "\(Copy.leftOfCap) \(Copy.money(left, "HKD"))" : "\(Copy.overCap) \(Copy.money(abs(left), "HKD"))")
                            .foregroundStyle(left >= 0 ? Ink.income : Ink.expense)
                        Text(String(format: "· %.0f%% %@", (used / max(cap.monthly, 0.01)) * 100, Copy.ofCap)).foregroundStyle(Ink.muted)
                    }
                }
                .font(.system(size: 12))
                .foregroundStyle(Ink.muted)
            }
            .padding(16)
        }
        .buttonStyle(PressStyle())
        .disabled(editing)
    }
        private func title(_ cap: Cap) -> String {
        if let cat = book.categories.first(where: { $0.id == cap.categoryId }) { return Copy.name(cat.name, cat.nameZh) }
        return Copy.name(cap.label, cap.labelZh)
    }
    private func nudge(_ cap: Cap, _ dir: Int) {
        var ids = rows.map(\.id)
        guard let i = ids.firstIndex(of: cap.id) else { return }
        let j = i + dir
        guard ids.indices.contains(j) else { return }
        ids.swapAt(i, j)
        book.reorderBudgets(ids)
    }
    private var monthTitle: String { Copy.monthTitle(month) }
    private func daysLeft() -> Int {
        let cal = Calendar.current
        let today = Date()
        let dayNo = cal.component(.day, from: today)
        let count = cal.range(of: .day, in: .month, for: today)?.count ?? 30
        return max(1, count - dayNo + 1)
    }
    private func expectedUse() -> Double {
        let regular = book.rawRows("recurring").reduce(0.0) { sum, row in
            let type = (row["type"] as? String) ?? ""
            guard type == "expense" else { return sum }
            let amount = (row["amount"] as? NSNumber)?.doubleValue ?? Double(row["amount"] as? String ?? "") ?? 0
            let currency = (row["currency"] as? String) ?? "HKD"
            return sum + book.toHKD(amount, currency)
        }
        let once = book.rawRows("adhocBudgets").reduce(0.0) { sum, row in
            let when = (row["month"] as? String) ?? (row["date"] as? String) ?? ""
            guard when.hasPrefix(month) else { return sum }
            let amount = (row["amount"] as? NSNumber)?.doubleValue ?? 0
            return sum + book.toHKD(amount, (row["currency"] as? String) ?? "HKD")
        }
        return max(book.spent(in: month), regular + once)
    }
    private func tile(_ title: String, _ value: String, hot: Bool, tone: String = "") -> some View {
        let valueColor: Color = {
            switch tone {
            case "expense": return Ink.expense
            case "watch": return Ink.watch
            case "income": return Ink.income
            default: return Ink.foreground
            }
        }()
        return VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11, weight: .bold)).textCase(.uppercase).foregroundStyle(hot ? Ink.accent : Ink.muted)
            Text(value).font(.system(size: 16, weight: .heavy)).monospacedDigit().foregroundStyle(valueColor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(hot ? Ink.accentSoft : Color(red: 0.949, green: 0.949, blue: 0.969))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
    private func sectionHead(_ title: String, total: String? = nil, totalColor: Color = Ink.expense, more: (() -> Void)? = nil, add: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title).font(.system(size: 15, weight: .bold)).foregroundStyle(Ink.foreground)
                if let total, !total.isEmpty {
                    Text(total)
                        .font(.system(size: 12, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(totalColor)
                }
            }
            Spacer(minLength: 8)
            if let more {
                Button(action: more) {
                    Text(Copy.zh ? "全部" : "All")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundStyle(Ink.accent)
            }
            Button(action: add) { Image(systemName: "plus").frame(width: 44, height: 44) }.foregroundStyle(Ink.accent)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    /// Web `money(n, { sign: true })` style for Budget lumps.
    private func signedLump(_ value: Double, forceExpense: Bool = false) -> (text: String, color: Color) {
        if forceExpense {
            let absV = abs(value)
            return ("−" + Copy.money(absV, "HKD"), Ink.expense)
        }
        if value > 0 { return ("+" + Copy.money(value, "HKD"), Ink.income) }
        if value < 0 { return ("−" + Copy.money(abs(value), "HKD"), Ink.expense) }
        return (Copy.money(0, "HKD"), Ink.muted)
    }
    private func recordPreview(_ key: String, onEdit: @escaping (String) -> Void) -> some View {
        let month = TodayPage.monthKey(Date())
        let rows: [BagRow] = {
            if key == "adhocBudgets" {
                return book.rawRows(key).compactMap { dict -> BagRow? in
                    let id = RawDict.text(dict["id"])
                    guard !id.isEmpty else { return nil }
                    let when = {
                        let d = RawDict.text(dict["date"])
                        if !d.isEmpty { return d }
                        return RawDict.text(dict["month"])
                    }()
                    // Budget preview: this month, paid and unpaid (match web AdhocBlock)
                    guard when.hasPrefix(month) else { return nil }
                    let title = Copy.name(RawDict.text(dict["label"]), RawDict.text(dict["labelZh"]))
                    let ccy = RawDict.text(dict["currency"], "HKD")
                    let detail = Copy.money(RawDict.number(dict["amount"]), ccy.isEmpty ? "HKD" : ccy) + " · " + when
                    return BagRow(id: id, title: title.isEmpty ? id : title, detail: detail)
                }
                .prefix(6)
                .map { $0 }
            }
            if key == "recurring" {
                return book.rawRows(key).compactMap { dict -> BagRow? in
                    let id = RawDict.text(dict["id"])
                    guard !id.isEmpty else { return nil }
                    let title = Copy.name(RawDict.text(dict["label"]), RawDict.text(dict["labelZh"]))
                    let ccy = RawDict.text(dict["currency"], "HKD")
                    let next = RawDict.text(dict["nextDate"])
                    let detail = Copy.money(RawDict.number(dict["amount"]), ccy.isEmpty ? "HKD" : ccy) + (next.isEmpty ? "" : " · " + next)
                    return BagRow(id: id, title: title.isEmpty ? id : title, detail: detail)
                }
                .prefix(6)
                .map { $0 }
            }
            return Array(book.bag(key).prefix(4))
        }()
        return Group {
            if rows.isEmpty {
                Text(Copy.zh ? "未有紀錄" : "Nothing yet").font(.system(size: 13)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
            } else {
                Card {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        if index > 0 { Hairline() }
                        Button { onEdit(row.id) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.title).foregroundStyle(Ink.foreground)
                                    if !row.detail.isEmpty { Text(row.detail).font(.system(size: 12)).foregroundStyle(Ink.muted) }
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.faint)
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: 48)
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
        }
    }
}

struct AddBudgetSheet: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    @State private var categoryId = ""
    @State private var amount = "0"
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(Copy.zh ? "取消" : "Cancel") { dismiss() }.foregroundStyle(Ink.accent)
                Spacer()
                Text(Copy.zh ? "分類預算" : "Category budget").font(.system(size: 17, weight: .semibold))
                Spacer()
                Button(Copy.zh ? "加入" : "Add") {
                    guard !categoryId.isEmpty else { return }
                    book.addBudget(categoryId: categoryId, monthly: PadMath.resolve(amount))
                    dismiss()
                }.foregroundStyle(categoryId.isEmpty ? Ink.faint : Ink.accent)
            }
            .padding(16).background(Ink.elevated)
            ScrollView {
                Card {
                    ForEach(book.categories.filter { $0.parentId.isEmpty && $0.kind != "income" }) { cat in
                        Button { categoryId = cat.id } label: {
                            HStack {
                                Text(Copy.name(cat.name, cat.nameZh)).foregroundStyle(Ink.foreground)
                                Spacer()
                                if categoryId == cat.id { Image(systemName: "checkmark").foregroundStyle(Ink.accent) }
                            }.padding(.horizontal, 16).frame(minHeight: 48)
                        }.buttonStyle(PressStyle())
                    }
                }.padding(.top, 12)
                Text(Copy.money(PadMath.resolve(amount), "HKD"))
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.horizontal, 20)
            }
            AmountKeypad(value: $amount, currency: "HKD", onCurrencyTap: {}, short: true)
        }
        .background(Ink.background)
    }
}
