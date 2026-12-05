import SwiftUI
import UIKit

struct NativeTabs: View {
    @EnvironmentObject private var book: Book
    @State private var tab = 0
    @State private var adding = false

    var body: some View {
        TabView(selection: $tab) {
            TodayScreen(adding: $adding).tag(0).tabItem { Label(Copy.zh ? "今天" : "Today", systemImage: "sun.max") }
            AssetsScreen().tag(1).tabItem { Label(Copy.zh ? "資產" : "Assets", systemImage: "creditcard") }
            BudgetScreen().tag(2).tabItem { Label(Copy.zh ? "預算" : "Budget", systemImage: "chart.pie") }
            MoreScreen().tag(3).tabItem { Label(Copy.zh ? "更多" : "More", systemImage: "ellipsis") }
        }
        .sheet(isPresented: $adding) { AddSheet() }
        .overlay {
            if !book.ready {
                ZStack {
                    Color(.systemBackground)
                    ProgressView(Copy.zh ? "打開帳本…" : "Opening your book…")
                }
                .ignoresSafeArea()
            }
        }
        .onAppear {
            if !book.ready { book.bootstrap() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { askICloud() }
        }
    }

    private func askICloud() {
        guard LedgerStore.accessChoice() == nil, let vc = topController() else { return }
        ICloudPrompt.ask(from: vc) { allowed in
            if allowed {
                LedgerStore.warmUp()
                if FileManager.default.ubiquityIdentityToken == nil {
                    ICloudPrompt.askSettings(from: vc)
                } else {
                    book.reloadFromCloud()
                }
            }
        }
    }
}

struct TodayScreen: View {
    @EnvironmentObject private var book: Book
    @Binding var adding: Bool
    @State private var month = Self.monthKey(Date())
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Copy.zh ? "本月支出" : "Spent this month").font(.subheadline).foregroundStyle(.secondary)
                        Text(Copy.money(book.spent(in: month), "HKD")).font(.system(size: 34, weight: .bold, design: .rounded))
                        Text((Copy.zh ? "收入 " : "Income ") + Copy.money(book.income(in: month), "HKD"))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
                ForEach(grouped.keys.sorted(by: >), id: \.self) { day in
                    Section(dayLabel(day)) {
                        ForEach(grouped[day] ?? []) { tx in
                            NavigationLink {
                                TxDetail(tx: tx)
                            } label: {
                                TxRow(tx: tx)
                            }
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: Copy.zh ? "搜尋" : "Search")
            .navigationTitle(monthTitle)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { adding = true } label: { Image(systemName: "plus") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { shift(1) } label: { Image(systemName: "chevron.right") }
                }
            }
        }
    }

    private var grouped: [String: [Txn]] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let rows = book.transactions.filter { tx in
            guard !tx.planned, tx.date.hasPrefix(month) else { return false }
            if q.isEmpty { return true }
            return tx.note.lowercased().contains(q) || tx.payee.lowercased().contains(q) || tx.payeeZh.lowercased().contains(q)
        }
        return Dictionary(grouping: rows, by: \.date)
    }

    private var monthTitle: String {
        let parts = month.split(separator: "-")
        guard parts.count == 2, let y = Int(parts[0]), let m = Int(parts[1]) else { return month }
        if Copy.zh { return "\(y)年\(m)月" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        return "\(f.monthSymbols[m - 1]) \(y)"
    }

    private func dayLabel(_ day: String) -> String { String(day.dropFirst(5)) }

    private func shift(_ delta: Int) {
        var c = DateComponents()
        c.year = Int(month.prefix(4))
        c.month = Int(month.suffix(2))
        c.day = 1
        let cal = Calendar.current
        guard let date = cal.date(from: c), let next = cal.date(byAdding: .month, value: delta, to: date) else { return }
        month = Self.monthKey(next)
    }

    static func monthKey(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM"
        return f.string(from: date)
    }
}

