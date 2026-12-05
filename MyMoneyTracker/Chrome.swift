import SwiftUI

struct PageTitle: View {
    var title: String
    var trailing: AnyView? = nil
    var body: some View {
        HStack(alignment: .lastTextBaseline) {
            Text(title).font(.system(size: 34, weight: .bold)).foregroundStyle(Ink.foreground).lineLimit(1)
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .background(Ink.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, 16)
    }
}

struct Hairline: View { var body: some View { Ink.line.frame(height: 1).padding(.leading, 16) } }

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.8 : 1)
    }
}

enum PadTone { case num, op, fn }

struct AmountKeypad: View {
    @Binding var value: String
    var currency: String
    var onCurrencyTap: () -> Void
    var short: Bool
    private let keys: [[(String, PadTone, Int)]] = [
        [("+", .op, 1), ("1", .num, 1), ("2", .num, 1), ("3", .num, 1), ("CCY", .fn, 1)],
        [("−", .op, 1), ("4", .num, 1), ("5", .num, 1), ("6", .num, 1), ("±", .fn, 1)],
        [("×", .op, 1), ("7", .num, 1), ("8", .num, 1), ("9", .num, 1), ("=", .fn, 1)],
        [("÷", .op, 1), (".", .num, 1), ("0", .num, 2), ("⌫", .fn, 1)],
    ]
    var body: some View {
        Grid(horizontalSpacing: short ? 4 : 6, verticalSpacing: short ? 4 : 6) {
            ForEach(0..<keys.count, id: \.self) { row in
                GridRow {
                    ForEach(0..<keys[row].count, id: \.self) { col in
                        let item = keys[row][col]
                        cell(item.0, item.1).gridCellColumns(item.2)
                    }
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, short ? 4 : 8)
        .padding(.bottom, short ? 4 : 8)
        .background(Ink.background)
    }

    @ViewBuilder
    private func cell(_ title: String, _ tone: PadTone) -> some View {
        if title == "CCY" {
            Button(action: onCurrencyTap) { keyFace(currency, .fn) }.buttonStyle(PressStyle())
        } else {
            Button { value = PadMath.apply(value, title) } label: { keyFace(title, tone) }
                .buttonStyle(PressStyle())
        }
    }

    private func keyFace(_ title: String, _ tone: PadTone) -> some View {
        Text(title)
            .font(.system(size: tone == .fn ? (short ? 15 : 16) : (short ? 18 : 20), weight: .medium))
            .monospacedDigit()
            .foregroundStyle(tone == .op ? Color.white : tone == .fn ? Ink.muted : Ink.foreground)
            .frame(maxWidth: .infinity)
            .frame(height: short ? 40 : 56)
            .background(tone == .op ? Ink.watch : Ink.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

struct Ring: View {
    var paid: Double
    var extra: Double = 0
    var size: CGFloat = 40
    var stroke: CGFloat = 3
    var tone: Color = Ink.income
    var body: some View {
        ZStack {
            Circle().stroke(Ink.ring, lineWidth: stroke)
            Circle()
                .trim(from: 0, to: min(1, max(0, paid)))
                .stroke(tone, style: StrokeStyle(lineWidth: stroke, lineCap: paid > 0.005 ? .round : .butt))
                .rotationEffect(.degrees(-90))
            if extra > 0.005 {
                Circle()
                    .trim(from: min(1, paid), to: min(1, paid + extra))
                    .stroke(Ink.watch, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .frame(width: size, height: size)
    }
}

struct Track: View {
    var value: Double
    var tint: Color = Ink.accent
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Ink.ring)
                Capsule().fill(tint).frame(width: max(0, geo.size.width * min(1, max(0, value))))
            }
        }
        .frame(height: 6)
    }
}

struct MonthCalendar: View {
    var month: String
    var selected: String
    var marks: Set<String>
    var onPick: (String) -> Void
    var body: some View {
        let cells = Self.cells(month)
        VStack(spacing: 2) {
            HStack {
                ForEach(Self.weekdays, id: \.self) { day in
                    Text(day).font(.system(size: 12)).foregroundStyle(Ink.muted).frame(maxWidth: .infinity)
                }
            }
            let rows = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<min($0 + 7, cells.count)]) }
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 0) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                        if let iso = cell.iso, let day = cell.day {
                            Button { onPick(iso) } label: {
                                VStack(spacing: 2) {
                                    Text("\(day)")
                                        .font(.system(size: 15, weight: iso == selected || iso == Self.today ? .semibold : .regular))
                                    Circle()
                                        .fill(marks.contains(iso) ? (iso == selected ? Color.white : Ink.accent) : Color.clear)
                                        .frame(width: 5, height: 5)
                                }
                                .foregroundStyle(iso == selected ? Color.white : iso == Self.today ? Ink.accent : Ink.foreground)
                                .frame(width: 40, height: 44)
                                .background(iso == selected ? Ink.accent : Color.clear)
                                .clipShape(Circle())
                            }
                            .buttonStyle(PressStyle())
                            .frame(maxWidth: .infinity)
                        } else {
                            Color.clear.frame(height: 44).frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
    }
    private static var today: String { TodayPage.dayKey(Date()) }
    private static var weekdays: [String] { Copy.zh ? ["日", "一", "二", "三", "四", "五", "六"] : ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"] }
    private static func cells(_ month: String) -> [(iso: String?, day: Int?)] {
        let parts = month.split(separator: "-")
        guard parts.count == 2, let y = Int(parts[0]), let m = Int(parts[1]) else { return [] }
        let cal = Calendar.current
        var comps = DateComponents()
        comps.year = y
        comps.month = m
        comps.day = 1
        guard let first = cal.date(from: comps) else { return [] }
        let pad = cal.component(.weekday, from: first) - 1
        let last = cal.range(of: .day, in: .month, for: first)?.count ?? 30
        var out: [(String?, Int?)] = Array(repeating: (nil, nil), count: pad)
        for day in 1...last { out.append((String(format: "%04d-%02d-%02d", y, m, day), day)) }
        while out.count % 7 != 0 { out.append((nil, nil)) }
        return out
    }
}

struct ChoiceList: View {
    var title: String
    var options: [(String, String)]
    var selected: String
    var onPick: (String) -> Void
    var onClose: () -> Void
    var body: some View {
        ZStack {
            Color.black.opacity(0.32).ignoresSafeArea().onTapGesture(perform: onClose)
            VStack(spacing: 0) {
                HStack {
                    Text(title).font(.system(size: 17, weight: .semibold)).foregroundStyle(Ink.foreground)
                    Spacer()
                    Button(Copy.zh ? "關閉" : "Close", action: onClose).foregroundStyle(Ink.accent)
                }
                .padding(16)
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                            Button { onPick(option.0) } label: {
                                HStack {
                                    Text(option.1).foregroundStyle(Ink.foreground)
                                    Spacer()
                                    if option.0 == selected { Image(systemName: "checkmark").foregroundStyle(Ink.accent) }
                                }
                                .padding(.horizontal, 16)
                                .frame(minHeight: 48)
                            }
                            .buttonStyle(PressStyle())
                            Hairline()
                        }
                    }
                }
            }
            .frame(maxHeight: 420)
            .background(Ink.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(16)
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
    @State private var day = TodayPage.dayKey(Date())
    @State private var picking: String? = nil
    @State private var showDate = false
    @State private var extra = ""
    @State private var tripId = ""
    @State private var adhoc = false
    @State private var paid = true
    @State private var principal = ""
    @State private var interest = ""
    @State private var doSplit = false
    @State private var seeded = false

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 640 && geo.size.height >= 520
            let short = geo.size.height < 700
            ZStack {
                VStack(spacing: 0) {
                    header
                    if wide {
                        HStack(spacing: 0) {
                            ScrollView { form.padding(.vertical, 8) }
                            pad(short)
                                .frame(width: min(384, max(256, geo.size.width * 0.38)))
                                .frame(maxHeight: .infinity, alignment: .bottom)
                                .overlay(alignment: .leading) { Ink.line.frame(width: 1) }
                        }
                    } else {
                        ScrollView { form.padding(.top, 8) }
                        pad(short).overlay(alignment: .top) { Ink.line.frame(height: 1) }
                    }
                }
                .background(Ink.background)
                if picking == "category" {
                    categoryPage
                } else if let picking { chooser(picking) }
            }
        }
        .onAppear {
            if !seeded, let draft = book.pendingAdd {
                seeded = true
                kind = draft.type
                if !draft.amount.isEmpty { amount = draft.amount }
                if !draft.note.isEmpty { note = draft.note }
                if !draft.accountId.isEmpty { accountId = draft.accountId }
                if !draft.date.isEmpty { day = draft.date }
                paid = !draft.planned
                book.pendingAdd = nil
            }
            if accountId.isEmpty {
                if kind == "miles" {
                    accountId = book.accounts.first { !$0.hidden && ($0.type == "miles" || $0.currency == "MILES") }?.id ?? ""
                } else {
                    accountId = book.accounts.first { !$0.hidden && $0.type != "miles" && $0.currency != "MILES" }?.id
                        ?? book.accounts.first { !$0.hidden }?.id ?? ""
                }
            }
        }
    }

    private func pad(_ short: Bool) -> some View {
        AmountKeypad(value: $amount, currency: currency, onCurrencyTap: { picking = "currency" }, short: short)
    }

    private var header: some View {
        HStack {
            Button(Copy.zh ? "取消" : "Cancel") { dismiss() }.foregroundStyle(Ink.accent)
            Spacer()
            Menu {
                Button(Copy.zh ? "支出" : "Expense") { kind = "expense"; doSplit = false }
                Button(Copy.zh ? "收入" : "Income") { kind = "income"; doSplit = false }
                Button(Copy.zh ? "轉帳" : "Transfer") { kind = "transfer"; doSplit = false }
                Button(Copy.zh ? "里程" : "Miles") { kind = "miles"; doSplit = false }
            } label: {
                HStack(spacing: 4) {
                    Text(kindTitle).font(.system(size: 17, weight: .semibold))
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(Ink.foreground)
            }
            Spacer()
            Button(Copy.zh ? "儲存" : "Save") { save() }.disabled(!canSave).foregroundStyle(canSave ? Ink.accent : Ink.faint)
        }
        .font(.system(size: 17))
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Ink.elevated)
    }

    private var kindTitle: String {
        if kind == "income" { return Copy.zh ? "收入" : "Income" }
        if kind == "transfer" { return Copy.zh ? "轉帳" : "Transfer" }
        if kind == "miles" { return Copy.zh ? "里程" : "Miles" }
        return Copy.zh ? "支出" : "Expense"
    }
    private var canSave: Bool {
        if doSplit { return (PadMath.resolve(principal) > 0 || PadMath.resolve(interest) > 0) && !accountId.isEmpty }
        return PadMath.resolve(amount) > 0 && !accountId.isEmpty && (kind != "transfer" || !toAccountId.isEmpty)
    }
    private var currency: String { book.accounts.first { $0.id == accountId }?.currency ?? "HKD" }

    private var form: some View {
        VStack(alignment: .trailing, spacing: 12) {
            if doSplit {
                HStack {
                    VStack(alignment: .trailing) {
                        Text(Copy.zh ? "本金" : "Principal").font(.system(size: 12)).foregroundStyle(Ink.muted)
                        TextField("0", text: $principal).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    }
                    VStack(alignment: .trailing) {
                        Text(Copy.zh ? "利息" : "Interest").font(.system(size: 12)).foregroundStyle(Ink.muted)
                        TextField("0", text: $interest).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    }
                }
                .padding(.horizontal, 20)
            } else {
                Text(Copy.money(PadMath.resolve(amount), kind == "miles" ? "MILES" : currency))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(amount == "0" ? Ink.faint : Ink.foreground)
                    .padding(.horizontal, 20)
            }
            if !paid {
                Text(Copy.zh ? "已排程：確認後先入帳。" : "Planned: will not post until you mark it posted.")
                    .font(.system(size: 12)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
            }
            Card {
                line(Copy.zh ? "帳戶" : "Account", accountName(accountId)) { picking = "account" }
                if kind == "transfer" {
                    Hairline()
                    line(Copy.zh ? "轉去" : "To", accountName(toAccountId)) { picking = "to" }
                } else {
                    Hairline()
                    Button { picking = "category" } label: {
                        HStack(spacing: 10) {
                            if let cat = book.categories.first(where: { $0.id == categoryId }) {
                                ZStack {
                                    Circle().fill(Color(red: 1, green: 0.925, blue: 0.925))
                                    Image(systemName: CategoryGrid.symbol(for: cat, icon: book.categoryIcon(cat.id)))
                                        .foregroundStyle(Ink.expense)
                                }
                                .frame(width: 32, height: 32)
                            }
                            Text(categoryId.isEmpty ? (Copy.zh ? "分類" : "Category") : categoryName)
                                .foregroundStyle(categoryId.isEmpty ? Ink.faint : Ink.foreground)
                            Spacer()
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.faint)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 48)
                    }
                    .buttonStyle(PressStyle())
                }
                Hairline()
                Button { showDate.toggle() } label: {
                    HStack {
                        Text(Copy.zh ? "日期" : "Date").foregroundStyle(Ink.foreground)
                        Spacer()
                        Text(day).foregroundStyle(Ink.accent).monospacedDigit()
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)
                }
                .buttonStyle(PressStyle())
                if showDate {
                    MonthCalendar(month: String(day.prefix(7)), selected: day, marks: [], onPick: { picked in
                        day = picked
                        if tripId.isEmpty { tripId = book.trips.first { $0.start <= picked && picked <= $0.end }?.id ?? "" }
                    })
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)
                }
            }
            if kind != "miles" || !note.isEmpty || extra == "note" || !paid || doSplit {
                extraBar
            }
            if extra == "note" {
                TextField(Copy.zh ? "備註" : "Note", text: $note)
                    .padding(16)
                    .background(Ink.elevated)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.horizontal, 16)
            }
            if extra == "trip" {
                Menu {
                    Button(Copy.zh ? "不連結" : "No trip") { tripId = "" }
                    ForEach(book.trips) { trip in
                        Button(Copy.name(trip.name, trip.nameZh)) { tripId = trip.id }
                    }
                } label: {
                    HStack {
                        Text(Copy.zh ? "旅程" : "Trip")
                        Spacer()
                        Text(book.trips.first { $0.id == tripId }.map { Copy.name($0.name, $0.nameZh) } ?? (Copy.zh ? "選擇" : "Choose")).foregroundStyle(Ink.accent)
                    }
                    .padding(16)
                    .background(Ink.elevated)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .padding(.horizontal, 16)
            }
            if adhoc {
                Text(Copy.zh ? "呢筆會計入一次性開支。" : "This will be marked as a one-off.")
                    .font(.system(size: 12))
                    .foregroundStyle(Ink.muted)
                    .padding(.horizontal, 20)
            }
        }
    }

