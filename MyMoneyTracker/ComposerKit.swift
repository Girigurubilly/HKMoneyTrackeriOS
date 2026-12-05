import SwiftUI

/// Shared transaction composer chrome matching live web `txn-composer.tsx`.
enum ComposerCopy {
    static var cancel: String { Copy.zh ? "取消" : "Cancel" }
    static var save: String { Copy.zh ? "儲存" : "Save" }
    static var edit: String { Copy.zh ? "編輯" : "Edit" }
    static var fee: String { Copy.zh ? "費用" : "Expense" } // web add menu; not 支出
    static var income: String { Copy.zh ? "收入" : "Income" }
    static var transfer: String { Copy.zh ? "轉帳" : "Transfer" }
    static var paid: String { Copy.zh ? "已付" : "Paid" }
    static var pickCategory: String { Copy.zh ? "選擇分類" : "Choose a category" }
    static var addRoot: String { Copy.zh ? "新增主分類" : "Add main category" }
    static var notePayee: String { Copy.zh ? "備註 / 收款人" : "Note / payee" }
    static var trip: String { Copy.zh ? "旅程" : "Trip" }
    static var housing: String { Copy.zh ? "房屋相關" : "Housing" }
    static var adhocLarge: String { Copy.zh ? "臨時大額" : "One-off" }
    static var mortgageSplit: String { Copy.zh ? "本金／利息" : "Principal / interest" }
    static var name: String { Copy.zh ? "名稱" : "Name" }
    static var amount: String { Copy.zh ? "金額" : "Amount" }
    static var account: String { Copy.zh ? "帳戶" : "Account" }
    static var expectedAccount: String { Copy.zh ? "預計帳戶" : "Expected account" }
    static var pickDate: String { Copy.zh ? "選擇日期" : "Pick a date" }
    static var addAdhocMonth: String { Copy.zh ? "新增本月一次性項目" : "Add one-off for this month" }
    static var addAdhocAny: String { Copy.zh ? "新增一次性項目" : "Add one-off" }
    static var budgetOnly: String { Copy.zh ? "只入預算" : "Budget hold only" }
    static var postNow: String { Copy.zh ? "今日入帳" : "Post today" }
    static var budgetOnlyHint: String { Copy.zh ? "只佔預算，唔會扣帳戶，直至你入帳。" : "Saves as a budget hold. No account is charged until you post it." }
    static var postNowHint: String { Copy.zh ? "今日即時建立一筆開支，並由你揀嘅帳戶扣走。" : "Posts an expense today from the account you pick." }
    static var frequency: String { Copy.zh ? "週期" : "Frequency" }
    static var chargedDay: String { Copy.zh ? "扣帳日" : "Charged day" }
    static var chargedMonth: String { Copy.zh ? "錨定月份" : "Anchor month" }
    static var monthly: String { Copy.zh ? "每月" : "Monthly" }
    static var quarterly: String { Copy.zh ? "每季" : "Quarterly" }
    static var yearly: String { Copy.zh ? "每年" : "Yearly" }
    static var weekly: String { Copy.zh ? "每週" : "Weekly" }
    static var living: String { Copy.zh ? "生活開支" : "Living cost" }
    static var delete: String { Copy.zh ? "刪除" : "Delete" }
    static var needAmount: String { Copy.zh ? "請輸入金額" : "Enter an amount" }
    static var needName: String { Copy.zh ? "請輸入名稱" : "Enter a name" }
}

struct ComposerHeaderBar: View {
    var title: String? = nil
    var center: AnyView? = nil
    var onCancel: () -> Void
    var onSave: (() -> Void)? = nil
    var trailing: AnyView? = nil

    var body: some View {
        HStack {
            Button(ComposerCopy.cancel, action: onCancel)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Ink.accent)
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
            Spacer(minLength: 0)
            Group {
                if let center { center }
                else if let title {
                    Text(title).font(.system(size: 17, weight: .heavy)).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if let onSave {
                Button(ComposerCopy.save, action: onSave)
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Ink.accent)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
            } else if let trailing {
                trailing.frame(minWidth: 44, minHeight: 44, alignment: .trailing)
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .background(Ink.background)
    }
}

struct ComposerTypeMenu: View {
    @Binding var kind: String

    private var label: String {
        switch kind {
        case "income": return ComposerCopy.income
        case "transfer": return ComposerCopy.transfer
        default: return ComposerCopy.fee
        }
    }

    var body: some View {
        // System Menu — avoids the old ZStack overlay that covered the category grid.
        Menu {
            Button(ComposerCopy.fee) { kind = "expense" }
            Button(ComposerCopy.income) { kind = "income" }
            Button(ComposerCopy.transfer) { kind = "transfer" }
        } label: {
            HStack(spacing: 4) {
                Text(label).font(.system(size: 17, weight: .semibold))
                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(Ink.foreground)
            .frame(height: 44)
        }
    }
}

struct ComposerShellView<Header: View, Body: View>: View {
    var header: Header
    var keypad: AnyView
    @ViewBuilder var content: () -> Body

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 0) { content() }
            }
            keypad
                .overlay(alignment: .top) { Ink.line.frame(height: 1) }
        }
        .background(Ink.background)
    }
}

