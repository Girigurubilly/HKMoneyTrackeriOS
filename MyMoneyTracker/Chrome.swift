import SwiftUI

struct PageTitle: View {
    var title: String
    var trailing: AnyView? = nil
    @Environment(\.layoutMetrics) private var layout

    /// Extra inset when Duo’s vertical toolbar / landscape leaves titles flush to the edge.
    private var edgePad: CGFloat {
        layout.prefersVerticalSystemChrome || layout.landscapeLike ? 24 : 16
    }
    private var topPad: CGFloat {
        layout.prefersVerticalSystemChrome || layout.landscapeLike ? 16 : 8
    }

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 8) {
            Text(title).font(.system(size: 34, weight: .bold)).foregroundStyle(Ink.foreground).lineLimit(1)
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, edgePad)
        .padding(.top, topPad)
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


/// Web `AmountWithHkd` — primary foreign amount with ≈/約 HKD underneath.
struct AmountWithHkd: View {
    @EnvironmentObject private var book: Book
    var amount: Double
    var currency: String
    var fxToHkd: Double? = nil
    var sign: Bool = false
    var font: Font = .system(size: 16, weight: .semibold)
    var color: Color = Ink.foreground
    var align: HorizontalAlignment = .trailing

    private var primary: String {
        let absText = Copy.money(abs(amount), currency)
        if sign {
            if amount > 0 { return "+" + absText }
            if amount < 0 { return "−" + absText }
            return absText
        }
        if amount < 0 { return "−" + absText }
        return Copy.money(amount, currency)
    }

    var body: some View {
        let _ = book.localeTick
        VStack(alignment: align, spacing: 2) {
            Text(primary)
                .font(font)
                .monospacedDigit()
                .foregroundStyle(color)
            if let remark = Copy.hkdSupplement(
                amount: amount,
                currency: currency,
                rates: book.rates,
                fxToHkd: fxToHkd,
                sign: sign
            ) {
                Text(remark)
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(Ink.muted)
            }
        }
    }
}

/// Live HKD remark under a typing amount (composer / account balance).
struct HkdTypingRemark: View {
    @EnvironmentObject private var book: Book
    var raw: String
    var currency: String
    var fxToHkd: Double? = nil

    var body: some View {
        let _ = book.localeTick
        Group {
            if let remark = remarkText {
                Text(remark)
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(Ink.muted)
            }
        }
    }

