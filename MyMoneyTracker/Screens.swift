import SwiftUI
import UIKit

struct AppShell: View {
    @EnvironmentObject private var book: Book
    @State private var tab = 0
    @State private var adding = false

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 640 && geo.size.height >= 520
            HStack(spacing: 0) {
                if wide { rail }
                pages.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(Ink.background)
            .safeAreaInset(edge: .bottom, spacing: 0) { if !wide { phoneBar } }
        }
        .sheet(isPresented: $adding) { AddSheet() }
        .overlay { if !book.ready { gate } }
        .onAppear {
            if !book.ready { book.bootstrap() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { askICloud() }
        }
    }

    private var pages: some View {
        Group {
            switch tab {
            case 1: AssetsPage(adding: $adding)
            case 2: BudgetPage()
            case 3: ReportsPage()
            case 4: MorePage()
            default: TodayPage(adding: $adding)
            }
        }
    }

    private var rail: some View {
        VStack(spacing: 4) {
            ForEach(Array(tabs.enumerated()), id: \.offset) { index, item in
                Button { tab = index } label: {
                    VStack(spacing: 2) {
                        Image(systemName: item.icon).font(.system(size: 20))
                        Text(item.title).font(.system(size: 10, weight: .medium))
                    }
                    .foregroundStyle(tab == index ? Ink.accent : Ink.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(PressStyle())
            }
            Spacer()
            Button { adding = true } label: {
                Image(systemName: "plus").font(.system(size: 22, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 48, height: 48).background(Ink.accent).clipShape(Circle())
            }
            .buttonStyle(PressStyle())
            .padding(.bottom, 12)
        }
        .frame(width: 76)
        .background(Ink.elevated)
        .overlay(alignment: .trailing) { Ink.line.frame(width: 1) }
    }

    private var phoneBar: some View {
        HStack {
            ForEach(Array(tabs.enumerated()), id: \.offset) { index, item in
                Button { tab = index } label: {
                    VStack(spacing: 2) {
                        Image(systemName: item.icon).font(.system(size: 20))
                        Text(item.title).font(.system(size: 10, weight: .medium))
                    }
                    .foregroundStyle(tab == index ? Ink.accent : Ink.muted)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(PressStyle())
            }
        }
        .padding(.top, 6)
        .padding(.bottom, 4)
        .background(Ink.elevated)
        .overlay(alignment: .top) { Ink.line.frame(height: 1) }
    }

    private var tabs: [(title: String, icon: String)] {[
        (Copy.zh ? "今天" : "Today", "sun.max"),
        (Copy.zh ? "資產" : "Assets", "creditcard"),
        (Copy.zh ? "預算" : "Budget", "chart.pie"),
        (Copy.zh ? "報表" : "Reports", "doc.text"),
        (Copy.zh ? "更多" : "More", "ellipsis"),
    ]}

    private var gate: some View {
        ZStack {
            Ink.background.ignoresSafeArea()
            Text("HK Life Money").font(.system(size: 15)).foregroundStyle(Ink.muted)
        }
    }

    private func askICloud() {
        guard LedgerStore.accessChoice() == nil, let vc = topController() else { return }
        ICloudPrompt.ask(from: vc) { allowed in
            guard allowed else { return }
            DispatchQueue.global(qos: .utility).async { LedgerStore.warmUp() }
            if FileManager.default.ubiquityIdentityToken == nil, let host = topController() {
                ICloudPrompt.askSettings(from: host)
            } else {
                book.reloadFromCloud()
            }
        }
    }
}

struct TodayPage: View {
    @EnvironmentObject private var book: Book
    @Binding var adding: Bool
    @State private var month = Self.monthKey(Date())
    @State private var day = Self.dayKey(Date())
    @State private var query = ""
    var body: some View {
        let _ = book.localeTick
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    PageTitle(title: monthTitle, trailing: AnyView(HStack(spacing: 4) {
                        Button { book.flipLocale() } label: { Text(Copy.zh ? "繁" : "EN").font(.system(size: 15, weight: .bold)).frame(width: 44, height: 44) }
                        Button { adding = true } label: { Image(systemName: "plus").font(.system(size: 22)).frame(width: 44, height: 44) }
                    }.foregroundStyle(Ink.accent)))
                    HStack {
                        Button { shift(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                        Spacer()
                        Button {
                            month = Self.monthKey(Date())
                            day = Self.dayKey(Date())
                        } label: { Text(Copy.zh ? "今天" : "Today").font(.system(size: 15, weight: .bold)) }
                        Spacer()
                        Button { shift(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }
                    }
                    .foregroundStyle(Ink.accent)
                    .padding(.horizontal, 8)
                    Card {
                        MonthCalendar(month: month, selected: day, marks: marks) { picked in
                            day = picked
                            month = String(picked.prefix(7))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 10)
                    }
                    summary
                    if let trip = activeTrip { tripCard(trip) }
                    TextField(Copy.zh ? "搜尋" : "Search", text: $query)
                        .padding(12)
                        .background(Ink.elevated)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .padding(.horizontal, 16)
                    if dayRows.isEmpty {
                        Text(Copy.zh ? "這日未有交易" : "Nothing on this day")
                            .font(.system(size: 14)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
                    } else {
                        Card {
                            ForEach(Array(dayRows.enumerated()), id: \.element.id) { index, tx in
                                if index > 0 { Hairline() }
                                NavigationLink { TxDetail(tx: tx) } label: { TxLine(tx: tx) }.buttonStyle(PressStyle())
                            }
                        }
                    }
                }
                .padding(.bottom, 24)
            }
            .background(Ink.background)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var summary: some View {
        let spent = book.spent(in: month)
        let cap = book.monthCap
        return Card {
            HStack(spacing: 16) {
                Ring(paid: cap > 0 ? spent / cap : 0, size: 64, stroke: 5, tone: cap > 0 && spent > cap ? Ink.expense : Ink.income)
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.zh ? "本月支出" : "Spent this month").font(.system(size: 12)).foregroundStyle(Ink.muted)
                    Text(Copy.money(spent, "HKD")).font(.system(size: 28, weight: .bold, design: .rounded)).monospacedDigit()
                    Text((Copy.zh ? "收入 " : "Income ") + Copy.money(book.income(in: month), "HKD")).font(.system(size: 13)).foregroundStyle(Ink.muted)
                }
                Spacer()
            }
            .padding(16)
        }
    }

    private func tripCard(_ trip: Trip) -> some View {
        Card {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Copy.name(trip.name, trip.nameZh)).font(.system(size: 15, weight: .semibold))
                    Text("\(trip.start) – \(trip.end)").font(.system(size: 12)).foregroundStyle(Ink.muted)
                }
                Spacer()
                Text(Copy.money(trip.cashBudget, "HKD")).font(.system(size: 15, weight: .semibold)).monospacedDigit()
            }
            .padding(16)
        }
    }

    private var activeTrip: Trip? {
        let today = Self.dayKey(Date())
        return book.trips.first { !$0.start.isEmpty && !$0.end.isEmpty && $0.start <= today && today <= $0.end }
    }
    private var marks: Set<String> {
        Set(book.transactions.filter { !$0.planned && $0.date.hasPrefix(month) }.map(\.date))
    }
    private var dayRows: [Txn] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return book.transactions.filter { tx in
            guard !tx.planned, tx.date == day else { return false }
            if q.isEmpty { return true }
            return tx.note.lowercased().contains(q) || tx.payee.lowercased().contains(q) || tx.payeeZh.lowercased().contains(q)
        }
    }
    private var monthTitle: String {
        let parts = month.split(separator: "-")
        guard parts.count == 2, let y = Int(parts[0]), let m = Int(parts[1]) else { return month }
        if Copy.zh { return "\(y)年\(m)月" }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US")
        return "\(f.monthSymbols[m - 1]) \(y)"
    }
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

struct TxLine: View {
    @EnvironmentObject private var book: Book
    let tx: Txn
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 16)).foregroundStyle(Ink.foreground)
                Text(book.accounts.first { $0.id == tx.accountId }.map { Copy.name($0.name, $0.nameZh) } ?? "").font(.system(size: 12)).foregroundStyle(Ink.muted)
            }
            Spacer()
            Text(signed).font(.system(size: 16, weight: .semibold)).monospacedDigit()
                .foregroundStyle(tx.type == "income" ? Ink.income : tx.type == "expense" ? Ink.expense : Ink.foreground)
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
    private var signed: String {
        let n = Copy.money(tx.amount, tx.currency)
        if tx.type == "income" { return "+" + n }
        if tx.type == "expense" { return "−" + n }
        return n
    }
}

