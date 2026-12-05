import SwiftUI

/// Coerce JSON-imported values (NSNumber ids/amounts) the same way boards do.
enum RawDict {
    static func text(_ value: Any?, _ fallback: String = "") -> String {
        if let s = value as? String { return s }
        if let n = value as? NSNumber { return n.stringValue }
        return fallback
    }
    static func number(_ value: Any?) -> Double {
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String { return Double(s.replacingOccurrences(of: ",", with: "")) ?? 0 }
        return 0
    }
    static func bool(_ value: Any?) -> Bool {
        if let b = value as? Bool { return b }
        if let n = value as? NSNumber { return n.boolValue }
        if let s = value as? String { return s == "true" || s == "1" }
        return false
    }
    static func matchId(_ row: [String: Any], _ id: String) -> Bool {
        text(row["id"]) == id
    }
    static func adhocMonth(of row: [String: Any]) -> String {
        let date = text(row["date"])
        if date.count >= 7 { return String(date.prefix(7)) }
        let month = text(row["month"])
        if month.count >= 7 { return String(month.prefix(7)) }
        return TodayPage.monthKey(Date())
    }
}

// MARK: - One-off (Adhoc) composer — matches web AdhocEditorBody

struct AdhocComposerSheet: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    var rowId: String?
    var lockMonth: String

    @State private var name = ""
    @State private var amount = ""
    @State private var currency = "HKD"
    @State private var day = ""
    @State private var time = clockNow()
    @State private var categoryId = ""
    @State private var accountId = ""
    @State private var tripId = ""
    @State private var pickCat = false
    @State private var pickAccount = false
    @State private var pickTrip = false
    @State private var postNow = false
    @State private var pickCurrency = false
    @State private var existing: [String: Any]? = nil

    private var today: String { TodayPage.dayKey(Date()) }
    private var isNew: Bool { rowId == nil }
    private var dateIsToday: Bool { day == today }

    var body: some View {
        let _ = book.localeTick
        ZStack {
            ComposerShellView(
                header: ComposerHeaderBar(
                    title: isNew
                        ? (lockMonth == String(today.prefix(7)) ? ComposerCopy.addAdhocMonth : ComposerCopy.addAdhocAny)
                        : (Copy.zh ? "編輯" : "Edit"),
                    onCancel: { dismiss() },
                    onSave: save
                ),
                keypad: AnyView(
                    AmountKeypad(value: $amount, currency: currency, onCurrencyTap: { pickCurrency = true }, short: false)
                )
            ) {
                ComposerTextLine(text: $name, placeholder: ComposerCopy.name)
                ComposerCategoryAmountRow(
                    categoryId: categoryId,
                    amount: $amount,
                    currency: currency,
                    onCategory: { pickCat = true }
                )
                ComposerWhenRow(day: $day, time: $time)
                HStack {
                    Text(ComposerCopy.trip).foregroundStyle(Ink.muted)
                    Spacer()
                    Button {
                        pickTrip = true
                    } label: {
                        Text(tripTitle).foregroundStyle(Ink.accent)
                    }
                }
                .font(.system(size: 15))
                .padding(.horizontal, 16)
                .frame(minHeight: 48)
                .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }

                if isNew && dateIsToday {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(Copy.zh ? "今日項目" : "Today’s item")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Ink.muted)
                        HStack(spacing: 8) {
                            chip(ComposerCopy.budgetOnly, !postNow) { postNow = false }
                            chip(ComposerCopy.postNow, postNow) { postNow = true }
                        }
                        Text(postNow ? ComposerCopy.postNowHint : ComposerCopy.budgetOnlyHint)
                            .font(.system(size: 11))
                            .foregroundStyle(Ink.faint)
                    }
                    .padding(16)
                    .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
                }

                ComposerAccountLine(
                    label: ComposerCopy.expectedAccount,
                    accountId: $accountId,
                    onPick: { pickAccount = true }
                )
                Text(Copy.zh ? "預計扣款帳戶；只入預算時唔會即時扣帳。" : "Expected account. Budget-only items do not charge until posted.")
                    .font(.system(size: 11))
                    .foregroundStyle(Ink.faint)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)

                if !isNew {
                    let paid = !RawDict.text(existing?["paidOn"]).isEmpty
                    if !paid && day > today {
                        Button {
                            moveToWishlist()
                        } label: {
                            Text(Copy.zh ? "移去願望清單" : "Move to wishlist")
                                .foregroundStyle(Ink.accent)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(16)
                        }
                    }
                    Button(role: .destructive) {
                        if let id = rowId { book.deleteRow("adhocBudgets", id) }
                        dismiss()
                    } label: {
                        Text(ComposerCopy.delete)
                            .foregroundStyle(Ink.expense)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                    }
                }
            }

            if pickCat {
                CategoryPickPage(
                    kind: "expense",
                    selectedId: $categoryId,
                    onCancel: { pickCat = false },
                    onPicked: { _ in pickCat = false },
                    showEdit: true
                )
                .background(Ink.background.ignoresSafeArea())
            }
        }
        .sheet(isPresented: $pickAccount) { accountChooser }
        .sheet(isPresented: $pickTrip) { tripChooser }
        .sheet(isPresented: $pickCurrency) { currencyChooser }
        .onAppear(perform: seed)
    }

    private var tripTitle: String {
        if tripId.isEmpty { return Copy.zh ? "無" : "None" }
        return book.trips.first { $0.id == tripId }.map { Copy.name($0.name, $0.nameZh) } ?? tripId
    }

    private func chip(_ title: String, _ on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(on ? Color.white : Ink.foreground)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(on ? Ink.accent : Ink.elevated)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(PressStyle())
    }

    private var accountChooser: some View {
        NavigationStack {
            List {
                ForEach(moneyAccounts(book)) { acc in
                    Button {
                        accountId = acc.id
                        if acc.currency != "MILES" { currency = acc.currency }
                        pickAccount = false
                    } label: {
                        HStack {
                            Text(Copy.name(acc.name, acc.nameZh))
                            Spacer()
                            if acc.id == accountId { Image(systemName: "checkmark").foregroundStyle(Ink.accent) }
                        }
                    }
                }
            }
            .navigationTitle(ComposerCopy.account)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(ComposerCopy.cancel) { pickAccount = false } } }
        }
    }

    private var tripChooser: some View {
        NavigationStack {
            List {
                Button(Copy.zh ? "無" : "None") { tripId = ""; pickTrip = false }
                ForEach(book.trips) { trip in
                    Button {
                        tripId = trip.id
                        pickTrip = false
                    } label: {
                        Text(Copy.name(trip.name, trip.nameZh))
                    }
                }
            }
            .navigationTitle(ComposerCopy.trip)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(ComposerCopy.cancel) { pickTrip = false } } }
        }
    }

    private var currencyChooser: some View {
        NavigationStack {
            List(["HKD", "USD", "CNY", "EUR", "GBP", "JPY"], id: \.self) { ccy in
                Button(ccy) { currency = ccy; pickCurrency = false }
            }
            .navigationTitle(Copy.zh ? "貨幣" : "Currency")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(ComposerCopy.cancel) { pickCurrency = false } } }
        }
    }

    private var effectiveMonth: String {
        if let existing {
            return RawDict.adhocMonth(of: existing)
        }
        return lockMonth
    }

    private func seed() {
        if let id = rowId, let row = book.rawRows("adhocBudgets").first(where: { RawDict.matchId($0, id) }) {
            existing = row
            let label = RawDict.text(row["label"])
            let labelZh = RawDict.text(row["labelZh"])
            let nm = RawDict.text(row["name"])
            name = label.isEmpty ? (labelZh.isEmpty ? nm : labelZh) : label
            let amt = RawDict.number(row["amount"])
            amount = amt == 0 ? "" : String(format: "%g", amt)
            let ccy = RawDict.text(row["currency"], "HKD")
            currency = ccy.isEmpty ? "HKD" : ccy
            let date = RawDict.text(row["date"])
            day = date.count >= 10 ? String(date.prefix(10)) : defaultDate()
            let tm = RawDict.text(row["time"])
            time = tm.isEmpty ? clockNow() : tm
            categoryId = RawDict.text(row["categoryId"])
            accountId = RawDict.text(row["accountId"])
            tripId = RawDict.text(row["tripId"])
        } else {
            existing = nil
            day = defaultDate()
            time = clockNow()
        }
        if accountId.isEmpty {
            accountId = moneyAccounts(book).first { $0.type == "cash" || $0.type == "current" || $0.type == "savings" }?.id
                ?? moneyAccounts(book).first?.id ?? ""
        }
        if let acc = book.accounts.first(where: { $0.id == accountId }), acc.currency != "MILES", currency == "HKD" {
            currency = acc.currency
        }
    }

    private func defaultDate() -> String {
        let month = effectiveMonth
        if today.hasPrefix(month) {
            let cal = Calendar.current
            if let d = cal.date(byAdding: .day, value: 1, to: Date()) {
                let iso = TodayPage.dayKey(d)
                if iso.hasPrefix(month) { return iso }
            }
            return today
        }
        return month + "-28"
    }

    private func save() {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let amt = PadMath.resolve(amount)
        guard !n.isEmpty else { return }
        guard amt > 0 else { return }
        guard !accountId.isEmpty else { return }
        let month = effectiveMonth
        var iso = day
        if iso.count < 10 {
            iso = month + "-28"
        } else if isNew && !iso.hasPrefix(month) {
            iso = month + "-28"
        }
        let id = rowId ?? ("a-" + String(Int(Date().timeIntervalSince1970 * 1000)))
        var row: [String: Any] = existing ?? [:]
        row["id"] = id
        row["label"] = n
        row["labelZh"] = n
        row["amount"] = amt
        row["currency"] = currency
        row["month"] = String(iso.prefix(7))
        row["date"] = iso
        row["time"] = time
        row["accountId"] = accountId
        if categoryId.isEmpty { row.removeValue(forKey: "categoryId") }
        else { row["categoryId"] = categoryId }
        if tripId.isEmpty { row.removeValue(forKey: "tripId") }
        else { row["tripId"] = tripId }
        book.saveRow("adhocBudgets", row)
        if isNew, postNow, iso == today {
            book.addTransaction(
                type: "expense",
                amount: amt,
                accountId: accountId,
                toAccountId: "",
                categoryId: categoryId,
                date: today,
                note: n,
                tripId: tripId,
                adhoc: true,
                planned: false,
                currency: currency
            )
            row["paidOn"] = today
            book.saveRow("adhocBudgets", row)
        }
        dismiss()
    }

    private func moveToWishlist() {
        guard let id = rowId else { return }
        let row = existing ?? book.rawRows("adhocBudgets").first(where: { RawDict.matchId($0, id) })
        guard let row else { return }
        let wid = "w-" + String(Int(Date().timeIntervalSince1970 * 1000))
        let label = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let amt = PadMath.resolve(amount)
        book.saveRow("wishlist", [
            "id": wid,
            "name": label.isEmpty ? RawDict.text(row["label"]) : label,
            "nameZh": label.isEmpty ? RawDict.text(row["labelZh"]) : label,
            "price": amt > 0 ? amt : RawDict.number(row["amount"]),
            "currency": currency.isEmpty ? RawDict.text(row["currency"], "HKD") : currency,
            "categoryId": categoryId.isEmpty ? RawDict.text(row["categoryId"]) : categoryId,
        ] as [String: Any])
        book.deleteRow("adhocBudgets", id)
        dismiss()
    }

}