struct TxRow: View {
    @EnvironmentObject private var book: Book
    let tx: Txn
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(signed)
                .font(.body.weight(.semibold))
                .foregroundStyle(tx.type == "income" ? Color.green : Color.primary)
        }
    }
    private var title: String {
        let note = Copy.name(tx.payee, tx.payeeZh)
        if !note.isEmpty { return note }
        if let cat = book.categories.first(where: { $0.id == tx.categoryId }) { return Copy.name(cat.name, cat.nameZh) }
        return tx.type == "income" ? (Copy.zh ? "收入" : "Income") : tx.type == "transfer" ? (Copy.zh ? "轉帳" : "Transfer") : (Copy.zh ? "支出" : "Expense")
    }
    private var subtitle: String {
        book.accounts.first { $0.id == tx.accountId }.map { Copy.name($0.name, $0.nameZh) } ?? ""
    }
    private var signed: String {
        let n = Copy.money(tx.amount, tx.currency)
        if tx.type == "income" { return "+" + n }
        if tx.type == "transfer" { return n }
        return "−" + n
    }
}

struct TxDetail: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    let tx: Txn
    var body: some View {
        List {
            LabeledContent(Copy.zh ? "金額" : "Amount", value: Copy.money(tx.amount, tx.currency))
            LabeledContent(Copy.zh ? "日期" : "Date", value: tx.date)
            if !tx.note.isEmpty { LabeledContent(Copy.zh ? "備註" : "Note", value: tx.note) }
        }
        .navigationTitle(Copy.zh ? "交易" : "Transaction")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .bottomBar) {
                Button(role: .destructive) {
                    book.deleteTransaction(tx.id)
                    dismiss()
                } label: { Text(Copy.zh ? "刪除" : "Delete") }
            }
        }
    }
}

struct AssetsScreen: View {
    @EnvironmentObject private var book: Book
    @State private var editing = false
    @State private var creating = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Copy.zh ? "資產淨值" : "Net worth").font(.subheadline).foregroundStyle(.secondary)
                        Text(Copy.money(book.netWorth(), "HKD")).font(.title.weight(.bold))
                    }
                }
                ForEach(Copy.groups, id: \.self) { group in
                    let rows = visible(group)
                    if editing || !rows.isEmpty {
                        Section(Copy.groupTitle(group)) {
                            ForEach(rows) { a in
                                NavigationLink { AccountDetail(accountID: a.id) } label: { AccountRow(account: a) }
                                    .contextMenu {
                                        ForEach(Copy.groups, id: \.self) { g in
                                            Button(Copy.groupTitle(g)) { book.place(a.id, before: nil, group: g) }
                                        }
                                    }
                            }
                            .onMove { from, to in
                                var rows = visible(group)
                                rows.move(fromOffsets: from, toOffset: to)
                                book.reorder(group: group, ids: rows.map(\.id))
                            }
                        }
                    }
                }
            }
            .environment(\.editMode, .constant(editing ? .active : .inactive))
            .navigationTitle(Copy.zh ? "資產" : "Assets")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(editing ? (Copy.zh ? "完成" : "Done") : (Copy.zh ? "編輯" : "Edit")) { editing.toggle() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { creating = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $creating) { NewAccountSheet() }
        }
    }

    private func visible(_ group: String) -> [Account] {
        book.accounts.filter { !$0.hidden && Copy.groupFor($0.type) == group }.sorted { $0.sortOrder < $1.sortOrder }
    }
}

struct AccountRow: View {
    let account: Account
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.name(account.name, account.nameZh))
                Text(account.currency).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(Copy.money(account.balance, account.currency)).font(.body.weight(.semibold))
        }
    }
}