struct TxDetail: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    let tx: Txn
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Button { dismiss() } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }.foregroundStyle(Ink.accent)
                    Text(Copy.zh ? "交易" : "Transaction").font(.system(size: 20, weight: .bold))
                    Spacer()
                }
                .padding(.horizontal, 8)
                Card {
                    line(Copy.zh ? "金額" : "Amount", Copy.money(tx.amount, tx.currency))
                    Hairline(); line(Copy.zh ? "日期" : "Date", tx.date)
                    if !tx.note.isEmpty { Hairline(); line(Copy.zh ? "備註" : "Note", tx.note) }
                }
                Button(role: .destructive) { book.deleteTransaction(tx.id); dismiss() } label: {
                    Text(Copy.zh ? "刪除" : "Delete").frame(maxWidth: .infinity).frame(height: 48)
                }
                .foregroundStyle(Ink.expense)
                .background(Ink.elevated)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, 16)
            }
        }
        .background(Ink.background)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
    }
    private func line(_ k: String, _ v: String) -> some View {
        HStack { Text(k).foregroundStyle(Ink.muted); Spacer(); Text(v).foregroundStyle(Ink.foreground) }.padding(16)
    }
}

struct AssetsPage: View {
    @EnvironmentObject private var book: Book
    @Binding var adding: Bool
    @State private var editing = false
    @State private var creating = false
    var body: some View {
        let _ = book.localeTick
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    PageTitle(title: Copy.zh ? "資產" : "Assets", trailing: AnyView(HStack {
                        Button(editing ? (Copy.zh ? "完成" : "Done") : (Copy.zh ? "編輯" : "Edit")) { editing.toggle() }
                        Button { creating = true } label: { Image(systemName: "plus").frame(width: 44, height: 44) }
                    }.font(.system(size: 17, weight: .semibold)).foregroundStyle(Ink.accent)))
                    Card {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Copy.zh ? "淨資產" : "Net worth").font(.system(size: 12)).foregroundStyle(Ink.muted)
                            Text(Copy.money(book.netWorth(), "HKD")).font(.system(size: 28, weight: .bold, design: .rounded)).monospacedDigit()
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                    }
                    ForEach(Copy.groups, id: \.self) { group in
                        let rows = visible(group)
                        if editing || !rows.isEmpty {
                            Text(Copy.groupTitle(group)).font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
                            Card {
                                ForEach(Array(rows.enumerated()), id: \.element.id) { index, a in
                                    if index > 0 { Hairline() }
                                    HStack {
                                        if editing {
                                            Image(systemName: "line.3.horizontal").foregroundStyle(Ink.faint)
                                            Button { move(a, group, -1) } label: { Image(systemName: "chevron.up") }
                                            Button { move(a, group, 1) } label: { Image(systemName: "chevron.down") }
                                        }
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(Copy.name(a.name, a.nameZh)).foregroundStyle(Ink.foreground)
                                            Text(a.currency).font(.system(size: 12)).foregroundStyle(Ink.muted)
                                        }
                                        Spacer()
                                        Text(Copy.money(a.balance, a.currency)).font(.system(size: 16, weight: .semibold)).monospacedDigit()
                                        if editing { Menu(Copy.zh ? "搬" : "Move") { ForEach(Copy.groups, id: \.self) { g in Button(Copy.groupTitle(g)) { book.place(a.id, before: nil, group: g) } } }.foregroundStyle(Ink.accent) }
                                    }
                                    .padding(.horizontal, 16)
                                    .frame(minHeight: 56)
                                }
                            }
                        }
                    }
                }
                .padding(.bottom, 24)
            }
            .background(Ink.background)
            .sheet(isPresented: $creating) { NewAccountSheet() }
        }
    }
    private func visible(_ group: String) -> [Account] {
        book.accounts.filter { !$0.hidden && Copy.groupFor($0.type) == group }.sorted { $0.sortOrder < $1.sortOrder }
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
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var type = "current"
    @State private var currency = "HKD"
    @State private var balance = "0"
    private let types = [("current", "往來", "Current"), ("savings", "儲蓄", "Savings"), ("credit", "信用卡", "Credit"), ("investment", "投資", "Investment"), ("property", "物業", "Property"), ("other_asset", "其他", "Other")]
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(Copy.zh ? "取消" : "Cancel") { dismiss() }.foregroundStyle(Ink.accent)
                Spacer()
                Text(Copy.zh ? "新帳戶" : "New account").font(.system(size: 17, weight: .semibold))
                Spacer()
                Button(Copy.zh ? "加入" : "Add") {
                    book.addAccount(name: name.isEmpty ? (Copy.zh ? "帳戶" : "Account") : name, type: type, currency: currency, balance: PadMath.resolve(balance))
                    dismiss()
                }.foregroundStyle(Ink.accent)
            }
            .padding(16)
            .background(Ink.elevated)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Card {
                        TextField(Copy.zh ? "名稱" : "Name", text: $name).padding(16)
                    }
                    Text(Copy.zh ? "類型" : "Type").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
                    Card {
                        ForEach(types, id: \.0) { item in
                            Button { type = item.0 } label: {
                                HStack {
                                    Text(Copy.zh ? item.1 : item.2).foregroundStyle(Ink.foreground)
                                    Spacer()
                                    if type == item.0 { Image(systemName: "checkmark").foregroundStyle(Ink.accent) }
                                }
                                .padding(.horizontal, 16).frame(minHeight: 48)
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                    Text(Copy.money(PadMath.resolve(balance), currency))
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.horizontal, 20)
                }
            }
            AmountKeypad(value: $balance, currency: currency, onCurrencyTap: { cycleCurrency() }, short: true)
        }
        .background(Ink.background)
    }
    private func cycleCurrency() {
        let codes = ["HKD", "USD", "CNY", "JPY", "EUR", "GBP"]
        guard let i = codes.firstIndex(of: currency) else { currency = "HKD"; return }
        currency = codes[(i + 1) % codes.count]
    }
}