struct ComposerTextLine: View {
    @Binding var text: String
    var placeholder: String
    var body: some View {
        TextField(placeholder, text: $text)
            .font(.system(size: 15))
            .padding(.horizontal, 16)
            .frame(height: 48)
            .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
    }
}

struct ComposerAccountLine: View {
    @EnvironmentObject private var book: Book
    var label: String
    @Binding var accountId: String
    var onPick: () -> Void
    var amount: String? = nil
    var currency: String = "HKD"
    var amountActive: Bool = false
    var onAmount: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onPick) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).font(.system(size: 11, weight: .medium)).foregroundStyle(Ink.muted)
                    HStack(spacing: 4) {
                        Text(accountTitle).font(.system(size: 15, weight: .medium)).foregroundStyle(Ink.foreground).lineLimit(1)
                        if let acc = book.accounts.first(where: { $0.id == accountId }) {
                            Text(Copy.money(acc.balance, acc.currency)).font(.system(size: 11)).foregroundStyle(Ink.muted).monospacedDigit()
                        }
                        Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Ink.faint)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(PressStyle())
            if let onAmount, let amount {
                Button(action: onAmount) {
                    Text(displayAmount(amount, currency))
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(amountActive ? Ink.accent : Ink.foreground)
                        .monospacedDigit()
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
        .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
    }

    private var accountTitle: String {
        book.accounts.first { $0.id == accountId }.map { Copy.name($0.name, $0.nameZh) }
            ?? (Copy.zh ? "選擇帳戶" : "Choose account")
    }
}

struct ComposerCategoryAmountRow: View {
    @EnvironmentObject private var book: Book
    var categoryId: String
    var placeholder: String = ComposerCopy.pickCategory
    @Binding var amount: String
    var currency: String
    var active: Bool = true
    var onCategory: () -> Void
    var onAmount: () -> Void = {}

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onCategory) {
                HStack(spacing: 10) {
                    if let cat = book.categories.first(where: { $0.id == categoryId }) {
                        ZStack {
                            Circle().fill(Ink.elevated).frame(width: 32, height: 32)
                            Image(systemName: CategoryGrid.symbol(for: cat, icon: book.categoryIcon(cat.id)))
                                .font(.system(size: 14))
                        }
                        Text(categoryPath(cat)).font(.system(size: 15)).foregroundStyle(Ink.foreground).lineLimit(1)
                    } else {
                        Text(placeholder).font(.system(size: 15)).foregroundStyle(Ink.muted)
                    }
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(PressStyle())
            Button(action: onAmount) {
                Text(displayAmount(amount, currency))
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(active ? Ink.accent : Ink.foreground)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 56)
        .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
    }

    private func categoryPath(_ cat: Cat) -> String {
        if let parent = book.categories.first(where: { $0.id == cat.parentId }), !parent.id.isEmpty {
            return "\(Copy.name(parent.name, parent.nameZh)) · \(Copy.name(cat.name, cat.nameZh))"
        }
        return Copy.name(cat.name, cat.nameZh)
    }
}

