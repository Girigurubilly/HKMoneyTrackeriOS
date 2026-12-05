import SwiftUI

/// Travel hub + trip detail + native trip editor (no webview, no RecordEdit).
struct TravelHubView: View {
    @EnvironmentObject private var book: Book
    @State private var showEditor = false
    @State private var editId: String? = nil
    @State private var showBudgetEditor = false
    @State private var budgetText = ""

    var body: some View {
        let _ = book.localeTick
        let today = TodayPage.dayKey(Date())
        let year = Int(today.prefix(4)) ?? 2026
        let groups = group(today)
        let ytd = bookYtd(year)
        let eff = TripsCalc.effectiveAnnualBudget(annual: book.annualTravelBudget, trips: book.trips, year: year)
        VStack(alignment: .leading, spacing: 12) {
            Card {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Copy.zh ? "今年旅費" : "Travel this year")
                            .font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.accent)
                        Text(Copy.money(ytd.total, "HKD")).font(.system(size: 28, weight: .semibold)).monospacedDigit()
                        Text("/ " + (eff.budget > 0 ? Copy.money(eff.budget, "HKD") : (Copy.zh ? "未設定" : "Not set")))
                            .font(.system(size: 12)).foregroundStyle(Ink.muted)
                        if eff.fromTrips {
                            Text(Copy.zh ? "預算來自各旅程合計" : "Budget from trip totals")
                                .font(.system(size: 11)).foregroundStyle(Ink.faint)
                        }
                    }
                    Spacer()
                    ZStack {
                        Ring(
                            paid: eff.budget > 0 ? min(ytd.total / eff.budget, 1) : 0,
                            size: 64, stroke: 5,
                            tone: eff.budget > 0 && ytd.total > eff.budget ? Ink.expense : Ink.income
                        )
                        Text(eff.budget > 0 ? "\(Int((ytd.total / eff.budget * 100).rounded()))%" : "—")
                            .font(.system(size: 11, weight: .semibold))
                    }
                }
                .padding(16)
                HStack(spacing: 8) {
                    tile(Copy.zh ? "已連結" : "Linked", Copy.money(ytd.linked, "HKD"))
                    tile(Copy.zh ? "未連結" : "Unlinked", Copy.money(ytd.unlinked, "HKD"))
                }
                .padding(.horizontal, 16).padding(.bottom, 12)
                Button {
                    budgetText = book.annualTravelBudget > 0 ? String(format: "%.0f", book.annualTravelBudget) : ""
                    showBudgetEditor = true
                } label: {
                    Text(Copy.zh ? "編輯年度旅費預算" : "Edit annual travel budget")
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.accent)
                        .frame(maxWidth: .infinity).padding(.bottom, 14)
                }
            }
            HStack {
                Text(Copy.zh ? "旅程" : "Trips").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted)
                Spacer()
                Button { editId = nil; showEditor = true } label: {
                    Image(systemName: "plus").frame(width: 44, height: 44)
                }.foregroundStyle(Ink.accent)
            }
            .padding(.horizontal, 16)

            section(Copy.zh ? "出發中" : "On trip", groups.on, today)
            section(Copy.zh ? "即將出發" : "Upcoming", groups.upcoming, today)
            if groups.on.isEmpty && groups.upcoming.isEmpty {
                Text(Copy.zh ? "未有行程" : "No trips").foregroundStyle(Ink.muted).padding(.horizontal, 20)
            }
            if !groups.past.isEmpty {
                Text(Copy.zh ? "已完結" : "Past trips")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted)
                    .padding(.horizontal, 20).padding(.top, 8)
                ForEach(groups.past) { trip in tripCard(trip, today: today) }
            }

            TripPlannerHandoffCard()
        }
        .sheet(isPresented: $showEditor) {
            TripEditorView(tripId: editId)
        }
        .sheet(isPresented: Binding(
            get: { book.pendingTripEstimate != nil || book.pendingTripProposal != nil || book.pendingTripLink != nil },
            set: { if !$0 { book.pendingTripEstimate = nil; book.pendingTripProposal = nil; book.pendingTripLink = nil } }
        )) {
            TripPlannerInboxSheet()
        }
        .sheet(isPresented: $showBudgetEditor) {
            ComposerEditorPage(
                title: Copy.zh ? "年度預算" : "Annual budget",
                onCancel: { showBudgetEditor = false },
                onSave: {
                    book.annualTravelBudget = PadMath.resolve(budgetText)
                    showBudgetEditor = false
                }
            ) {
                ComposerLabeledRow(label: Copy.zh ? "年度旅費預算（港元）" : "Annual travel budget (HKD)") {
                    TextField("0", text: $budgetText).keyboardType(.decimalPad).multilineTextAlignment(.trailing).foregroundStyle(Ink.accent).monospacedDigit()
                }
                Text(Copy.zh ? "填 0 即改為跟各旅程預算合計。" : "Set 0 to fall back to the sum of trip budgets.")
                    .font(.system(size: 12))
                    .foregroundStyle(Ink.muted)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
            }
        }
    }

    private func group(_ today: String) -> (on: [Trip], upcoming: [Trip], past: [Trip]) {
        var on: [Trip] = [], upcoming: [Trip] = [], past: [Trip] = []
        for trip in book.trips {
            if trip.status == "cancelled" { past.append(trip); continue }
            switch TripsCalc.phase(trip, today: today) {
            case .on: on.append(trip)
            case .upcoming: upcoming.append(trip)
            case .past: past.append(trip)
            }
        }
        let byStart: (Trip, Trip) -> Bool = { $0.start < $1.start }
        return (on.sorted(by: byStart), upcoming.sorted(by: byStart), past.sorted { $0.end > $1.end })
    }

    private func bookYtd(_ year: Int) -> (linked: Double, unlinked: Double, total: Double) {
        let ids = book.travelCategoryIds()
        let rows = book.transactions.map {
            (date: $0.date, type: $0.type, planned: $0.planned, categoryId: $0.categoryId,
             tripId: book.tripId(of: $0.id), amount: $0.amount, currency: $0.currency)
        }
        return TripsCalc.travelSpendYtd(txs: rows, year: year, travelIds: ids) { book.toHKD($0, $1) }
    }

    @ViewBuilder
    private func section(_ title: String, _ trips: [Trip], _ today: String) -> some View {
        if !trips.isEmpty {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
            ForEach(trips) { trip in tripCard(trip, today: today) }
        }
    }

    private func tripCard(_ trip: Trip, today: String) -> some View {
        let split = book.tripMoneySplit(for: trip.id)
        let used = TripsCalc.budgetUsed(spent: split.total, budget: trip.cashBudget)
        let phase = TripsCalc.phase(trip, today: today)
        return NavigationLink {
            TripDetailView(tripId: trip.id)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(Copy.name(trip.name, trip.nameZh)).font(.system(size: 16, weight: .semibold)).foregroundStyle(Ink.foreground)
                            Text(TripsCalc.phaseLabel(phase))
                                .font(.system(size: 10, weight: .semibold))
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(phase == .on ? Color(red: 0.89, green: 0.97, blue: 0.91) : Ink.background)
                                .foregroundStyle(phase == .on ? Ink.income : Ink.muted)
                                .clipShape(Capsule())
                        }
                        Text([trip.destination, "\(trip.start) – \(trip.end)"].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.system(size: 12)).foregroundStyle(Ink.muted)
                    }
                    Spacer()
                    if trip.cashBudget > 0 {
                        Text("\(Int((used.pct * 100).rounded()))%")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(used.remaining < 0 ? Ink.expense : Ink.income)
                    }
                }
                HStack {
                    Text((Copy.zh ? "已付 " : "Paid ") + Copy.money(split.paid, "HKD")).font(.system(size: 12)).foregroundStyle(Ink.expense)
                    Spacer()
                    Text((Copy.zh ? "預留 " : "Planned ") + Copy.money(split.scheduled, "HKD")).font(.system(size: 12)).foregroundStyle(Ink.watch)
                    Spacer()
                    Text((Copy.zh ? "尚餘 " : "Left ") + Copy.money(max(0, used.remaining), "HKD")).font(.system(size: 12)).foregroundStyle(Ink.income)
                }
            }
            .padding(16)
            .background(Ink.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, 16)
        }
        .buttonStyle(PressStyle())
        .contextMenu {
            Button(Copy.zh ? "編輯" : "Edit") { editId = trip.id; showEditor = true }
        }
    }

    private func tile(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11)).foregroundStyle(Ink.muted)
            Text(value).font(.system(size: 14, weight: .semibold)).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Ink.background)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct TripDetailView: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    var tripId: String
    @State private var showEditor = false
    @State private var showAddSpend = false
    @State private var dayPick: String? = nil
    @State private var linkPick: Txn? = nil

    var body: some View {
        let _ = book.localeTick
        let today = TodayPage.dayKey(Date())
        if let trip = book.trips.first(where: { $0.id == tripId }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Button { dismiss() } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }.foregroundStyle(Ink.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Copy.name(trip.name, trip.nameZh)).font(.system(size: 22, weight: .bold))
                            Text([trip.destination, TripsCalc.statusLabel(trip.status)].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.system(size: 13)).foregroundStyle(Ink.muted)
                        }
                        Spacer()
                        Button { showEditor = true } label: { Image(systemName: "pencil").frame(width: 44, height: 44) }.foregroundStyle(Ink.accent)
                    }
                    .padding(.horizontal, 8)

                    let split = book.tripMoneySplit(for: trip.id)
                    let used = TripsCalc.budgetUsed(spent: split.total, budget: trip.cashBudget)
                    Card {
                        HStack {
                            budgetCol(Copy.zh ? "已付" : "Paid", split.paid, Ink.expense)
                            budgetCol(Copy.zh ? "預留" : "Planned", split.scheduled, Ink.watch)
                            budgetCol(Copy.zh ? "尚餘" : "Left", max(0, used.remaining), Ink.income)
                        }
                        .padding(16)
                        if trip.cashBudget > 0 {
                            ProgressView(value: min(max(used.pct, 0), 1.2), total: 1)
                                .tint(used.remaining < 0 ? Ink.expense : Ink.income)
                                .padding(.horizontal, 16).padding(.bottom, 8)
                            Text((Copy.zh ? "預算 " : "Budget ") + Copy.money(trip.cashBudget, "HKD") + " · \(Int((used.pct * 100).rounded()))%")
                                .font(.system(size: 12)).foregroundStyle(Ink.muted)
                                .padding(.horizontal, 16).padding(.bottom, 12)
                        } else {
                            Text(Copy.zh ? "未設定旅程預算" : "No trip budget set")
                                .font(.system(size: 12)).foregroundStyle(Ink.muted)
                                .padding(.horizontal, 16).padding(.bottom, 12)
                        }
                        if trip.plannerEstimateAmount > 0 {
                            Hairline()
                            Text(Copy.zh
                                 ? "TripPlanner 預計 \(Copy.money(trip.plannerEstimateAmount, "HKD"))（\(trip.plannerEstimateCount) 項）"
                                 : "TripPlanner estimate \(Copy.money(trip.plannerEstimateAmount, "HKD")) (\(trip.plannerEstimateCount) items)")
                                .font(.system(size: 12)).foregroundStyle(Ink.muted)
                                .padding(16)
                        }
                    }

                    let cats = categoryRows(trip)
                    if !cats.isEmpty {
                        Text(Copy.zh ? "分類" : "Categories").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
                        Card {
                            ForEach(Array(cats.enumerated()), id: \.element.id) { i, row in
                                if i > 0 { Hairline() }
                                HStack {
                                    Text(row.name)
                                    Spacer()
                                    Text(Copy.money(row.amount, "HKD")).monospacedDigit().foregroundStyle(Ink.muted)
                                }
                                .padding(.horizontal, 16).frame(minHeight: 44)
                            }
                        }
                    }

                    Text(Copy.zh ? "每日" : "Days").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
                    let days = TripsCalc.days(start: trip.start, end: trip.end)
                    Card {
                        ForEach(Array(days.enumerated()), id: \.element) { idx, day in
                            if idx > 0 { Hairline() }
                            let spent = book.tripDaySpent(tripId: trip.id, day: day)
                            let index = TripsCalc.dayIndex(start: trip.start, end: trip.end, iso: day)
                            Button { dayPick = day } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(Copy.zh ? "第 \(index.day) 日" : "Day \(index.day)").font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.foreground)
                                        Text(day).font(.system(size: 12)).foregroundStyle(Ink.muted)
                                    }
                                    Spacer()
                                    Text(spent > 0 ? Copy.money(spent, "HKD") : "—").monospacedDigit().foregroundStyle(spent > 0 ? Ink.expense : Ink.faint)
                                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.faint)
                                }
                                .padding(.horizontal, 16).frame(minHeight: 48)
                            }
                            .buttonStyle(PressStyle())
                        }
                        if days.isEmpty {
                            Text(Copy.zh ? "未設定日期" : "No dates set").foregroundStyle(Ink.muted).padding(16)
                        }
                    }

                    Text(Copy.zh ? "交易" : "Transactions").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
                    let linked = book.transactions.filter { book.tripId(of: $0.id) == trip.id }.sorted { $0.date > $1.date }
                    Card {
                        if linked.isEmpty {
                            Text(Copy.zh ? "未有連結交易" : "No linked transactions").foregroundStyle(Ink.muted).padding(16)
                        } else {
                            ForEach(Array(linked.enumerated()), id: \.element.id) { i, tx in
                                if i > 0 { Hairline() }
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(Copy.name(tx.payee, tx.payeeZh).isEmpty ? (tx.note.isEmpty ? tx.categoryId : tx.note) : Copy.name(tx.payee, tx.payeeZh))
                                            .font(.system(size: 14, weight: .medium))
                                        Text(tx.date + (tx.planned ? (Copy.zh ? " · 預留" : " · Planned") : ""))
                                            .font(.system(size: 12)).foregroundStyle(Ink.muted)
                                    }
                                    Spacer()
                                    Text(Copy.money(tx.amount, tx.currency)).monospacedDigit().foregroundStyle(tx.type == "income" ? Ink.income : Ink.expense)
                                }
                                .padding(.horizontal, 16).frame(minHeight: 48)
                                .contextMenu {
                                    Button(Copy.zh ? "取消連結" : "Unlink", role: .destructive) { book.linkTrip(tx.id, "") }
                                }
                            }
                        }
                    }

                    Button { showAddSpend = true } label: {
                        Text(Copy.zh ? "記一筆到呢個旅程" : "Log spend to this trip")
                            .font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.white)
                            .frame(maxWidth: .infinity).frame(height: 48)
                            .background(Ink.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .padding(.horizontal, 16)

                    Button { linkNearest(trip, today: today) } label: {
                        Text(Copy.zh ? "把今日附近旅費交易連上" : "Link nearby travel txs for today")
                            .font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.accent)
                            .frame(maxWidth: .infinity).padding(.vertical, 8)
                    }
                }
                .padding(.bottom, 24)
            }
            .background(Ink.background)
            .navigationBarBackButtonHidden(true)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showEditor) { TripEditorView(tripId: trip.id) }
            .sheet(isPresented: $showAddSpend) {
                AddSheet(forceTripId: trip.id)
            }
            .sheet(item: Binding(get: { dayPick.map { DayPick(id: $0) } }, set: { dayPick = $0?.id })) { pick in
                TripDaySheet(tripId: trip.id, day: pick.id)
            }
        } else {
            VStack {
                Text(Copy.zh ? "搵唔到呢個旅程" : "Trip not found").foregroundStyle(Ink.muted)
                Button(Copy.zh ? "返回" : "Back") { dismiss() }
            }
        }
    }

    private func budgetCol(_ title: String, _ value: Double, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.system(size: 11)).foregroundStyle(Ink.muted)
            Text(Copy.money(value, "HKD")).font(.system(size: 15, weight: .semibold)).foregroundStyle(color).monospacedDigit()
        }
        .frame(maxWidth: .infinity)
    }

    private func categoryRows(_ trip: Trip) -> [(id: String, name: String, amount: Double)] {
        let txs = book.transactions.filter { book.tripId(of: $0.id) == trip.id && $0.type == "expense" && !$0.planned }
            .map { (categoryId: $0.categoryId, amount: $0.amount, currency: $0.currency) }
        return TripsCalc.categoryBreakdown(txs: txs, categories: book.categories) { book.toHKD($0, $1) }
    }

    private func linkNearest(_ trip: Trip, today: String) {
        let travel = book.travelCategoryIds()
        for tx in book.transactions where !tx.planned && tx.type == "expense" && book.tripId(of: tx.id).isEmpty {
            let inWindow = TripsCalc.coversDate(trip, date: tx.date) || abs(dayDelta(tx.date, today)) <= 1
            guard inWindow, travel.contains(tx.categoryId) else { continue }
            book.linkTrip(tx.id, trip.id)
        }
    }

    private func dayDelta(_ a: String, _ b: String) -> Int {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        guard let da = f.date(from: String(a.prefix(10))), let db = f.date(from: String(b.prefix(10))) else { return 99 }
        return Calendar.current.dateComponents([.day], from: da, to: db).day ?? 99
    }
}