struct BudgetPage: View {
    @EnvironmentObject private var book: Book
    @State private var editing = false
    @State private var capText = ""
    @State private var editingCap = false
    private var month: String { TodayPage.monthKey(Date()) }
    private var rows: [Cap] { book.budgets.filter { $0.id != "b-month-total" }.sorted { $0.sortOrder < $1.sortOrder } }
    var body: some View {
        let _ = book.localeTick
        let spent = book.spent(in: month)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                PageTitle(title: Copy.zh ? "預算" : "Budget", trailing: AnyView(
                    Button(editing ? (Copy.zh ? "完成" : "Done") : (Copy.zh ? "編輯" : "Edit")) { editing.toggle() }
                        .font(.system(size: 17, weight: .semibold)).foregroundStyle(Ink.accent)
                ))
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(Copy.zh ? "本月尚餘" : "Left this month").font(.system(size: 12)).foregroundStyle(Ink.muted)
                        Text(Copy.money(book.monthCap - spent, "HKD")).font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit()
                        Button(Copy.zh ? "預算 \(Copy.money(book.monthCap, "HKD"))" : "Cap \(Copy.money(book.monthCap, "HKD"))") {
                            capText = book.monthCap == 0 ? "0" : String(format: "%g", book.monthCap)
                            editingCap = true
                        }
                            .font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.accent)
                        Track(value: book.monthCap > 0 ? spent / book.monthCap : 0, tint: book.monthCap > 0 && spent > book.monthCap ? Ink.expense : Ink.income)
                    }
                    .padding(16)
                }
                Text(Copy.zh ? "分類" : "Categories").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
                Card {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, cap in
                        if index > 0 { Hairline() }
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                if editing {
                                    Button { nudge(cap, -1) } label: { Image(systemName: "chevron.up") }
                                    Button { nudge(cap, 1) } label: { Image(systemName: "chevron.down") }
                                }
                                Text(title(cap)).foregroundStyle(Ink.foreground)
                                Spacer()
                                Text(Copy.money(book.spent(in: month, category: cap.categoryId), "HKD")).foregroundStyle(Ink.muted).monospacedDigit()
                            }
                            Track(value: cap.monthly > 0 ? book.spent(in: month, category: cap.categoryId) / cap.monthly : 0)
                            Text(Copy.money(cap.monthly, "HKD")).font(.system(size: 12)).foregroundStyle(Ink.muted)
                        }
                        .padding(16)
                    }
                }
            }
            .padding(.bottom, 24)
        }
        .background(Ink.background)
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
}