struct ComposerAmountOnlyRow: View {
    @Binding var amount: String
    var currency: String
    var active: Bool = true
    var placeholder: String = ComposerCopy.amount
    var body: some View {
        HStack {
            Text(amount.isEmpty || amount == "0" ? placeholder : "")
                .foregroundStyle(Ink.muted)
            Spacer()
            Text(displayAmount(amount, currency))
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(active ? Ink.accent : Ink.foreground)
                .monospacedDigit()
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
        .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
    }
}

struct ComposerWhenRow: View {
    @Binding var day: String
    @Binding var time: String
    @State private var open = false
    var body: some View {
        VStack(spacing: 0) {
            Button { open.toggle() } label: {
                Text(stamp)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Ink.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)
            }
            .buttonStyle(PressStyle())
            if open {
                DatePicker("", selection: binding, displayedComponents: [.date, .hourAndMinute])
                    .labelsHidden()
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
            }
        }
        .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
    }
    private var stamp: String {
        let parts = day.split(separator: "-").map(String.init)
        guard parts.count == 3 else { return day.isEmpty ? ComposerCopy.pickDate : day }
        return "\(parts[2])/\(parts[1])/\(parts[0]) \(time)"
    }
    private var binding: Binding<Date> {
        Binding(
            get: {
                let f = DateFormatter()
                f.locale = Locale(identifier: "en_US_POSIX")
                f.dateFormat = "yyyy-MM-dd HH:mm"
                return f.date(from: "\(day) \(time.isEmpty ? clockNow() : time)") ?? Date()
            },
            set: { date in
                day = TodayPage.dayKey(date)
                let f = DateFormatter()
                f.locale = Locale(identifier: "en_US_POSIX")
                f.dateFormat = "HH:mm"
                time = f.string(from: date)
            }
        )
    }
}

struct ComposerDatePaidRow: View {
    @Binding var day: String
    @Binding var time: String
    @Binding var paid: Bool
    var showTime: Bool = true
    @State private var openPicker = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    if showTime { openPicker.toggle() }
                } label: {
                    Text(stamp)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Ink.accent)
                }
                Spacer()
                Button {
                    paid.toggle()
                    if !paid, showTime { openPicker = true }
                } label: {
                    HStack(spacing: 6) {
                        Text(ComposerCopy.paid).font(.system(size: 15, weight: .medium))
                        ZStack {
                            Circle().stroke(Ink.accent, lineWidth: 2).frame(width: 22, height: 22).opacity(paid ? 1 : 0.4)
                            if paid {
                                Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(Ink.accent)
                            }
                        }
                    }
                    .foregroundStyle(Ink.accent)
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            if openPicker, showTime {
                DatePicker("", selection: dateBinding, displayedComponents: [.date, .hourAndMinute])
                    .labelsHidden()
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
            }
        }
        .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
    }

    private var stamp: String {
        let parts = day.split(separator: "-").map(String.init)
        guard parts.count == 3 else { return day.isEmpty ? ComposerCopy.pickDate : day }
        let d = "\(parts[2])/\(parts[1])/\(parts[0])"
        if !showTime || time.isEmpty { return d }
        return "\(d) \(time)"
    }

    private var dateBinding: Binding<Date> {
        Binding(
            get: {
                let f = DateFormatter()
                f.locale = Locale(identifier: "en_US_POSIX")
                f.dateFormat = "yyyy-MM-dd HH:mm"
                return f.date(from: "\(day) \(time.isEmpty ? clockNow() : time)") ?? Date()
            },
            set: { date in
                day = TodayPage.dayKey(date)
                let f = DateFormatter()
                f.locale = Locale(identifier: "en_US_POSIX")
                f.dateFormat = "HH:mm"
                time = f.string(from: date)
            }
        )
    }
}

struct ComposerExtraBar: View {
    var noteOn: Bool = false
    var tripOn: Bool = false
    var housingOn: Bool = false
    var splitOn: Bool = false
    var adhocOn: Bool = false
    var showTrip: Bool = true
    var showHousing: Bool = true
    var showSplit: Bool = false
    var showAdhoc: Bool = true
    var onNote: () -> Void
    var onTrip: () -> Void = {}
    var onHousing: () -> Void = {}
    var onSplit: () -> Void = {}
    var onAdhoc: () -> Void = {}

    var body: some View {
        HStack(spacing: 0) {
            icon("bubble.left", ComposerCopy.notePayee, noteOn, onNote)
            if showTrip { icon("airplane", ComposerCopy.trip, tripOn, onTrip) }
            if showHousing { icon("house", ComposerCopy.housing, housingOn, onHousing) }
            if showSplit { icon("building.columns", ComposerCopy.mortgageSplit, splitOn, onSplit) }
            if showAdhoc { icon("sparkles", ComposerCopy.adhocLarge, adhocOn, onAdhoc) }
        }
        .padding(.vertical, 10)
        .background(Ink.elevated.opacity(0.65))
    }

    private func icon(_ system: String, _ title: String, _ on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: system)
                    .font(.system(size: 18))
                    .foregroundStyle(on ? Ink.accent : Ink.muted)
                Text(title)
                    .font(.system(size: 10))
                    .foregroundStyle(on ? Ink.accent : Ink.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PressStyle())
    }
}

