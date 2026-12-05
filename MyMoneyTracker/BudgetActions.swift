import SwiftUI

/// Web `PostAdhocSheet` — post a planned one-off as a real expense today and mark paidOn.
struct PostAdhocSheet: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    var row: [String: Any]
    @State private var accountId = ""
    @State private var amount = ""
    @State private var currency = "HKD"
    @State private var pickAccount = false
    @State private var pickCurrency = false

    private var titleName: String {
        Copy.name(RawDict.text(row["label"]), RawDict.text(row["labelZh"]))
    }

    var body: some View {
        ComposerShellView(
            header: ComposerHeaderBar(
                title: Copy.zh ? "入帳為開支" : "Post as expense",
                onCancel: { dismiss() },
                onSave: save
            ),
            keypad: AnyView(
                AmountKeypad(value: $amount, currency: currency, onCurrencyTap: { pickCurrency = true }, short: false)
            )
        ) {
            ComposerLabeledRow(label: Copy.zh ? "項目" : "Item") {
                Text(titleName.isEmpty ? "—" : titleName)
                    .foregroundStyle(Ink.foreground)
                    .lineLimit(1)
            }
            Button { pickAccount = true } label: {
                ComposerLabeledRow(label: Copy.zh ? "由邊個帳戶付" : "Pay from") {
                    HStack(spacing: 4) {
                        Text(accountTitle).foregroundStyle(accountId.isEmpty ? Ink.muted : Ink.foreground)
                        Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Ink.faint)
                    }
                }
            }
            .buttonStyle(PressStyle())
            if let cat = book.categories.first(where: { $0.id == RawDict.text(row["categoryId"]) }) {
                ComposerLabeledRow(label: Copy.zh ? "分類" : "Category") {
                    Text(Copy.name(cat.name, cat.nameZh)).foregroundStyle(Ink.foreground)
                }
            }
            Text(Copy.zh ? "入帳日為今日。" : "Posts with today’s date.")
                .font(.system(size: 12))
                .foregroundStyle(Ink.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.top, 10)
        }
        .onAppear(perform: seed)
        .sheet(isPresented: $pickAccount) {
            ComposerChoiceSheet(
                title: ComposerCopy.account,
                selectedId: accountId,
                groups: ComposerChoiceSheet.accountGroups(from: book),
                onCancel: { pickAccount = false },
                onSelect: { id in
                    accountId = id
                    if let acc = book.accounts.first(where: { $0.id == id }), acc.currency != "MILES" {
                        currency = acc.currency
                    }
                    pickAccount = false
                }
            )
        }
        .sheet(isPresented: $pickCurrency) {
            ComposerChoiceSheet(
                title: Copy.zh ? "貨幣" : "Currency",
                selectedId: currency,
                items: ["HKD", "USD", "CNY", "EUR", "GBP", "JPY"].map { ComposerChoiceItem(id: $0, title: $0) },
                onCancel: { pickCurrency = false },
                onSelect: { currency = $0; pickCurrency = false }
            )
        }
    }

    private var accountTitle: String {
        if accountId.isEmpty { return Copy.zh ? "揀帳戶" : "Choose account" }
        return book.accounts.first { $0.id == accountId }.map { Copy.name($0.name, $0.nameZh) } ?? accountId
    }

    private func seed() {
        let amt = RawDict.number(row["amount"])
        amount = amt == 0 ? "" : String(format: "%g", amt)
        let ccy = RawDict.text(row["currency"], "HKD")
        currency = ccy.isEmpty || ccy == "MILES" ? "HKD" : ccy
        let existing = RawDict.text(row["accountId"])
        if !existing.isEmpty {
            accountId = existing
        } else {
            accountId = moneyAccounts(book).first { $0.type == "cash" || $0.type == "current" || $0.type == "savings" }?.id
                ?? moneyAccounts(book).first?.id ?? ""
        }
        if let acc = book.accounts.first(where: { $0.id == accountId }), acc.currency != "MILES" {
            currency = acc.currency
        }
    }

    private func save() {
        guard !accountId.isEmpty else { return }
        let amt = PadMath.resolve(amount)
        guard amt > 0 else { return }
        let today = TodayPage.dayKey(Date())
        let trip = RawDict.text(row["tripId"])
        let note = titleName
        let cat = RawDict.text(row["categoryId"])
        let aid = RawDict.text(row["id"])
        let linked = book.linkedTxnId(forAdhocId: aid)
        if !linked.isEmpty, book.transactions.contains(where: { $0.id == linked }) {
            // Already has a paired expense — mark paid, keep the one link (no second txn).
            book.updateTransaction(
                linked,
                amount: amt,
                date: today,
                note: note,
                categoryId: cat,
                accountId: accountId,
                currency: currency,
                tripId: trip,
                planned: false,
                adhoc: true
            )
        } else {
            book.addTransaction(
                type: "expense",
                amount: amt,
                accountId: accountId,
                toAccountId: "",
                categoryId: cat,
                date: today,
                note: note,
                tripId: trip,
                adhoc: true,
                planned: false,
                currency: currency,
                linkAdhocId: aid
            )
        }
        dismiss()
    }
}