struct AccountDetail: View {
    @EnvironmentObject private var book: Book
    let accountID: String
    var account: Account? { book.accounts.first { $0.id == accountID } }
    var body: some View {
        List {
            if let account {
                Section {
                    Text(Copy.money(account.balance, account.currency)).font(.title.weight(.bold))
                }
                Section(Copy.zh ? "搬到" : "Move to") {
                    ForEach(Copy.groups, id: \.self) { g in
                        Button(Copy.groupTitle(g)) { book.place(account.id, before: nil, group: g) }
                            .disabled(Copy.groupFor(account.type) == g)
                    }
                }
                Section(Copy.zh ? "交易" : "Transactions") {
                    ForEach(Array(book.transactions.filter { $0.accountId == account.id || $0.toAccountId == account.id }.prefix(40))) { tx in
                        TxRow(tx: tx)
                    }
                }
            }
        }
        .navigationTitle(account.map { Copy.name($0.name, $0.nameZh) } ?? "")
        .toolbar {
            if let account {
                ToolbarItem(placement: .bottomBar) {
                    Button(role: .destructive) { _ = book.deleteAccount(account.id) } label: { Text(Copy.zh ? "刪除帳戶" : "Delete account") }
                }
            }
        }
    }
}

struct NewAccountSheet: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var type = "current"
    @State private var currency = "HKD"
    @State private var balance = ""
    private let types = ["current", "savings", "credit", "investment", "property", "other_asset"]
    var body: some View {
        NavigationStack {
            Form {
                TextField(Copy.zh ? "名稱" : "Name", text: $name)
                Picker(Copy.zh ? "類型" : "Type", selection: $type) {
                    ForEach(types, id: \.self) { Text($0).tag($0) }
                }
                Picker(Copy.zh ? "貨幣" : "Currency", selection: $currency) {
                    ForEach(["HKD", "USD", "CNY", "JPY", "EUR", "GBP"], id: \.self) { Text($0).tag($0) }
                }
                TextField(Copy.zh ? "結餘" : "Balance", text: $balance).keyboardType(.decimalPad)
            }
            .navigationTitle(Copy.zh ? "新帳戶" : "New account")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.zh ? "取消" : "Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.zh ? "加入" : "Add") {
                        let n = Double(balance.replacingOccurrences(of: ",", with: "")) ?? 0
                        book.addAccount(name: name.isEmpty ? (Copy.zh ? "帳戶" : "Account") : name, type: type, currency: currency, balance: n)
                        dismiss()
                    }
                }
            }
        }
    }
}

struct BudgetScreen: View {
    @EnvironmentObject private var book: Book
    @State private var editing = false
    @State private var capText = ""
    @State private var editingCap = false
    private var month: String { TodayScreen.monthKey(Date()) }
    private var rows: [Cap] {
        book.budgets.filter { $0.id != "b-month-total" }.sorted { $0.sortOrder < $1.sortOrder }
    }
    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Copy.zh ? "本月尚餘" : "Left this month").font(.subheadline).foregroundStyle(.secondary)
                        Text(Copy.money(book.monthCap - book.spent(in: month), "HKD")).font(.system(size: 34, weight: .bold, design: .rounded))
                        Button(Copy.zh ? "預算 \(Copy.money(book.monthCap, "HKD"))" : "Cap \(Copy.money(book.monthCap, "HKD"))") { editingCap = true }
                            .font(.subheadline)
                    }
                    ProgressView(value: min(1, book.monthCap > 0 ? book.spent(in: month) / book.monthCap : 0))
                }
                Section(Copy.zh ? "分類" : "Categories") {
                    ForEach(rows) { cap in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(title(cap))
                                Spacer()
                                Text(Copy.money(book.spent(in: month, category: cap.categoryId), "HKD"))
                                    .foregroundStyle(.secondary)
                            }
                            ProgressView(value: min(1, cap.monthly > 0 ? book.spent(in: month, category: cap.categoryId) / cap.monthly : 0))
                            Text(Copy.money(cap.monthly, "HKD")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .onMove { from, to in
                        var ids = rows.map(\.id)
                        ids.move(fromOffsets: from, toOffset: to)
                        book.reorderBudgets(ids)
                    }
                }
            }
            .environment(\.editMode, .constant(editing ? .active : .inactive))
            .navigationTitle(Copy.zh ? "預算" : "Budget")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(editing ? (Copy.zh ? "完成" : "Done") : (Copy.zh ? "編輯" : "Edit")) { editing.toggle() }
                }
            }
            .alert(Copy.zh ? "本月預算" : "Monthly cap", isPresented: $editingCap) {
                TextField("HKD", text: $capText).keyboardType(.decimalPad)
                Button(Copy.zh ? "儲存" : "Save") {
                    book.setMonthCap(Double(capText.replacingOccurrences(of: ",", with: "")) ?? book.monthCap)
                }
                Button(Copy.zh ? "取消" : "Cancel", role: .cancel) {}
            }
        }
    }
    private func title(_ cap: Cap) -> String {
        if let cat = book.categories.first(where: { $0.id == cap.categoryId }) { return Copy.name(cat.name, cat.nameZh) }
        return Copy.name(cap.label, cap.labelZh)
    }
}