    private var remarkText: String? {
        Copy.hkdSupplement(
            amount: PadMath.resolve(raw),
            currency: currency,
            rates: book.rates,
            fxToHkd: fxToHkd
        )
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
    var plannedMarks: Set<String> = []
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
                                    ZStack {
                                        if marks.contains(iso) {
                                            Circle()
                                                .fill(iso == selected ? Color.white : Ink.accent)
                                                .frame(width: 5, height: 5)
                                        } else if plannedMarks.contains(iso) {
                                            Circle()
                                                .stroke(iso == selected ? Color.white.opacity(0.9) : Ink.accent.opacity(0.7), lineWidth: 1.2)
                                                .frame(width: 5, height: 5)
                                        } else {
                                            Circle().fill(Color.clear).frame(width: 5, height: 5)
                                        }
                                    }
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
    @ObservedObject private var settings = AppSettings.shared
    /// When set (e.g. from trip detail), pre-select this trip.
    var forceTripId: String = ""

    @State private var kind = "expense"
    @State private var amount = ""
    @State private var currency = "HKD"
    @State private var accountId = ""
    @State private var toAccountId = ""
    @State private var categoryId = ""
    @State private var note = ""
    @State private var day = TodayPage.dayKey(Date())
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
    @State private var pickCat = true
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
                    onCancel: { dismiss() },
                    onPicked: { cat in
                        pickCat = false
                        // Web `infersAdhoc`: category (or parent) adhocDefault turns the chip on.
                        if book.infersAdhoc(categoryId: cat.id) { adhoc = true }
                    },
                    showEdit: true
                )
            } else {
                composer
            }
        }
        .onAppear(perform: seed)
        .sheet(isPresented: $pickAccount) { accountPicker($accountId, $pickAccount) }
        .sheet(isPresented: $pickTo) { accountPicker($toAccountId, $pickTo) }
        .sheet(isPresented: $pickCurrency) { currencyPicker }
        .sheet(isPresented: $pickTrip) { tripPicker }
        .onChange(of: kind) { _, _ in
            if kind == "transfer" || kind == "miles" { pickCat = false }
            else if categoryId.isEmpty { pickCat = true }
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
                        Text(displayAmount(principal, currency)).font(.system(size: 17, weight: .semibold)).foregroundStyle(amountField == "principal" ? Ink.accent : Ink.foreground).monospacedDigit()
                    }
                }
                .padding(.horizontal, 16).frame(minHeight: 44)
                .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
                HStack {
                    Text(Copy.zh ? "利息" : "Interest").foregroundStyle(Ink.muted)
                    Spacer()
                    Button { amountField = "interest" } label: {
                        Text(displayAmount(interest, currency)).font(.system(size: 17, weight: .semibold)).foregroundStyle(amountField == "interest" ? Ink.accent : Ink.foreground).monospacedDigit()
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
            if extra == "note" {
                TextField(ComposerCopy.notePayee, text: $note)
                    .padding(.horizontal, 16)
                    .frame(height: 48)
                    .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
                // Web ExtraIconBar: suggestions only when note panel is open, under the field.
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
        if !seeded, let draft = book.pendingAdd {
            seeded = true
            kind = draft.type
            if !draft.amount.isEmpty { amount = draft.amount }
            if !draft.note.isEmpty { note = draft.note; extra = "note" }
            if !draft.accountId.isEmpty { accountId = draft.accountId }
            if !draft.date.isEmpty { day = draft.date }
            if !draft.currency.isEmpty { currency = draft.currency }
            paid = !draft.planned
            pickCat = kind != "transfer" && kind != "miles" && categoryId.isEmpty
            book.pendingAdd = nil
        }
        if accountId.isEmpty {
            if kind == "miles" {
                accountId = book.accounts.first { !$0.hidden && ($0.type == "miles" || $0.currency == "MILES") }?.id ?? ""
            } else {
                accountId = moneyAccounts(book, kid: kid).first?.id ?? book.accounts.first { !$0.hidden }?.id ?? ""
            }
        }
        if toAccountId.isEmpty {
            toAccountId = book.accounts.first { $0.type == "mortgage" }?.id
                ?? moneyAccounts(book).first { $0.id != accountId }?.id ?? ""
        }
        if currency == "HKD" {
            let d = book.defaultCurrency
            if !d.isEmpty { currency = d }
        }
        if let acc = book.accounts.first(where: { $0.id == accountId }), acc.currency != "MILES", kind != "miles" {
            currency = acc.currency
        }
        if tripId.isEmpty, !forceTripId.isEmpty {
            tripId = forceTripId
            extra = "trip"
        }
    }

    private func save() {
        let amt = PadMath.resolve(amount)
        guard amt > 0 else { return }
        guard !accountId.isEmpty else { return }
        if kind == "transfer" {
            let dest = PadMath.resolve(destAmount)
            book.addTransaction(type: "transfer", amount: amt, accountId: accountId, toAccountId: toAccountId, categoryId: "", date: day, note: note, tripId: tripId, planned: !paid, currency: currency, time: time, destAmount: dest > 0 ? dest : nil)
        } else if doSplit {
            let p = PadMath.resolve(principal)
            let i = PadMath.resolve(interest)
            let pAmt = p > 0 ? p : max(0, amt - i)
            let iAmt = i > 0 ? i : max(0, amt - pAmt)
            book.addMortgageSplit(principal: pAmt, interest: iAmt, accountId: accountId, toAccountId: toAccountId, date: day, note: note, principalCategoryId: categoryId, interestCategoryId: categoryId)
        } else {
            let ccy = kind == "miles" ? "MILES" : currency
            book.addTransaction(type: kind, amount: amt, accountId: accountId, toAccountId: "", categoryId: categoryId, date: day, note: note, tripId: tripId, adhoc: adhoc, planned: !paid, currency: ccy, time: time, housing: housing)
        }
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
            onSelect: { tripId = $0; pickTrip = false }
        )
    }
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
        CategoryIcons.symbol(name)
    }
}