private struct DayPick: Identifiable { var id: String }

struct TripDaySheet: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    var tripId: String
    var day: String

    var body: some View {
        let _ = book.localeTick
        let txs = book.transactions.filter { book.tripId(of: $0.id) == tripId && $0.date == day }
        NavigationStack {
            List {
                Section {
                    Text(Copy.money(book.tripDaySpent(tripId: tripId, day: day), "HKD"))
                        .font(.system(size: 22, weight: .bold)).monospacedDigit()
                } header: { Text(day) }
                Section(Copy.zh ? "當日交易" : "That day") {
                    if txs.isEmpty {
                        Text(Copy.zh ? "未有交易" : "No transactions").foregroundStyle(.secondary)
                    } else {
                        ForEach(txs) { tx in
                            HStack {
                                Text(Copy.name(tx.payee, tx.payeeZh).isEmpty ? tx.note : Copy.name(tx.payee, tx.payeeZh))
                                Spacer()
                                Text(Copy.money(tx.amount, tx.currency)).monospacedDigit()
                            }
                        }
                    }
                }
            }
            .navigationTitle(Copy.zh ? "旅程日" : "Trip day")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(Copy.zh ? "完成" : "Done") { dismiss() } } }
        }
    }
}

struct TripEditorView: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    var tripId: String?
    @State private var name = ""
    @State private var nameZh = ""
    @State private var destination = ""
    @State private var start = ""
    @State private var end = ""
    @State private var status = "planning"
    @State private var cashBudget = ""
    @State private var milesTarget = ""
    @State private var plannerId = ""
    @State private var plannerTitle = ""
    @State private var pickStatus = false

    var body: some View {
        let _ = book.localeTick
        ComposerEditorPage(
            title: tripId == nil ? (Copy.zh ? "新增旅程" : "New trip") : (Copy.zh ? "編輯旅程" : "Edit trip"),
            onCancel: { dismiss() },
            onSave: save
        ) {
            Text(Copy.zh ? "基本" : "Basics")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Ink.muted)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 6)
            ComposerLabeledRow(label: Copy.zh ? "名稱（英文）" : "Name (EN)") {
                TextField("", text: $name).multilineTextAlignment(.trailing).foregroundStyle(Ink.accent)
            }
            ComposerLabeledRow(label: Copy.zh ? "名稱（中文）" : "Name (ZH)") {
                TextField("", text: $nameZh).multilineTextAlignment(.trailing).foregroundStyle(Ink.accent)
            }
            ComposerLabeledRow(label: Copy.zh ? "目的地" : "Destination") {
                TextField("", text: $destination).multilineTextAlignment(.trailing).foregroundStyle(Ink.accent)
            }
            ComposerLabeledRow(label: Copy.zh ? "開始" : "Start") {
                TextField("yyyy-MM-dd", text: $start)
                    .textInputAutocapitalization(.never)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(Ink.accent)
            }
            ComposerLabeledRow(label: Copy.zh ? "結束" : "End") {
                TextField("yyyy-MM-dd", text: $end)
                    .textInputAutocapitalization(.never)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(Ink.accent)
            }
            Button { pickStatus = true } label: {
                ComposerLabeledRow(label: Copy.zh ? "狀態" : "Status") {
                    HStack(spacing: 4) {
                        Text(statusLabel).foregroundStyle(Ink.foreground)
                        Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Ink.faint)
                    }
                }
            }
            .buttonStyle(PressStyle())

            Text(Copy.zh ? "預算" : "Budget")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Ink.muted)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 6)
            ComposerLabeledRow(label: Copy.zh ? "現金預算（港元）" : "Cash budget (HKD)") {
                TextField("0", text: $cashBudget).keyboardType(.decimalPad).multilineTextAlignment(.trailing).foregroundStyle(Ink.accent).monospacedDigit()
            }

            Text(Copy.zh ? "TripPlanner（可選）" : "TripPlanner (optional)")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Ink.muted)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 6)
            ComposerLabeledRow(label: "plannerId") {
                TextField("", text: $plannerId).textInputAutocapitalization(.never).multilineTextAlignment(.trailing).foregroundStyle(Ink.accent)
            }
            ComposerLabeledRow(label: Copy.zh ? "計劃標題" : "Planner title") {
                TextField("", text: $plannerTitle).multilineTextAlignment(.trailing).foregroundStyle(Ink.accent)
            }
            Text(Copy.zh
                 ? "唔會喺 App 入面開網頁或 GitHub；只儲存參考 ID。"
                 : "The app does not open the web or GitHub; this only stores a reference id.")
                .font(.system(size: 12))
                .foregroundStyle(Ink.muted)
                .padding(.horizontal, 16)
                .padding(.top, 8)

            if tripId != nil {
                Button(Copy.zh ? "刪除旅程" : "Delete trip", role: .destructive) {
                    if let tripId { book.deleteTrip(tripId) }
                    dismiss()
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Ink.expense)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .padding(.top, 16)
            }
        }
        .sheet(isPresented: $pickStatus) {
            ComposerChoiceSheet(
                title: Copy.zh ? "狀態" : "Status",
                selectedId: status,
                items: [
                    ComposerChoiceItem(id: "planning", title: Copy.zh ? "計劃中" : "Planning"),
                    ComposerChoiceItem(id: "booked", title: Copy.zh ? "已訂" : "Booked"),
                    ComposerChoiceItem(id: "completed", title: Copy.zh ? "已完" : "Completed"),
                    ComposerChoiceItem(id: "cancelled", title: Copy.zh ? "已取消" : "Cancelled"),
                ],
                onCancel: { pickStatus = false },
                onSelect: { status = $0; pickStatus = false }
            )
        }
        .onAppear(perform: load)
    }

    private var statusLabel: String {
        switch status {
        case "booked": return Copy.zh ? "已訂" : "Booked"
        case "completed": return Copy.zh ? "已完" : "Completed"
        case "cancelled": return Copy.zh ? "已取消" : "Cancelled"
        default: return Copy.zh ? "計劃中" : "Planning"
        }
    }

    private func load() {
        guard let tripId, let trip = book.trips.first(where: { $0.id == tripId }) else {
            let today = TodayPage.dayKey(Date())
            start = today
            end = today
            return
        }
        name = trip.name; nameZh = trip.nameZh; destination = trip.destination
        start = trip.start; end = trip.end; status = trip.status
        cashBudget = trip.cashBudget > 0 ? String(format: "%.0f", trip.cashBudget) : ""
        milesTarget = trip.milesTarget > 0 ? String(format: "%.0f", trip.milesTarget) : ""
        plannerId = trip.plannerId; plannerTitle = trip.plannerTitle
    }

    private func save() {
        let id = tripId ?? UUID().uuidString
        let existing = book.trips.first { $0.id == id }
        let trip = Trip(
            id: id,
            name: name.isEmpty ? (nameZh.isEmpty ? (Copy.zh ? "旅程" : "Trip") : nameZh) : name,
            nameZh: nameZh.isEmpty ? name : nameZh,
            destination: destination,
            start: start,
            end: end.isEmpty ? start : end,
            status: status,
            cashBudget: PadMath.resolve(cashBudget),
            cashSaved: existing?.cashSaved ?? 0,
            milesTarget: PadMath.resolve(milesTarget),
            milesSaved: existing?.milesSaved ?? 0,
            monthlyCash: existing?.monthlyCash ?? 0,
            plannerId: plannerId,
            plannerTitle: plannerTitle,
            plannerEstimateAmount: existing?.plannerEstimateAmount ?? 0,
            plannerEstimateAt: existing?.plannerEstimateAt ?? "",
            plannerEstimateCount: existing?.plannerEstimateCount ?? 0
        )
        book.saveTrip(trip)
        dismiss()
    }
}