/// Web wishlist ConvertSheet — choose expense now or hold as one-off.
struct WishlistConvertSheet: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    var row: [String: Any]
    @State private var dest: String = "choose" // choose | expense | hold
    @State private var categoryId = ""
    @State private var accountId = ""
    @State private var day = ""
    @State private var pickCat = false
    @State private var pickAccount = false

    private var itemName: String {
        let n = RawDict.text(row["name"])
        return n.isEmpty ? RawDict.text(row["label"]) : n
    }
    private var price: Double { RawDict.number(row["price"]) }
    private var currency: String {
        let c = RawDict.text(row["currency"], "HKD")
        return c.isEmpty ? "HKD" : c
    }

    var body: some View {
        Group {
            if dest == "choose" {
                chooseBody
            } else if dest == "hold" {
                holdBody
            } else {
                expenseBody
            }
        }
        .onAppear {
            day = TodayPage.dayKey(Date())
            categoryId = RawDict.text(row["categoryId"])
            accountId = moneyAccounts(book).first { $0.type == "cash" || $0.type == "current" || $0.type == "savings" }?.id
                ?? moneyAccounts(book).first?.id ?? ""
        }
        .sheet(isPresented: $pickCat) {
            CategoryPickPage(
                kind: "expense",
                selectedId: $categoryId,
                onCancel: { pickCat = false },
                onPicked: { _ in pickCat = false },
                showEdit: false
            )
            .background(Ink.background.ignoresSafeArea())
        }
        .sheet(isPresented: $pickAccount) {
            ComposerChoiceSheet(
                title: ComposerCopy.account,
                selectedId: accountId,
                groups: ComposerChoiceSheet.accountGroups(from: book),
                onCancel: { pickAccount = false },
                onSelect: { accountId = $0; pickAccount = false }
            )
        }
    }

    private var chooseBody: some View {
        ComposerEditorPage(
            title: Copy.zh ? "你想點用呢件？" : "Use this item as",
            onCancel: { dismiss() },
            onSave: nil
        ) {
            VStack(alignment: .leading, spacing: 4) {
                Text(itemName).font(.system(size: 17, weight: .semibold))
                Text(Copy.money(price, currency)).font(.system(size: 15)).foregroundStyle(Ink.muted).monospacedDigit()
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)

            Button {
                dest = "expense"
                pickCat = true
            } label: {
                Text(Copy.zh ? "轉成開支紀錄" : "Record as expense")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(Ink.accent)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(PressStyle())
            .padding(.horizontal, 16)

            Button { dest = "hold" } label: {
                Text(Copy.zh ? "預留為一次性" : "Hold as one-off")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Ink.foreground)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(Ink.elevated)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(PressStyle())
            .padding(.horizontal, 16)
            .padding(.top, 8)

            Text(Copy.zh
                 ? "計入嗰個月預算，唔會扣帳戶，直至你入帳。"
                 : "Counts against that month’s budget. No account is charged until you post it.")
                .font(.system(size: 12))
                .foregroundStyle(Ink.muted)
                .padding(.horizontal, 16)
                .padding(.top, 10)
        }
    }

    private var holdBody: some View {
        ComposerEditorPage(
            title: Copy.zh ? "預留為一次性" : "Hold as one-off",
            onCancel: { dest = "choose" },
            onSave: saveHold
        ) {
            ComposerLabeledRow(label: Copy.zh ? "項目" : "Item") {
                Text(itemName).foregroundStyle(Ink.foreground)
            }
            ComposerLabeledRow(label: Copy.zh ? "金額" : "Amount") {
                Text(Copy.money(price, currency)).monospacedDigit().foregroundStyle(Ink.foreground)
            }
            Button { pickCat = true } label: {
                ComposerLabeledRow(label: Copy.zh ? "分類" : "Category") {
                    HStack(spacing: 4) {
                        Text(categoryTitle).foregroundStyle(categoryId.isEmpty ? Ink.muted : Ink.foreground)
                        Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Ink.faint)
                    }
                }
            }
            .buttonStyle(PressStyle())
            Button { pickAccount = true } label: {
                ComposerLabeledRow(label: ComposerCopy.expectedAccount) {
                    HStack(spacing: 4) {
                        Text(accountTitle).foregroundStyle(accountId.isEmpty ? Ink.muted : Ink.foreground)
                        Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Ink.faint)
                    }
                }
            }
            .buttonStyle(PressStyle())
            ComposerDateField(day: $day, label: Copy.zh ? "日期" : "Date", minDay: TodayPage.dayKey(Date()))
            Text(Copy.zh
                 ? "可以揀本月或之後嘅月份。到時會喺預算頁嘅「本月一次性」出現。"
                 : "This month or a later month. It shows under Budget → One-offs for that month.")
                .font(.system(size: 12))
                .foregroundStyle(Ink.muted)
                .padding(.horizontal, 16)
                .padding(.top, 8)
        }
    }

    private var expenseBody: some View {
        ComposerEditorPage(
            title: Copy.zh ? "轉成開支紀錄" : "Record as expense",
            onCancel: { dest = "choose" },
            onSave: saveExpense
        ) {
            ComposerLabeledRow(label: Copy.zh ? "項目" : "Item") {
                Text(itemName).foregroundStyle(Ink.foreground)
            }
            ComposerLabeledRow(label: Copy.zh ? "金額" : "Amount") {
                Text(Copy.money(price, currency)).monospacedDigit().foregroundStyle(Ink.foreground)
            }
            Button { pickAccount = true } label: {
                ComposerLabeledRow(label: ComposerCopy.account) {
                    HStack(spacing: 4) {
                        Text(accountTitle).foregroundStyle(accountId.isEmpty ? Ink.muted : Ink.foreground)
                        Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Ink.faint)
                    }
                }
            }
            .buttonStyle(PressStyle())
            Button { pickCat = true } label: {
                ComposerLabeledRow(label: Copy.zh ? "分類" : "Category") {
                    HStack(spacing: 4) {
                        Text(categoryTitle).foregroundStyle(categoryId.isEmpty ? Ink.muted : Ink.foreground)
                        Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Ink.faint)
                    }
                }
            }
            .buttonStyle(PressStyle())
            ComposerDateField(day: $day, label: Copy.zh ? "日期" : "Date")
        }
    }

    private var categoryTitle: String {
        if categoryId.isEmpty { return ComposerCopy.pickCategory }
        return book.categories.first { $0.id == categoryId }.map { Copy.name($0.name, $0.nameZh) } ?? categoryId
    }
    private var accountTitle: String {
        if accountId.isEmpty { return Copy.zh ? "揀帳戶" : "Choose account" }
        return book.accounts.first { $0.id == accountId }.map { Copy.name($0.name, $0.nameZh) } ?? accountId
    }

    private func saveHold() {
        let today = TodayPage.dayKey(Date())
        var iso = day.count >= 10 ? String(day.prefix(10)) : today
        if iso < today { iso = today }
        let id = "a-" + String(Int(Date().timeIntervalSince1970 * 1000))
        var hold: [String: Any] = [
            "id": id,
            "label": itemName,
            "labelZh": itemName,
            "amount": price,
            "currency": currency,
            "month": String(iso.prefix(7)),
            "date": iso,
        ]
        if !categoryId.isEmpty { hold["categoryId"] = categoryId }
        if !accountId.isEmpty { hold["accountId"] = accountId }
        if let cards = row["priceCards"] { hold["priceCards"] = cards }
        if let cards = row["valueCards"] { hold["valueCards"] = cards }
        book.saveRow("adhocBudgets", hold)
        let wid = RawDict.text(row["id"])
        if !wid.isEmpty { book.deleteRow("wishlist", wid) }
        dismiss()
    }

    private func saveExpense() {
        guard !accountId.isEmpty else { return }
        let today = TodayPage.dayKey(Date())
        let iso = day.count >= 10 ? String(day.prefix(10)) : today
        book.addTransaction(
            type: "expense",
            amount: price,
            accountId: accountId,
            toAccountId: "",
            categoryId: categoryId,
            date: iso,
            note: itemName,
            adhoc: true,
            planned: false,
            currency: currency
        )
        let wid = RawDict.text(row["id"])
        if !wid.isEmpty { book.deleteRow("wishlist", wid) }
        dismiss()
    }
}

/// Lightweight wrapper so BudgetPage can present a raw wishlist/adhoc dict as a sheet item.
struct BagDictPick: Identifiable {
    var id: String
    var row: [String: Any]
}