    private var extraBar: some View {
        HStack {
            extraButton("text.bubble", Copy.zh ? "備註" : "Note", extra == "note" || !note.isEmpty) { extra = extra == "note" ? "" : "note" }
            extraButton(paid ? "checkmark.circle" : "clock", paid ? (Copy.zh ? "已入帳" : "Posted") : (Copy.zh ? "已排程" : "Planned"), !paid) { paid.toggle() }
            if kind == "expense" || kind == "transfer" {
                extraButton("house", Copy.zh ? "按揭拆分" : "Mortgage split", doSplit) {
                    doSplit.toggle()
                    if doSplit, principal.isEmpty, interest.isEmpty, amount != "0" { principal = amount }
                }
            }
            if kind == "expense" {
                extraButton("airplane", book.trips.first { $0.id == tripId }.map { Copy.name($0.name, $0.nameZh) } ?? (Copy.zh ? "旅程" : "Trip"), !tripId.isEmpty || extra == "trip") { extra = extra == "trip" ? "" : "trip" }
                extraButton("sparkles", Copy.zh ? "一次性" : "One-off", adhoc) { adhoc.toggle() }
            }
        }
        .padding(.vertical, 8)
    }
    private func extraButton(_ icon: String, _ title: String, _ on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 18))
                Text(title).font(.system(size: 11)).lineLimit(1)
            }
            .foregroundStyle(on ? Ink.accent : Ink.muted)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
        }
        .buttonStyle(PressStyle())
    }
    private var categoryPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button(Copy.zh ? "完成" : "Done") { picking = nil }
                    .foregroundStyle(Ink.accent)
                    .frame(width: 64, alignment: .leading)
                Spacer()
                Text(Copy.zh ? "分類" : "Category").font(.system(size: 17, weight: .semibold))
                Spacer()
                Color.clear.frame(width: 64)
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(Ink.elevated)
            Hairline()
            ScrollView {
                CategoryGrid(kind: kind == "income" ? "income" : "expense", selected: $categoryId)
                    .padding(.horizontal, 12)
                    .padding(.top, 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Ink.background)
        .onChange(of: categoryId) { _ in picking = nil }
    }

    private func line(_ title: String, _ value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(Ink.foreground)
                Spacer()
                Text(value).foregroundStyle(value == (Copy.zh ? "選擇" : "Choose") ? Ink.faint : Ink.accent)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.faint)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
        }
        .buttonStyle(PressStyle())
    }

    private func chooser(_ which: String) -> some View {
        let title: String
        let options: [(String, String)]
        let selected: String
        switch which {
        case "to":
            title = Copy.zh ? "轉去" : "To"
            options = book.accounts.filter { !$0.hidden && $0.id != accountId }.map { ($0.id, Copy.name($0.name, $0.nameZh)) }
            selected = toAccountId
        case "category":
            title = Copy.zh ? "分類" : "Category"
            options = [( "", Copy.zh ? "無" : "None" )] + cats.map { ($0.id, Copy.name($0.name, $0.nameZh)) }
            selected = categoryId
        case "currency":
            title = Copy.zh ? "貨幣" : "Currency"
            options = Self.codes.map { ($0, $0) }
            selected = currency
        default:
            title = Copy.zh ? "帳戶" : "Account"
            options = book.accounts.filter { !$0.hidden }.map { ($0.id, Copy.name($0.name, $0.nameZh)) }
            selected = accountId
        }
        return ChoiceList(title: title, options: options, selected: selected, onPick: { id in
            if which == "to" { toAccountId = id }
            else if which == "category" { categoryId = id }
            else if which == "currency" { /* display only; amount uses the account currency */ }
            else { accountId = id }
            picking = nil
        }, onClose: { picking = nil })
    }

    private func accountName(_ id: String) -> String {
        guard let account = book.accounts.first(where: { $0.id == id }) else { return Copy.zh ? "選擇" : "Choose" }
        return Copy.name(account.name, account.nameZh)
    }
    private var categoryName: String {
        guard let cat = book.categories.first(where: { $0.id == categoryId }) else { return Copy.zh ? "選擇" : "Choose" }
        return Copy.name(cat.name, cat.nameZh)
    }
    private var cats: [Cat] {
        let all = book.categories.filter { $0.parentId.isEmpty }
        let filtered = all.filter { kind == "income" ? $0.kind != "expense" : $0.kind != "income" }
        return filtered.isEmpty ? all : filtered
    }
    private func save() {
        if doSplit {
            let pCat = book.categories.first { Copy.name($0.name, $0.nameZh).localizedCaseInsensitiveContains("principal") || $0.nameZh.contains("本金") || $0.id.contains("principal") }?.id ?? categoryId
            let iCat = book.categories.first { Copy.name($0.name, $0.nameZh).localizedCaseInsensitiveContains("interest") || $0.nameZh.contains("利息") || $0.id.contains("interest") }?.id ?? categoryId
            let dest = toAccountId.isEmpty ? (book.accounts.first { $0.type == "mortgage" || $0.type == "loan" }?.id ?? "") : toAccountId
            book.addMortgageSplit(principal: PadMath.resolve(principal), interest: PadMath.resolve(interest), accountId: accountId, toAccountId: dest, date: day, note: note, principalCategoryId: pCat, interestCategoryId: iCat)
        } else {
            let ccy = kind == "miles" ? "MILES" : nil
            let acc = kind == "miles" && accountId.isEmpty
                ? (book.accounts.first { $0.type == "miles" || $0.currency == "MILES" }?.id ?? accountId)
                : accountId
            book.addTransaction(type: kind, amount: PadMath.resolve(amount), accountId: acc, toAccountId: toAccountId, categoryId: categoryId, date: day, note: note, tripId: resolvedTrip, adhoc: adhoc, planned: !paid, currency: ccy)
        }
        dismiss()
    }
    private var resolvedTrip: String {
        if !tripId.isEmpty { return tripId }
        guard kind == "expense" else { return "" }
        return book.trips.first { $0.start <= day && day <= $0.end }?.id ?? ""
    }
    private static let codes = ["HKD", "USD", "CNY", "JPY", "EUR", "GBP", "TWD", "SGD", "AUD", "CAD"]
}