struct TripPlannerHandoffCard: View {
    @EnvironmentObject private var book: Book
    @State private var paste = ""
    @State private var message = ""

    var body: some View {
        let _ = book.localeTick
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Text(Copy.zh ? "TripPlanner 交接" : "TripPlanner handoff")
                    .font(.system(size: 13, weight: .semibold))
                Text(Copy.zh
                     ? "用 App 連結（mymoneytracker:// 或 MoneyTracker 網址嘅 #estimate= / #proposal= / #link=）接收。唔會喺 App 入面開網頁。"
                     : "Receive via app link (mymoneytracker:// or a MoneyTracker URL with #estimate= / #proposal= / #link=). The app does not open a webview.")
                    .font(.system(size: 12)).foregroundStyle(Ink.muted)
                TextField(Copy.zh ? "貼上連結或 token" : "Paste link or token", text: $paste)
                    .textInputAutocapitalization(.never)
                    .font(.system(size: 13))
                HStack {
                    Button(Copy.zh ? "套用" : "Apply") {
                        book.applyTripPaste(paste)
                        if book.pendingTripEstimate == nil && book.pendingTripProposal == nil && book.pendingTripLink == nil {
                            message = Copy.zh ? "讀唔到呢個 token。" : "Could not read that token."
                        } else {
                            message = ""
                            paste = ""
                        }
                    }
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.accent)
                    Spacer()
                    if let url = URL(string: TripLinkParse.plannerURL) {
                        Link(Copy.zh ? "喺 Safari 開 TripPlanner" : "Open TripPlanner in Safari", destination: url)
                            .font(.system(size: 12)).foregroundStyle(Ink.muted)
                    }
                }
                if !message.isEmpty {
                    Text(message).font(.system(size: 12)).foregroundStyle(Ink.expense)
                }
            }
            .padding(16)
        }
    }
}