struct ComposerSelectLine: View {
    var label: String
    var valueLabel: String
    var onTap: () -> Void
    var body: some View {
        Button(action: onTap) {
            HStack {
                Text(label).foregroundStyle(Ink.muted)
                Spacer()
                Text(valueLabel).foregroundStyle(Ink.foreground)
                Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Ink.faint)
            }
            .font(.system(size: 15))
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
        }
        .buttonStyle(PressStyle())
        .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
    }
}

/// Full-page category grid (web CategoryPicker first step).
struct CategoryPickPage: View {
    @EnvironmentObject private var book: Book
    var kind: String // expense | income
    @Binding var selectedId: String
    var txKind: Binding<String>? = nil
    var onCancel: () -> Void
    var onPicked: (Cat) -> Void
    var showEdit: Bool = true
    @State private var parentId = ""
    @State private var editing = false
    @State private var addingRoot = false
    @State private var newName = ""

    var body: some View {
        let _ = book.localeTick
        VStack(spacing: 0) {
            ComposerHeaderBar(
                center: txKind.map { AnyView(ComposerTypeMenu(kind: $0)) },
                onCancel: {
                    if !parentId.isEmpty { parentId = "" } else { onCancel() }
                },
                trailing: showEdit ? AnyView(
                    Button(editing ? (Copy.zh ? "完成" : "Done") : ComposerCopy.edit) { editing.toggle() }
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Ink.accent)
                ) : nil
            )
            if !parentId.isEmpty {
                Button {
                    parentId = ""
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text(book.categories.first { $0.id == parentId }.map { Copy.name($0.name, $0.nameZh) } ?? "")
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Ink.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                }
                .buttonStyle(PressStyle())
            }
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 20) {
                    ForEach(tiles) { cat in
                        Button {
                            if editing { return }
                            tap(cat)
                        } label: {
                            VStack(spacing: 8) {
                                ZStack {
                                    Circle()
                                        .stroke(Ink.line, lineWidth: 1)
                                        .background(Circle().fill(Ink.elevated))
                                        .frame(width: 64, height: 64)
                                    Image(systemName: CategoryGrid.symbol(for: cat, icon: book.categoryIcon(cat.id)))
                                        .font(.system(size: 22))
                                        .foregroundStyle(Ink.foreground)
                                }
                                Text(Copy.name(cat.name, cat.nameZh))
                                    .font(.system(size: 12))
                                    .foregroundStyle(Ink.foreground)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                                    .frame(height: 32)
                            }
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            if parentId.isEmpty {
                Button {
                    addingRoot = true
                } label: {
                    Text(ComposerCopy.addRoot)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Ink.foreground)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Ink.elevated)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(PressStyle())
                .padding(16)
            }
        }
        .background(Ink.background)
        .sheet(isPresented: $addingRoot) {
            ComposerEditorPage(
                title: ComposerCopy.addRoot,
                onCancel: { addingRoot = false; newName = "" },
                onSave: {
                    let name = newName.trimmingCharacters(in: .whitespaces)
                    guard !name.isEmpty else { return }
                    book.saveCategory(id: nil, name: name, kind: kind, parentId: "", icon: "")
                    newName = ""
                    addingRoot = false
                }
            ) {
                ComposerLabeledRow(label: Copy.zh ? "分類名稱" : "Category name") {
                    TextField("", text: $newName)
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(Ink.accent)
                }
            }
        }
    }

    private var tiles: [Cat] {
        let pool = book.categories.filter { $0.kind == kind }
        if parentId.isEmpty {
            return pool.filter { $0.parentId.isEmpty }.sorted { $0.sortOrder < $1.sortOrder }
        }
        return pool.filter { $0.parentId == parentId }.sorted { $0.sortOrder < $1.sortOrder }
    }

    private func tap(_ cat: Cat) {
        let kids = book.categories.filter { $0.parentId == cat.id && $0.kind == kind }
        if parentId.isEmpty, !kids.isEmpty {
            parentId = cat.id
            return
        }
        selectedId = cat.id
        onPicked(cat)
    }
}

func displayAmount(_ raw: String, _ currency: String) -> String {
    let cleaned = raw.trimmingCharacters(in: .whitespaces)
    if cleaned.isEmpty || cleaned == "0" { return "0" }
    if cleaned.contains(where: { "+-*/×÷−".contains($0) }) { return cleaned }
    if let n = Double(cleaned.replacingOccurrences(of: ",", with: "")) {
        if currency == "MILES" { return String(Int(n.rounded())) }
        if n == n.rounded() { return String(Int(n)) }
        return String(format: "%g", n)
    }
    return cleaned
}