struct MoreScreen: View {
    @EnvironmentObject private var book: Book
    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("iCloud", value: book.icloudOn ? (Copy.zh ? "已開啟" : "On") : (Copy.zh ? "未開啟" : "Off"))
                    Button(Copy.zh ? "備份到 iCloud" : "Back up to iCloud") { backup() }
                    Button(Copy.zh ? "從 iCloud 還原" : "Restore from iCloud") {
                        guard LedgerStore.cloudAllowed else { backup(); return }
                        book.reloadFromCloud()
                    }
                    if !book.status.isEmpty {
                        Text(book.status).font(.footnote).foregroundStyle(.secondary)
                    }
                } footer: {
                    Text(Copy.zh
                         ? "帳本留喺呢個 App。允許 iCloud 之後，檔案 App 的 iCloud Drive / MoneyTracker 會見到 ledger.json。退休、行程等詳細報表的資料會原樣保留，呢版先做好每日記帳。"
                         : "The book stays in this app. After you allow iCloud, Files shows ledger.json in iCloud Drive / MoneyTracker. Retirement and trip data is kept as-is. This version is the daily book.")
                }
            }
            .navigationTitle(Copy.zh ? "更多" : "More")
        }
    }

    private func backup() {
        guard let vc = topController() else { book.backupNow(); return }
        if LedgerStore.accessChoice() == "allow" {
            book.backupNow()
            return
        }
        ICloudPrompt.ask(from: vc, force: LedgerStore.accessChoice() == "deny") { allowed in
            if allowed {
                LedgerStore.warmUp()
                if FileManager.default.ubiquityIdentityToken == nil {
                    ICloudPrompt.askSettings(from: vc)
                }
                book.backupNow()
            }
        }
    }
}