// MARK: - Regular composer — matches web RegularEditorBody

struct RegularComposerSheet: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    var rowId: String?

    @State private var kind = "expense"
    @State private var name = ""
    @State private var amount = ""
    @State private var currency = "HKD"
    @State private var destAmount = ""
    @State private var principal = ""
    @State private var interest = ""
    @State private var doSplit = false
    @State private var living = false
    @State private var frequency = "monthly"
    @State private var chargedDay = "1"
    @State private var anchorMonth = "1"
    @State private var accountId = ""
    @State private var toAccountId = ""
    @State private var categoryId = ""
    @State private var pickCat = false
    @State private var pickAccount = false
    @State private var pickTo = false
    @State private var pickFreq = false
    @State private var pickDay = false
    @State private var pickAnchor = false
    @State private var pickCurrency = false
    @State private var amountField = "amount" // amount | dest | principal | interest
    @State private var existingWeekly = false
    @State private var existingRow: [String: Any]? = nil

    private var isNew: Bool { rowId == nil }

    var body: some View {
        let _ = book.localeTick
        ZStack {
            ComposerShellView(
                header: ComposerHeaderBar(
                    center: AnyView(ComposerTypeMenu(kind: $kind, includeBulk: false)),
                    onCancel: { dismiss() },
                    onSave: save
                ),
                keypad: AnyView(
                    AmountKeypad(
                        value: amountBinding,
                        currency: currency,
                        onCurrencyTap: { pickCurrency = true },
                        short: false
                    )
                )
            ) {
                ComposerTextLine(text: $name, placeholder: ComposerCopy.name)
                if kind == "transfer" {
                    ComposerAccountLine(label: Copy.zh ? "由" : "From", accountId: $accountId, onPick: { pickAccount = true }, amount: amount, currency: currency, amountActive: amountField == "amount", onAmount: { amountField = "amount" })
                    ComposerAccountLine(label: Copy.zh ? "到" : "To", accountId: $toAccountId, onPick: { pickTo = true }, amount: destAmount.isEmpty ? amount : destAmount, currency: currency, amountActive: amountField == "dest", onAmount: { amountField = "dest" })
                } else {
                    ComposerCategoryAmountRow(categoryId: categoryId, amount: $amount, currency: currency, active: amountField == "amount", onCategory: { pickCat = true }, onAmount: { amountField = "amount" })
                    ComposerAccountLine(label: ComposerCopy.account, accountId: $accountId, onPick: { pickAccount = true })
                }
                if doSplit {
                    ComposerAccountLine(label: Copy.zh ? "本金" : "Principal", accountId: $toAccountId, onPick: { pickTo = true }, amount: principal, currency: currency, amountActive: amountField == "principal", onAmount: { amountField = "principal" })
                    HStack {
                        Text(Copy.zh ? "利息" : "Interest").foregroundStyle(Ink.muted)
                        Spacer()
                        Button { amountField = "interest" } label: {
                            Text(displayAmount(interest, currency))
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(amountField == "interest" ? Ink.accent : Ink.foreground)
                                .monospacedDigit()
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)
                    .overlay(alignment: .bottom) { Ink.line.frame(height: 1) }
                }
                ComposerSelectLine(label: ComposerCopy.frequency, valueLabel: freqLabel) { pickFreq = true }
                if frequency == "quarterly" || frequency == "yearly" {
                    ComposerSelectLine(label: ComposerCopy.chargedMonth, valueLabel: monthLabel) { pickAnchor = true }
                }
                ComposerSelectLine(label: ComposerCopy.chargedDay, valueLabel: chargedDay) { pickDay = true }
                ComposerExtraBar(
                    housingOn: living,
                    splitOn: doSplit,
                    showTrip: false,
                    showHousing: true,
                    showSplit: kind != "income",
                    showAdhoc: false,
                    onNote: {},
                    onHousing: { living.toggle() },
                    onSplit: { doSplit.toggle() }
                )
                if !isNew {
                    Button(role: .destructive) {
                        if let id = rowId { book.deleteRow("recurring", id) }
                        dismiss()
                    } label: {
                        Text(ComposerCopy.delete).foregroundStyle(Ink.expense).frame(maxWidth: .infinity, alignment: .leading).padding(16)
                    }
                }
            }

            if pickCat {
                CategoryPickPage(
                    kind: kind == "income" ? "income" : "expense",
                    selectedId: $categoryId,
                    txKind: $kind,
                    onCancel: { pickCat = false },
                    onPicked: { _ in pickCat = false }
                )
                .background(Ink.background.ignoresSafeArea())
            }
        }
        .sheet(isPresented: $pickAccount) { accountSheet(binding: $accountId, show: $pickAccount) }
        .sheet(isPresented: $pickTo) { accountSheet(binding: $toAccountId, show: $pickTo) }
        .sheet(isPresented: $pickFreq) { freqSheet }
        .sheet(isPresented: $pickDay) { daySheet }
        .sheet(isPresented: $pickAnchor) { anchorSheet }
        .sheet(isPresented: $pickCurrency) {
            NavigationStack {
                List(["HKD", "USD", "CNY", "EUR", "GBP", "JPY"], id: \.self) { ccy in
                    Button(ccy) { currency = ccy; pickCurrency = false }
                }
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button(ComposerCopy.cancel) { pickCurrency = false } } }
            }
        }
        .onAppear(perform: seed)
        .onChange(of: kind) { _ in
            if kind == "income" { doSplit = false }
            if kind == "transfer" { pickCat = false }
        }
    }

    private var amountBinding: Binding<String> {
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

    private var freqLabel: String {
        switch frequency {
        case "quarterly": return ComposerCopy.quarterly
        case "yearly": return ComposerCopy.yearly
        case "weekly": return ComposerCopy.weekly
        default: return ComposerCopy.monthly
        }
    }

    private var monthLabel: String {
        let m = Int(anchorMonth) ?? 1
        if Copy.zh { return "\(m)月" }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US")
        return f.monthSymbols[max(0, min(11, m - 1))]
    }

    private func accountSheet(binding: Binding<String>, show: Binding<Bool>) -> some View {
        NavigationStack {
            List {
                ForEach(moneyAccounts(book)) { acc in
                    Button {
                        binding.wrappedValue = acc.id
                        if acc.currency != "MILES" { currency = acc.currency }
                        show.wrappedValue = false
                    } label: {
                        HStack {
                            Text(Copy.name(acc.name, acc.nameZh))
                            Spacer()
                            if acc.id == binding.wrappedValue { Image(systemName: "checkmark").foregroundStyle(Ink.accent) }
                        }
                    }
                }
            }
            .navigationTitle(ComposerCopy.account)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(ComposerCopy.cancel) { show.wrappedValue = false } } }
        }
    }

    private var freqSheet: some View {
        NavigationStack {
            List {
                Button(ComposerCopy.monthly) { frequency = "monthly"; pickFreq = false }
                Button(ComposerCopy.quarterly) { frequency = "quarterly"; pickFreq = false }
                Button(ComposerCopy.yearly) { frequency = "yearly"; pickFreq = false }
                if existingWeekly || frequency == "weekly" {
                    Button(ComposerCopy.weekly) { frequency = "weekly"; pickFreq = false }
                }
            }
            .navigationTitle(ComposerCopy.frequency)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(ComposerCopy.cancel) { pickFreq = false } } }
        }
    }

    private var daySheet: some View {
        NavigationStack {
            List(1...31, id: \.self) { d in
                Button("\(d)") { chargedDay = "\(d)"; pickDay = false }
            }
            .navigationTitle(ComposerCopy.chargedDay)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(ComposerCopy.cancel) { pickDay = false } } }
        }
    }

    private var anchorSheet: some View {
        NavigationStack {
            List(1...12, id: \.self) { m in
                Button(monthName(m)) { anchorMonth = "\(m)"; pickAnchor = false }
            }
            .navigationTitle(ComposerCopy.chargedMonth)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(ComposerCopy.cancel) { pickAnchor = false } } }
        }
    }
    private func monthName(_ m: Int) -> String {
        if Copy.zh { return "\(m)月" }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US")
        return f.monthSymbols[max(0, min(11, m - 1))]
    }

    private func seed() {
        let today = TodayPage.dayKey(Date())
        anchorMonth = String(Int(today.dropFirst(5).prefix(2)) ?? 1)
        if let id = rowId, let row = book.rawRows("recurring").first(where: { RawDict.matchId($0, id) }) {
            existingRow = row
            kind = RawDict.text(row["type"], "expense")
            let label = RawDict.text(row["label"])
            let labelZh = RawDict.text(row["labelZh"])
            name = label.isEmpty ? labelZh : label
            let amt = RawDict.number(row["amount"])
            amount = amt == 0 ? "" : String(format: "%g", amt)
            let ccy = RawDict.text(row["currency"], "HKD")
            currency = ccy.isEmpty ? "HKD" : ccy
            frequency = RawDict.text(row["frequency"], "monthly")
            existingWeekly = frequency == "weekly"
            chargedDay = String(RegularsCalc.chargedDay(of: row))
            accountId = RawDict.text(row["accountId"])
            toAccountId = RawDict.text(row["toAccountId"])
            categoryId = RawDict.text(row["categoryId"])
            living = RawDict.bool(row["living"]) || RawDict.bool(row["housing"])
            doSplit = RawDict.bool(row["housing"]) || !RawDict.text(row["splitWithId"]).isEmpty
            let next = RawDict.text(row["nextDate"])
            if next.count >= 7 {
                anchorMonth = String(Int(next.dropFirst(5).prefix(2)) ?? 1)
            }
            let dest = RawDict.number(row["destAmount"])
            if dest > 0 { destAmount = String(format: "%g", dest) }
        } else {
            existingRow = nil
        }
        if accountId.isEmpty {
            accountId = moneyAccounts(book).first?.id ?? ""
        }
        if toAccountId.isEmpty {
            toAccountId = book.accounts.first { $0.type == "mortgage" }?.id
                ?? moneyAccounts(book).first { $0.id != accountId }?.id
                ?? ""
        }
    }

    private func save() {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let amt = PadMath.resolve(amount)
        guard !n.isEmpty, amt > 0, !accountId.isEmpty else { return }
        let dayNum = max(1, min(31, Int(chargedDay) ?? 1))
        let freq = frequency
        let anchor = max(0, min(11, (Int(anchorMonth) ?? 1) - 1))
        let next = RegularsCalc.nextDate(frequency: freq, chargedDay: dayNum, anchorMonth0: anchor, today: TodayPage.dayKey(Date()))
        let id = rowId ?? ("r-" + String(Int(Date().timeIntervalSince1970 * 1000)))
        var row: [String: Any] = existingRow ?? [:]
        row["id"] = id
        row["type"] = kind == "miles" ? "expense" : kind
        row["label"] = n
        row["labelZh"] = n
        row["amount"] = amt
        row["currency"] = currency
        row["accountId"] = accountId
        row["frequency"] = freq
        row["nextDate"] = next
        row["chargedDay"] = dayNum
        row["living"] = living
        if categoryId.isEmpty { row.removeValue(forKey: "categoryId") }
        else { row["categoryId"] = categoryId }
        if kind == "transfer" || doSplit {
            row["toAccountId"] = toAccountId
            let dest = PadMath.resolve(destAmount)
            if dest > 0 { row["destAmount"] = dest }
        }
        if doSplit {
            let pAmt = PadMath.resolve(principal)
            let iAmt = PadMath.resolve(interest)
            if pAmt > 0, iAmt > 0 { row["amount"] = pAmt + iAmt }
            row["housing"] = true
        }
        book.saveRow("recurring", row)
        dismiss()
    }

}