func clockNow() -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "HH:mm"
    return f.string(from: Date())
}

func moneyAccounts(_ book: Book, kid: Bool = false) -> [Account] {
    book.accounts.filter { acc in
        guard !acc.hidden else { return false }
        if acc.type == "miles" || acc.currency == "MILES" { return false }
        if kid {
            return ["cash", "current", "savings", "credit", "foreign"].contains(acc.type) || acc.group == "cash" || acc.group == "credit"
        }
        return true
    }
}


/// One selectable row in a composer choice sheet (web AccountPicker / option lists).
struct ComposerChoiceItem: Identifiable, Equatable {
    var id: String
    var title: String
    var detail: String? = nil
}

struct ComposerChoiceGroup: Identifiable, Equatable {
    var id: String
    var title: String
    var items: [ComposerChoiceItem]
}

/// Full-page chooser matching web `AccountPicker` — not a stock SwiftUI List.
struct ComposerChoiceSheet: View {
    var title: String
    var selectedId: String
    var groups: [ComposerChoiceGroup]
    var onCancel: () -> Void
    var onSelect: (String) -> Void

    init(title: String, selectedId: String, groups: [ComposerChoiceGroup], onCancel: @escaping () -> Void, onSelect: @escaping (String) -> Void) {
        self.title = title
        self.selectedId = selectedId
        self.groups = groups
        self.onCancel = onCancel
        self.onSelect = onSelect
    }

    init(title: String, selectedId: String, items: [ComposerChoiceItem], onCancel: @escaping () -> Void, onSelect: @escaping (String) -> Void) {
        self.title = title
        self.selectedId = selectedId
        self.groups = [ComposerChoiceGroup(id: "all", title: "", items: items)]
        self.onCancel = onCancel
        self.onSelect = onSelect
    }

    var body: some View {
        VStack(spacing: 0) {
            ComposerHeaderBar(title: title, onCancel: onCancel)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(groups) { group in
                        if !group.title.isEmpty {
                            Text(group.title)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Ink.muted)
                                .padding(.horizontal, 20)
                                .padding(.top, 16)
                                .padding(.bottom, 4)
                        }
                        ForEach(group.items) { item in
                            Button {
                                onSelect(item.id)
                            } label: {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.title)
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundStyle(Ink.foreground)
                                            .lineLimit(1)
                                        if let detail = item.detail, !detail.isEmpty {
                                            Text(detail)
                                                .font(.system(size: 12))
                                                .foregroundStyle(Ink.muted)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer(minLength: 8)
                                    if item.id == selectedId {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(Ink.accent)
                                    }
                                }
                                .padding(.horizontal, 20)
                                .frame(minHeight: 48)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PressStyle())
                            Ink.line.frame(height: 1).padding(.leading, 20)
                        }
                    }
                }
                .padding(.bottom, 32)
            }
        }
        .background(Ink.background.ignoresSafeArea())
    }
}

/// Label + trailing control row used in composer-style editors (web border-b rows).
struct ComposerLabeledRow<Trailing: View>: View {
    var label: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(label)
                .font(.system(size: 15))
                .foregroundStyle(Ink.muted)
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 48)
        .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
    }
}

struct ComposerEditorPage<Content: View>: View {
    var title: String
    var onCancel: () -> Void
    var onSave: (() -> Void)?
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            ComposerHeaderBar(title: title, onCancel: onCancel, onSave: onSave)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    content()
                }
                .padding(.bottom, 32)
            }
        }
        .background(Ink.background.ignoresSafeArea())
    }
}

extension ComposerChoiceSheet {
    /// Money accounts grouped like web AccountPicker (loyalty/miles omitted).
    static func accountGroups(from book: Book, includeHidden: Bool = false) -> [ComposerChoiceGroup] {
        let accounts = book.accounts.filter {
            (includeHidden || !$0.hidden)
                && $0.type != "miles"
                && $0.currency != "MILES"
        }
        var out: [ComposerChoiceGroup] = []
        for group in Copy.groups where group != "loyalty" {
            let rows = accounts.filter { Copy.groupFor($0.type) == group }.sorted { $0.sortOrder < $1.sortOrder }
            guard !rows.isEmpty else { continue }
            out.append(ComposerChoiceGroup(
                id: group,
                title: Copy.groupTitle(group),
                items: rows.map {
                    ComposerChoiceItem(
                        id: $0.id,
                        title: Copy.name($0.name, $0.nameZh),
                        detail: $0.currency == "HKD" ? nil : $0.currency
                    )
                }
            ))
        }
        return out
    }
}
