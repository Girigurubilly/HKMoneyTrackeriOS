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
                if let picking { chooser(picking) }
            }
        }
        .onAppear {
            if accountId.isEmpty { accountId = book.accounts.first { !$0.hidden }?.id ?? "" }
        }
    }

    private func pad(_ short: Bool) -> some View {
        AmountKeypad(value: $amount, currency: currency, onCurrencyTap: { picking = "currency" }, short: short)
    }

    private var header: some View {
        HStack {
            Button(Copy.zh ? "取消" : "Cancel") { dismiss() }.foregroundStyle(Ink.accent)
            Spacer()
            Text(kindTitle).font(.system(size: 17, weight: .semibold)).foregroundStyle(Ink.foreground)
            Spacer()
            Button(Copy.zh ? "儲存" : "Save") { save() }.disabled(!canSave).foregroundStyle(canSave ? Ink.accent : Ink.faint)
        }
        .font(.system(size: 17))
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Ink.elevated)
    }

    private var kindTitle: String {
        kind == "income" ? (Copy.zh ? "收入" : "Income") : kind == "transfer" ? (Copy.zh ? "轉帳" : "Transfer") : (Copy.zh ? "支出" : "Expense")
    }
    private var canSave: Bool { PadMath.resolve(amount) > 0 && !accountId.isEmpty && (kind != "transfer" || !toAccountId.isEmpty) }
    private var currency: String { book.accounts.first { $0.id == accountId }?.currency ?? "HKD" }

    private var form: some View {
        VStack(alignment: .trailing, spacing: 12) {
            HStack(spacing: 0) {
                ForEach(["expense", "income", "transfer"], id: \.self) { item in
                    Button { kind = item } label: {
                        Text(label(item))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(kind == item ? Ink.accent : Ink.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(kind == item ? Ink.accentSoft : Color.clear)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .background(Ink.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.horizontal, 16)
            Text(Copy.money(PadMath.resolve(amount), currency))
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(amount == "0" ? Ink.faint : Ink.foreground)
                .padding(.horizontal, 20)
            Card {
                line(Copy.zh ? "帳戶" : "Account", accountName(accountId)) { picking = "account" }
                Hairline()
                if kind == "transfer" {
                    line(Copy.zh ? "轉去" : "To", accountName(toAccountId)) { picking = "to" }
                } else {
                    line(Copy.zh ? "分類" : "Category", categoryName) { picking = "category" }
                }
                Hairline()
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(Copy.zh ? "日期" : "Date").foregroundStyle(Ink.foreground)
                        Spacer()
                        Text(day).foregroundStyle(Ink.accent).monospacedDigit()
                    }
                    MonthCalendar(month: String(day.prefix(7)), selected: day, marks: [], onPick: { day = $0 })
                }
                .padding(16)
                Hairline()
                HStack {
                    Text(Copy.zh ? "備註" : "Note").foregroundStyle(Ink.foreground)
                    TextField("", text: $note, prompt: Text(Copy.zh ? "可留空" : "Optional").foregroundStyle(Ink.faint))
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(Ink.foreground)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 48)
            }
        }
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
    private func label(_ item: String) -> String {
        item == "expense" ? (Copy.zh ? "支出" : "Expense") : item == "income" ? (Copy.zh ? "收入" : "Income") : (Copy.zh ? "轉帳" : "Transfer")
    }
    private func save() {
        book.addTransaction(type: kind, amount: PadMath.resolve(amount), accountId: accountId, toAccountId: toAccountId, categoryId: categoryId, date: day, note: note)
        dismiss()
    }
    private static let codes = ["HKD", "USD", "CNY", "JPY", "EUR", "GBP", "TWD", "SGD", "AUD", "CAD"]
}