struct TripPlannerInboxSheet: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTripId = ""
    @State private var setBudget = true
    @State private var accountId = ""

    var body: some View {
        let _ = book.localeTick
        NavigationStack {
            Form {
                if let estimate = book.pendingTripEstimate {
                    let sum = TripLinkParse.estimateInHKD(estimate) { book.toHKD($0, $1) }
                    Section(Copy.zh ? "行程預計" : "Trip estimate") {
                        Text(estimate.trip.isEmpty ? (Copy.zh ? "未命名旅程" : "Untitled trip") : estimate.trip)
                        Text(Copy.money(sum.total, "HKD") + " · \(estimate.count > 0 ? estimate.count : estimate.lines.count) " + (Copy.zh ? "項" : "items"))
                            .font(.headline).monospacedDigit()
                        if !sum.unknown.isEmpty {
                            Text((Copy.zh ? "未支援貨幣：" : "Unsupported currencies: ") + sum.unknown.joined(separator: ", "))
                                .foregroundStyle(.secondary)
                        }
                        Picker(Copy.zh ? "套用到旅程" : "Apply to trip", selection: $selectedTripId) {
                            Text(Copy.zh ? "自動配對" : "Auto-match").tag("")
                            ForEach(book.trips.filter { $0.status != "cancelled" }) { trip in
                                Text(Copy.name(trip.name, trip.nameZh)).tag(trip.id)
                            }
                        }
                        Toggle(Copy.zh ? "同時設為現金預算" : "Also set cash budget", isOn: $setBudget)
                        Button(Copy.zh ? "儲存預計" : "Save estimate") {
                            book.applyTripEstimate(estimate, setBudget: setBudget, tripId: selectedTripId.isEmpty ? nil : selectedTripId)
                            dismiss()
                        }
                    }
                }
                if let proposal = book.pendingTripProposal {
                    Section(Copy.zh ? "記帳提案（\(proposal.items.count)）" : "Spend proposal (\(proposal.items.count))") {
                        Text(proposal.trip)
                        ForEach(Array(proposal.items.enumerated()), id: \.offset) { _, item in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(item.label)
                                    Text(item.date).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(Copy.money(item.amount, item.currency)).monospacedDigit()
                            }
                        }
                        Picker(Copy.zh ? "旅程" : "Trip", selection: $selectedTripId) {
                            ForEach(book.trips.filter { $0.status != "cancelled" }) { trip in
                                Text(Copy.name(trip.name, trip.nameZh)).tag(trip.id)
                            }
                        }
                        Picker(Copy.zh ? "帳戶" : "Account", selection: $accountId) {
                            ForEach(book.accounts.filter { !$0.hidden && $0.currency != "MILES" }) { acc in
                                Text(Copy.name(acc.name, acc.nameZh)).tag(acc.id)
                            }
                        }
                        Button(Copy.zh ? "確認入帳／排程" : "Confirm post / schedule") {
                            let trip = selectedTripId.isEmpty ? (book.trips.first?.id ?? "") : selectedTripId
                            let account = accountId.isEmpty ? (book.accounts.first { !$0.hidden }?.id ?? "") : accountId
                            guard !trip.isEmpty, !account.isEmpty else { return }
                            book.applyTripProposal(proposal, tripId: trip, accountId: account)
                            dismiss()
                        }
                    }
                }
                if let link = book.pendingTripLink {
                    Section(Copy.zh ? "連結 TripPlanner 行程" : "Link TripPlanner book") {
                        Text(link.title.isEmpty ? link.bookId : link.title)
                        Text("tripId: \(link.tripId)")
                        Button(Copy.zh ? "儲存連結" : "Save link") {
                            book.applyTripLink(link)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(Copy.zh ? "TripPlanner" : "TripPlanner")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.zh ? "關閉" : "Close") {
                        book.pendingTripEstimate = nil
                        book.pendingTripProposal = nil
                        book.pendingTripLink = nil
                        dismiss()
                    }
                }
            }
            .onAppear {
                if selectedTripId.isEmpty { selectedTripId = book.trips.first { $0.status != "cancelled" }?.id ?? "" }
                if accountId.isEmpty { accountId = book.accounts.first { !$0.hidden && $0.currency != "MILES" }?.id ?? "" }
            }
        }
    }
}