struct CategoryGrid: View {
    @EnvironmentObject private var book: Book
    var kind: String
    @Binding var selected: String
    @State private var parentId = ""
    var body: some View {
        let _ = book.localeTick
        VStack(alignment: .leading, spacing: 8) {
            if !parentId.isEmpty {
                Button { parentId = "" } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left")
                        Text(book.categories.first { $0.id == parentId }.map { Copy.name($0.name, $0.nameZh) } ?? "")
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Ink.accent)
                }
                .buttonStyle(PressStyle())
                .padding(.horizontal, 8)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 18) {
                ForEach(shown) { cat in
                    Button { tap(cat) } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                Circle().fill(selected == cat.id ? Color(red: 1, green: 0.925, blue: 0.925) : Ink.elevated)
                                    .frame(width: 52, height: 52)
                                Image(systemName: Self.symbol(for: cat, icon: book.categoryIcon(cat.id)))
                                    .font(.system(size: 20))
                                    .foregroundStyle(selected == cat.id ? Ink.expense : Ink.foreground)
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
        }
    }
    private var shown: [Cat] {
        let all = book.categories.filter { kind == "income" ? $0.kind != "expense" : $0.kind != "income" }
        let pool = all.isEmpty ? book.categories : all
        if parentId.isEmpty { return pool.filter { $0.parentId.isEmpty }.sorted { $0.sortOrder < $1.sortOrder } }
        let kids = pool.filter { $0.parentId == parentId }.sorted { $0.sortOrder < $1.sortOrder }
        return kids.isEmpty ? pool.filter { $0.id == parentId } : kids
    }
    private func tap(_ cat: Cat) {
        if parentId.isEmpty && book.categories.contains(where: { $0.parentId == cat.id }) {
            parentId = cat.id
            return
        }
        selected = cat.id
    }
    static func symbol(for cat: Cat, icon: String) -> String {
        let mapped = symbol(icon)
        if mapped != "circle.grid.2x2.fill" { return mapped }
        let n = (cat.name + " " + cat.nameZh).lowercased()
        if n.contains("教") || n.contains("edu") { return "graduationcap.fill" }
        if n.contains("保") || n.contains("insur") { return "shield.fill" }
        if n.contains("積金") || n.contains("mpf") { return "building.columns.fill" }
        if n.contains("個人") || n.contains("personal") { return "person.fill" }
        if n.contains("飲") || n.contains("食") || n.contains("food") || n.contains("meal") { return "fork.knife" }
        if n.contains("房") || n.contains("home") || n.contains("house") { return "house.fill" }
        if n.contains("交通") || n.contains("transport") { return "tram.fill" }
        if n.contains("旅") || n.contains("travel") || n.contains("機票") { return "airplane" }
        if n.contains("娛") || n.contains("樂") { return "film.fill" }
        if n.contains("購") || n.contains("shop") { return "bag.fill" }
        if n.contains("醫") || n.contains("health") { return "cross.case.fill" }
        if n.contains("收入") || n.contains("薪") { return "briefcase.fill" }
        return "circle.grid.2x2.fill"
    }
    static func symbol(_ name: String) -> String {
        switch name {
        case "utensils", "utensils-crossed": return "fork.knife"
        case "train", "bus": return "tram.fill"
        case "car": return "car.fill"
        case "plane": return "airplane"
        case "home", "house": return "house.fill"
        case "wallet": return "wallet.pass.fill"
        case "briefcase": return "briefcase.fill"
        case "gift": return "gift.fill"
        case "heart", "health": return "heart.fill"
        case "shield": return "shield.fill"
        case "graduation", "graduationcap": return "graduationcap.fill"
        case "piggy", "landmark": return "building.columns.fill"
        case "user": return "person.fill"
        case "shopping", "bag": return "bag.fill"
        case "film": return "film.fill"
        case "coffee": return "cup.and.saucer.fill"
        case "coins", "banknote": return "banknote.fill"
        case "building": return "building.2.fill"
        case "shirt": return "tshirt.fill"
        case "phone": return "phone.fill"
        case "bolt": return "bolt.fill"
        default: return "circle.grid.2x2.fill"
        }
    }
}