// MARK: - Bulk entry (native multi-line; not Apple Pay / screenshots)

struct BulkAddSheet: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var accountId = ""
    @State private var day = TodayPage.dayKey(Date())

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text(Copy.zh ? "每行一筆：金額 備註。例如：\n12.5 咖啡\n80 午餐" : "One per line: amount note. Example:\n12.5 coffee\n80 lunch")
                    .font(.system(size: 13))
                    .foregroundStyle(Ink.muted)
                    .padding(.horizontal, 16)
                TextEditor(text: $text)
                    .frame(minHeight: 180)
                    .padding(8)
                    .background(Ink.elevated)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.horizontal, 16)
                Picker(ComposerCopy.account, selection: $accountId) {
                    ForEach(moneyAccounts(book)) { acc in
                        Text(Copy.name(acc.name, acc.nameZh)).tag(acc.id)
                    }
                }
                .pickerStyle(.menu)
                .padding(.horizontal, 16)
                Spacer()
            }
            .padding(.top, 12)
            .background(Ink.background)
            .navigationTitle(ComposerCopy.bulk)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(ComposerCopy.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(ComposerCopy.save) { save() } }
            }
            .onAppear {
                if accountId.isEmpty { accountId = moneyAccounts(book).first?.id ?? "" }
            }
        }
    }

    private func save() {
        let lines = text.split(whereSeparator: \.isNewline)
        for line in lines {
            let parts = line.trimmingCharacters(in: .whitespaces).split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            guard let first = parts.first, let amt = Double(first.replacingOccurrences(of: ",", with: "")), amt > 0 else { continue }
            let note = parts.count > 1 ? String(parts[1]) : ""
            book.addTransaction(type: "expense", amount: amt, accountId: accountId, toAccountId: "", categoryId: "", date: day, note: note, planned: false)
        }
        dismiss()
    }
}
