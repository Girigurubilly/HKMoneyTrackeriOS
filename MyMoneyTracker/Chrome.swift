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
    var currencies: [String]
    var onCurrency: (String) -> Void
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
            Menu {
                ForEach(currencies, id: \.self) { c in Button(c) { onCurrency(c) } }
            } label: { keyFace(currency, .fn) }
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
    @State private var currency = "HKD"

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 640 && geo.size.height >= 520
            let short = geo.size.height < 700
            VStack(spacing: 0) {
                header
                if wide {
                    HStack(spacing: 0) {
                        ScrollView { form.padding(.vertical, 8) }
                        AmountKeypad(value: $amount, currency: currency, currencies: Self.codes, onCurrency: { currency = $0 }, short: short)
                            .frame(width: min(384, max(256, geo.size.width * 0.38)), alignment: .bottom)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                            .overlay(alignment: .leading) { Ink.line.frame(width: 1) }
                    }
                } else {
                    ScrollView { form.padding(.top, 8) }
                    AmountKeypad(value: $amount, currency: currency, currencies: Self.codes, onCurrency: { currency = $0 }, short: short)
                        .overlay(alignment: .top) { Ink.line.frame(height: 1) }
                        .padding(.bottom, geo.safeAreaInsets.bottom > 0 ? 0 : 8)
                }
            }
            .background(Ink.background)
        }
        .onAppear {
            if accountId.isEmpty { accountId = book.accounts.first { !$0.hidden }?.id ?? "" }
            currency = book.accounts.first { $0.id == accountId }?.currency ?? "HKD"
        }
    }

    private var header: some View {
        HStack {
            Button(Copy.zh ? "取消" : "Cancel") { dismiss() }.foregroundStyle(Ink.accent)
            Spacer()
            Text(kind == "income" ? (Copy.zh ? "收入" : "Income") : kind == "transfer" ? (Copy.zh ? "轉帳" : "Transfer") : (Copy.zh ? "支出" : "Expense"))
                .font(.system(size: 17, weight: .semibold))
            Spacer()
            Button(Copy.zh ? "儲存" : "Save") { save() }.disabled(!canSave).foregroundStyle(canSave ? Ink.accent : Ink.faint)
        }
        .font(.system(size: 17))
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Ink.elevated)
    }

    private var canSave: Bool { PadMath.resolve(amount) > 0 && !accountId.isEmpty && (kind != "transfer" || !toAccountId.isEmpty) }

    private var form: some View {
        VStack(alignment: .trailing, spacing: 12) {
            HStack(spacing: 0) {
                ForEach(["expense", "income", "transfer"], id: \.self) { item in
                    Button {
                        kind = item
                    } label: {
                        Text(item == "expense" ? (Copy.zh ? "支出" : "Expense") : item == "income" ? (Copy.zh ? "收入" : "Income") : (Copy.zh ? "轉帳" : "Transfer"))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(kind == item ? Ink.accent : Ink.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .background(Ink.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.horizontal, 16)
            Text(shownAmount)
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Ink.foreground)
                .padding(.horizontal, 20)
            Card {
                row(Copy.zh ? "帳戶" : "Account") {
                    Picker("", selection: $accountId) {
                        ForEach(book.accounts.filter { !$0.hidden }) { a in
                            Text(Copy.name(a.name, a.nameZh)).tag(a.id)
                        }
                    }
                    .labelsHidden()
                    .tint(Ink.accent)
                }
                Hairline()
                if kind == "transfer" {
                    row(Copy.zh ? "轉去" : "To") {
                        Picker("", selection: $toAccountId) {
                            Text(Copy.zh ? "選擇" : "Choose").tag("")
                            ForEach(book.accounts.filter { !$0.hidden && $0.id != accountId }) { a in
                                Text(Copy.name(a.name, a.nameZh)).tag(a.id)
                            }
                        }.labelsHidden().tint(Ink.accent)
                    }
                } else {
                    row(Copy.zh ? "分類" : "Category") {
                        Picker("", selection: $categoryId) {
                            Text(Copy.zh ? "無" : "None").tag("")
                            ForEach(cats) { c in Text(Copy.name(c.name, c.nameZh)).tag(c.id) }
                        }.labelsHidden().tint(Ink.accent)
                    }
                }
                Hairline()
                row(Copy.zh ? "日期" : "Date") {
                    DatePicker("", selection: $date, displayedComponents: .date).labelsHidden().tint(Ink.accent)
                }
                Hairline()
                HStack {
                    Text(Copy.zh ? "備註" : "Note").foregroundStyle(Ink.foreground)
                    TextField(Copy.zh ? "可留空" : "Optional", text: $note).multilineTextAlignment(.trailing)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 48)
            }
        }
    }

    private var shownAmount: String {
        let ccy = book.accounts.first { $0.id == accountId }?.currency ?? currency
        return Copy.money(PadMath.resolve(amount), ccy)
    }
    private var cats: [Cat] {
        let all = book.categories.filter { $0.parentId.isEmpty }
        let filtered = all.filter { kind == "income" ? $0.kind != "expense" : $0.kind != "income" }
        return filtered.isEmpty ? all : filtered
    }
    private func row<V: View>(_ title: String, @ViewBuilder _ value: () -> V) -> some View {
        HStack {
            Text(title).foregroundStyle(Ink.foreground)
            Spacer()
            value()
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 48)
    }
    private func save() {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        book.addTransaction(type: kind, amount: PadMath.resolve(amount), accountId: accountId, toAccountId: toAccountId, categoryId: categoryId, date: f.string(from: date), note: note)
        dismiss()
    }
    private static let codes = ["HKD", "USD", "CNY", "JPY", "EUR", "GBP", "TWD", "SGD", "AUD", "CAD"]
}