struct AddSheet: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    @State private var kind = "expense"
    @State private var amount = "0"
    @State private var accountId = ""
    @State private var toAccountId = ""
    @State private var categoryId = ""
    @State private var note = ""
    @State private var date = Date()

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                let side = geo.size.width >= 640 && geo.size.height >= 520
                if side {
                    HStack(spacing: 0) {
                        form.frame(maxWidth: .infinity, maxHeight: .infinity)
                        Divider()
                        keypad.frame(width: min(360, geo.size.width * 0.38))
                    }
                } else {
                    VStack(spacing: 0) {
                        form
                        keypad.frame(height: 280)
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.zh ? "取消" : "Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(Copy.zh ? "儲存" : "Save") { save() }.disabled(!canSave) }
            }
            .onAppear {
                if accountId.isEmpty { accountId = book.accounts.first { !$0.hidden }?.id ?? "" }
            }
        }
    }

    private var title: String {
        kind == "income" ? (Copy.zh ? "收入" : "Income") : kind == "transfer" ? (Copy.zh ? "轉帳" : "Transfer") : (Copy.zh ? "支出" : "Expense")
    }
    private var canSave: Bool { (Double(amount) ?? 0) > 0 && !accountId.isEmpty && (kind != "transfer" || !toAccountId.isEmpty) }

    private var form: some View {
        Form {
            Picker(Copy.zh ? "種類" : "Type", selection: $kind) {
                Text(Copy.zh ? "支出" : "Expense").tag("expense")
                Text(Copy.zh ? "收入" : "Income").tag("income")
                Text(Copy.zh ? "轉帳" : "Transfer").tag("transfer")
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
            Text(Copy.money(Double(amount) ?? 0, book.accounts.first { $0.id == accountId }?.currency ?? "HKD"))
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .frame(maxWidth: .infinity, alignment: .trailing)
            Picker(Copy.zh ? "帳戶" : "Account", selection: $accountId) {
                ForEach(book.accounts.filter { !$0.hidden }) { a in
                    Text(Copy.name(a.name, a.nameZh)).tag(a.id)
                }
            }
            if kind == "transfer" {
                Picker(Copy.zh ? "轉去" : "To", selection: $toAccountId) {
                    Text(Copy.zh ? "選擇" : "Choose").tag("")
                    ForEach(book.accounts.filter { !$0.hidden && $0.id != accountId }) { a in
                        Text(Copy.name(a.name, a.nameZh)).tag(a.id)
                    }
                }
            } else {
                Picker(Copy.zh ? "分類" : "Category", selection: $categoryId) {
                    Text(Copy.zh ? "無" : "None").tag("")
                    ForEach(book.categories.filter { $0.parentId.isEmpty && (kind == "income" ? $0.kind != "expense" : $0.kind != "income") }) { c in
                        Text(Copy.name(c.name, c.nameZh)).tag(c.id)
                    }
                }
            }
            DatePicker(Copy.zh ? "日期" : "Date", selection: $date, displayedComponents: .date)
            TextField(Copy.zh ? "備註" : "Note", text: $note)
        }
    }

    private var keypad: some View {
        let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "⌫"]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            ForEach(keys, id: \.self) { key in
                Button { tap(key) } label: {
                    Text(key).font(.title2.weight(.medium)).frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
    }

    private func tap(_ key: String) {
        if key == "⌫" {
            amount = amount.count <= 1 ? "0" : String(amount.dropLast())
            return
        }
        if key == "." {
            if !amount.contains(".") { amount += "." }
            return
        }
        amount = amount == "0" ? key : amount + key
    }

    private func save() {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        book.addTransaction(type: kind, amount: Double(amount) ?? 0, accountId: accountId, toAccountId: toAccountId, categoryId: categoryId, date: f.string(from: date), note: note)
        dismiss()
    }
}

enum ICloudPrompt {
    static func ask(from vc: UIViewController, force: Bool = false, then: @escaping (Bool) -> Void) {
        if !force, let choice = LedgerStore.accessChoice() {
            then(choice == "allow")
            return
        }
        let zh = Copy.zh
        let alert = UIAlertController(
            title: zh ? "「MoneyTracker」想取用 iCloud" : "“MoneyTracker” Would Like to Access iCloud",
            message: zh ? "帳本會備份到 iCloud Drive，方便喺呢部 iPhone 還原。" : "Your ledger is backed up to iCloud Drive so it can be restored on this iPhone.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: zh ? "不允許" : "Don’t Allow", style: .cancel) { _ in
            LedgerStore.setAccess(allowed: false)
            then(false)
        })
        alert.addAction(UIAlertAction(title: zh ? "允許" : "Allow", style: .default) { _ in
            LedgerStore.setAccess(allowed: true)
            then(true)
        })
        vc.present(alert, animated: true)
    }

    static func askSettings(from vc: UIViewController) {
        let zh = Copy.zh
        let alert = UIAlertController(
            title: zh ? "需要登入 iCloud" : "Sign in to iCloud",
            message: zh ? "請到「設定」登入 Apple ID，並打開 iCloud Drive。" : "Sign in with your Apple ID in Settings and turn on iCloud Drive.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: zh ? "取消" : "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: zh ? "開啟設定" : "Open Settings", style: .default) { _ in
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        })
        vc.present(alert, animated: true)
    }
}

func topController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let root = scenes.flatMap(\.windows).first { $0.isKeyWindow }?.rootViewController
    var top = root
    while let next = top?.presentedViewController { top = next }
    return top
}
