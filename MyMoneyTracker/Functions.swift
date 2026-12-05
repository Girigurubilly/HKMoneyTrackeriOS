import SwiftUI

struct RecordField {
    var key: String
    var zh: String
    var en: String
    var number: Bool
}

enum Records {
    static func fields(_ key: String) -> [RecordField] {
        switch key {
        case "recurring":
            return [
                RecordField(key: "label", zh: "名稱", en: "Name", number: false),
                RecordField(key: "labelZh", zh: "中文名", en: "Chinese name", number: false),
                RecordField(key: "type", zh: "類型", en: "Type", number: false),
                RecordField(key: "amount", zh: "金額", en: "Amount", number: true),
                RecordField(key: "currency", zh: "貨幣", en: "Currency", number: false),
                RecordField(key: "frequency", zh: "週期", en: "Frequency", number: false),
                RecordField(key: "chargedDay", zh: "扣帳日", en: "Charged day", number: true),
                RecordField(key: "nextDate", zh: "下次／錨點日期", en: "Next / anchor date", number: false),
            ]
        case "adhocBudgets":
            return [
                RecordField(key: "label", zh: "名稱", en: "Name", number: false),
                RecordField(key: "labelZh", zh: "中文名", en: "Chinese name", number: false),
                RecordField(key: "amount", zh: "金額", en: "Amount", number: true),
                RecordField(key: "currency", zh: "貨幣", en: "Currency", number: false),
                RecordField(key: "month", zh: "月份", en: "Month", number: false),
                RecordField(key: "date", zh: "日期", en: "Date", number: false),
            ]
        case "wishlist":
            return [
                RecordField(key: "name", zh: "名稱", en: "Name", number: false),
                RecordField(key: "price", zh: "價錢", en: "Price", number: true),
                RecordField(key: "currency", zh: "貨幣", en: "Currency", number: false),
                RecordField(key: "note", zh: "備註", en: "Note", number: false),
            ]
        case "holdings":
            return [
                RecordField(key: "symbol", zh: "代號", en: "Symbol", number: false),
                RecordField(key: "name", zh: "名稱", en: "Name", number: false),
                RecordField(key: "market", zh: "市場", en: "Market", number: false),
                RecordField(key: "quantity", zh: "數量", en: "Quantity", number: true),
                RecordField(key: "currency", zh: "貨幣", en: "Currency", number: false),
                RecordField(key: "lastPrice", zh: "現價", en: "Last price", number: true),
                RecordField(key: "avgCost", zh: "成本", en: "Average cost", number: true),
            ]
        case "deposits":
            return [
                RecordField(key: "bank", zh: "銀行", en: "Bank", number: false),
                RecordField(key: "amount", zh: "本金", en: "Principal", number: true),
                RecordField(key: "currency", zh: "貨幣", en: "Currency", number: false),
                RecordField(key: "rate", zh: "年利率", en: "Rate", number: true),
                RecordField(key: "startDate", zh: "開始", en: "Start", number: false),
                RecordField(key: "endDate", zh: "到期", en: "End", number: false),
                RecordField(key: "interest", zh: "利息", en: "Interest", number: true),
            ]
        case "retirementAccounts":
            return [
                RecordField(key: "name", zh: "名稱", en: "Name", number: false),
                RecordField(key: "type", zh: "類型", en: "Type", number: false),
                RecordField(key: "currency", zh: "貨幣", en: "Currency", number: false),
                RecordField(key: "currentBalance", zh: "結餘", en: "Balance", number: true),
                RecordField(key: "accessibleAge", zh: "可取年齡", en: "Access age", number: true),
                RecordField(key: "employeeContributionAmount", zh: "自己供款", en: "Your contribution", number: true),
                RecordField(key: "expectedAnnualReturnRate", zh: "預期回報", en: "Expected return", number: true),
            ]
        case "trips":
            return [
                RecordField(key: "name", zh: "名稱", en: "Name", number: false),
                RecordField(key: "nameZh", zh: "中文名", en: "Chinese name", number: false),
                RecordField(key: "destination", zh: "目的地", en: "Destination", number: false),
                RecordField(key: "start", zh: "開始", en: "Start", number: false),
                RecordField(key: "end", zh: "結束", en: "End", number: false),
                RecordField(key: "status", zh: "狀態", en: "Status", number: false),
                RecordField(key: "cashBudget", zh: "現金預算", en: "Cash budget", number: true),
            ]
        case "yearlyPlans":
            return [
                RecordField(key: "id", zh: "年份", en: "Year", number: false),
                RecordField(key: "salary", zh: "薪酬", en: "Salary", number: true),
                RecordField(key: "other", zh: "其他收入", en: "Other income", number: true),
                RecordField(key: "expense", zh: "開支", en: "Expense", number: true),
            ]
        case "mortgage":
            return [
                RecordField(key: "name", zh: "名稱", en: "Name", number: false),
                RecordField(key: "livingMode", zh: "居住", en: "Living", number: false),
                RecordField(key: "outstanding", zh: "尚欠", en: "Outstanding", number: true),
                RecordField(key: "original", zh: "原額", en: "Original", number: true),
                RecordField(key: "rate", zh: "利率", en: "Rate", number: true),
                RecordField(key: "paymentOverride", zh: "供款", en: "Installment", number: true),
                RecordField(key: "remainingMonths", zh: "尚餘月數", en: "Months left", number: true),
                RecordField(key: "paymentDay", zh: "供款日", en: "Payment day", number: true),
            ]
        default:
            return [
                RecordField(key: "name", zh: "名稱", en: "Name", number: false),
                RecordField(key: "nameZh", zh: "中文名", en: "Chinese name", number: false),
                RecordField(key: "amount", zh: "金額", en: "Amount", number: true),
            ]
        }
    }
}

struct RecordBrowser: View {
    @EnvironmentObject private var book: Book
    var storeKey: String
    @State private var editing: RowPick? = nil
    @State private var creating = false
    var body: some View {
        let _ = book.localeTick
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Spacer()
                Button { creating = true } label: {
                    Image(systemName: "plus").frame(width: 44, height: 44)
                }
                .foregroundStyle(Ink.accent)
            }
            .padding(.horizontal, 8)
            let rows = book.bag(storeKey)
            Card {
                if rows.isEmpty {
                    Text(Copy.zh ? "未有紀錄，按 + 新增" : "Nothing yet. Tap + to add.")
                        .foregroundStyle(Ink.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                }
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { Hairline() }
                    Button { editing = RowPick(id: row.id) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: icon).font(.system(size: 16)).foregroundStyle(Ink.accent).frame(width: 22)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.title).foregroundStyle(Ink.foreground).lineLimit(1)
                                if !row.detail.isEmpty { Text(row.detail).font(.system(size: 12)).foregroundStyle(Ink.muted).lineLimit(2) }
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.faint)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 56)
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .sheet(isPresented: $creating) { RecordEdit(storeKey: storeKey, rowId: nil) }
        .sheet(item: $editing) { pick in RecordEdit(storeKey: storeKey, rowId: pick.id) }
    }
    private var icon: String {
        switch storeKey {
        case "recurring": return "wallet.pass"
        case "adhocBudgets": return "calendar"
        case "wishlist": return "bag"
        case "holdings": return "chart.line.uptrend.xyaxis"
        case "retirementAccounts": return "building.columns"
        case "deposits": return "banknote"
        case "trips": return "airplane"
        case "mortgage": return "house"
        default: return "doc.text"
        }
    }
}

struct RegularsBoard: View {
    @EnvironmentObject private var book: Book
    @State private var editing: RowPick? = nil
    @State private var creating = false
    var body: some View {
        let _ = book.localeTick
        let rows = book.rawRows("recurring")
        let month = TodayPage.monthKey(Date())
        let income = sum(rows, "income", month)
        let expense = sum(rows, "expense", month)
        VStack(alignment: .leading, spacing: 12) {
            Card {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Copy.zh ? "本月固定收支" : "Regulars this month").font(.system(size: 12)).foregroundStyle(Ink.muted)
                    Text((income - expense >= 0 ? "+" : "−") + Copy.money(abs(income - expense), "HKD"))
                        .font(.system(size: 28, weight: .semibold)).monospacedDigit()
                        .foregroundStyle(income - expense >= 0 ? Ink.income : Ink.expense)
                }
                .padding(16)
                HStack {
                    VStack(alignment: .leading) {
                        Text(Copy.zh ? "收入" : "Income").font(.system(size: 12)).foregroundStyle(Ink.muted)
                        Text(Copy.money(income, "HKD")).foregroundStyle(Ink.income).fontWeight(.semibold)
                    }
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text(Copy.zh ? "支出" : "Expense").font(.system(size: 12)).foregroundStyle(Ink.muted)
                        Text(Copy.money(expense, "HKD")).foregroundStyle(Ink.expense).fontWeight(.semibold)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            HStack {
                Spacer()
                Button(Copy.zh ? "新增" : "Add") { creating = true }.foregroundStyle(Ink.accent).fontWeight(.semibold)
            }
            .padding(.horizontal, 20)
            group(Copy.zh ? "收入" : "Income", rows.filter { ($0["type"] as? String) == "income" })
            group(Copy.zh ? "支出" : "Expense", rows.filter { ($0["type"] as? String) != "income" && ($0["type"] as? String) != "transfer" })
            group(Copy.zh ? "轉帳" : "Transfer", rows.filter { ($0["type"] as? String) == "transfer" })
        }
        .sheet(isPresented: $creating) { RegularComposerSheet(rowId: nil) }
        .sheet(item: $editing) { pick in RegularComposerSheet(rowId: pick.id) }
    }
    private func group(_ title: String, _ rows: [[String: Any]]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
            Card {
                if rows.isEmpty {
                    Text(Copy.zh ? "未有" : "None").foregroundStyle(Ink.muted).padding(16)
                }
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    if index > 0 { Hairline() }
                    let today = TodayPage.dayKey(Date())
                    let month = String(today.prefix(7))
                    let dues = RegularsCalc.dueDatesInMonth(row, month: month)
                    let rid = string(row["id"])
                    let posted = !dues.isEmpty && dues.allSatisfy { iso in
                        RegularsCalc.isSettled(row: row, month: month, iso: iso, txs: book.transactions) { tid in
                            book.recurringId(for: tid)
                        }
                    }
                    let due = dues.contains { $0 <= today } && !posted
                    HStack(spacing: 0) {
                        Button { editing = RowPick(id: rid) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(Copy.name(string(row["label"]), string(row["labelZh"]))).foregroundStyle(Ink.foreground)
                                    HStack(spacing: 6) {
                                        Text(string(row["nextDate"]).isEmpty ? dues.first ?? "" : string(row["nextDate"]))
                                            .font(.system(size: 12)).foregroundStyle(Ink.muted)
                                        Text(posted ? (Copy.zh ? "已入帳" : "Posted") : (due ? (Copy.zh ? "到期未入" : "Due") : (Copy.zh ? "即將" : "Upcoming")))
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundStyle(posted ? Ink.income : (due ? Ink.watch : Ink.accent))
                                    }
                                }
                                Spacer()
                                Text(Copy.money(number(row["amount"]), string(row["currency"]).isEmpty ? "HKD" : string(row["currency"])))
                                    .fontWeight(.semibold).monospacedDigit()
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: 56)
                        }
                        .buttonStyle(PressStyle())
                        if due {
                            Button(Copy.zh ? "入帳" : "Post") { postRegular(row, dues: dues, today: today) }
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Ink.accent)
                                .padding(.horizontal, 12)
                        }
                    }
                }
            }
        }
    }
    private func postRegular(_ row: [String: Any], dues: [String], today: String) {
        let month = String(today.prefix(7))
        let when = dues.first { iso in
            iso <= today && !RegularsCalc.isSettled(row: row, month: month, iso: iso, txs: book.transactions) { book.recurringId(for: $0) }
        } ?? dues.first ?? today
        let type = string(row["type"]).isEmpty ? "expense" : string(row["type"])
        let account = string(row["accountId"]).isEmpty ? (book.accounts.first { !$0.hidden && $0.type != "miles" }?.id ?? "") : string(row["accountId"])
        let ccy = string(row["currency"])
        book.addTransaction(
            type: type,
            amount: number(row["amount"]),
            accountId: account,
            toAccountId: string(row["toAccountId"]),
            categoryId: string(row["categoryId"]),
            date: when,
            note: Copy.name(string(row["label"]), string(row["labelZh"])),
            planned: false,
            currency: ccy.isEmpty ? nil : ccy,
            recurringId: string(row["id"])
        )
    }
    private func sum(_ rows: [[String: Any]], _ type: String, _ month: String) -> Double {
        let parts = month.split(separator: "-").compactMap { Int($0) }
        guard parts.count >= 2 else { return 0 }
        return rows.filter { ($0["type"] as? String) == type }.reduce(0) { total, row in
            let times = RegularsCalc.occurrenceCount(row, year: parts[0], month0: parts[1] - 1)
            guard times > 0 else { return total }
            let ccy = string(row["currency"]).isEmpty ? "HKD" : string(row["currency"])
            return total + book.toHKD(number(row["amount"]), ccy) * Double(times)
        }
    }
    private func string(_ value: Any?) -> String {
        if let text = value as? String { return text }
        if let number = value as? NSNumber { return number.stringValue }
        return ""
    }
    private func number(_ value: Any?) -> Double {
        if let number = value as? NSNumber { return number.doubleValue }
        if let text = value as? String { return Double(text) ?? 0 }
        return 0
    }
}

struct AdhocBoard: View {
    @EnvironmentObject private var book: Book
    @State private var editing: RowPick? = nil
    @State private var editLockMonth = TodayPage.monthKey(Date())
    @State private var creating = false
    @State private var createLockMonth = TodayPage.monthKey(Date())
    @State private var posting: BagDictPick? = nil
    var body: some View {
        let today = TodayPage.dayKey(Date())
        let month = String(today.prefix(7))
        let rows = book.rawRows("adhocBudgets")
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button(Copy.zh ? "之後新增" : "Add later") {
                    createLockMonth = RegularsCalc.shiftMonth(month, by: 1)
                    creating = true
                }
                .foregroundStyle(Ink.accent)
                Spacer()
                Button(Copy.zh ? "本月新增" : "Add this month") {
                    createLockMonth = month
                    creating = true
                }
                .foregroundStyle(Ink.accent).fontWeight(.semibold)
            }
            .padding(.horizontal, 20)
            bucket(Copy.zh ? "本月" : "This month", rows.filter { when($0).hasPrefix(month) && $0["paidOn"] == nil })
            bucket(Copy.zh ? "之後" : "Later", rows.filter { when($0) > month + "-31" && $0["paidOn"] == nil })
            bucket(Copy.zh ? "已處理" : "Done", rows.filter { $0["paidOn"] != nil || when($0) < month + "-01" })
        }
        .sheet(isPresented: $creating) { AdhocComposerSheet(rowId: nil, lockMonth: createLockMonth) }
        .sheet(item: $editing) { pick in AdhocComposerSheet(rowId: pick.id, lockMonth: editLockMonth) }
        .sheet(item: $posting) { pick in PostAdhocSheet(row: pick.row) }
    }
    private func bucket(_ title: String, _ rows: [[String: Any]]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
            Card {
                if rows.isEmpty { Text(Copy.zh ? "未有" : "None").foregroundStyle(Ink.muted).padding(16) }
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    if index > 0 { Hairline() }
                    let id = text(row["id"])
                    let travel = book.isTravelAdhoc(row)
                    VStack(alignment: .leading, spacing: 8) {
                        Button {
                            editLockMonth = RawDict.adhocMonth(of: row)
                            editing = RowPick(id: id)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(Copy.name(text(row["label"]), text(row["labelZh"]))).foregroundStyle(Ink.foreground)
                                    Text(when(row)).font(.system(size: 12)).foregroundStyle(Ink.muted)
                                }
                                Spacer()
                                Text(Copy.money(num(row["amount"]), text(row["currency"]).isEmpty ? "HKD" : text(row["currency"]))).fontWeight(.semibold).monospacedDigit()
                            }
                        }
                        .buttonStyle(PressStyle())
                        if row["paidOn"] == nil {
                            HStack(spacing: 8) {
                                Button {
                                    posting = BagDictPick(id: id, row: row)
                                } label: {
                                    Text(Copy.zh ? "入帳" : "Post")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Ink.accent)
                                        .padding(.horizontal, 12)
                                        .frame(height: 32)
                                        .background(Ink.accent.opacity(0.12))
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(PressStyle())
                                if !travel {
                                    Button { toWishlist(row) } label: {
                                        Text(Copy.zh ? "願望清單" : "Wishlist")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(Ink.foreground)
                                            .padding(.horizontal, 12)
                                            .frame(height: 32)
                                            .background(Ink.elevated)
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(PressStyle())
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
            }
        }
    }
    private func toWishlist(_ row: [String: Any]) {
        let id = text(row["id"])
        guard !id.isEmpty else { return }
        let wid = "w-" + String(Int(Date().timeIntervalSince1970 * 1000))
        book.saveRow("wishlist", [
            "id": wid,
            "name": text(row["label"]),
            "nameZh": text(row["labelZh"]),
            "price": num(row["amount"]),
            "currency": text(row["currency"]).isEmpty ? "HKD" : text(row["currency"]),
            "categoryId": text(row["categoryId"]),
        ] as [String: Any])
        book.deleteRow("adhocBudgets", id)
    }
    private func when(_ row: [String: Any]) -> String {
        let date = text(row["date"])
        if !date.isEmpty { return date }
        return text(row["month"])
    }
    private func text(_ value: Any?) -> String { value as? String ?? (value as? NSNumber)?.stringValue ?? "" }
    private func num(_ value: Any?) -> Double { (value as? NSNumber)?.doubleValue ?? Double(text(value)) ?? 0 }
}

struct WishlistBoard: View {
    @EnvironmentObject private var book: Book
    @State private var editing: RowPick? = nil
    @State private var creating = false
    @State private var converting: BagDictPick? = nil
    var body: some View {
        let rows = book.rawRows("wishlist")
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Spacer()
                Button(Copy.zh ? "新增" : "Add") { creating = true }.foregroundStyle(Ink.accent).fontWeight(.semibold)
            }
            .padding(.horizontal, 20)
            Card {
                if rows.isEmpty { Text(Copy.zh ? "未有想買" : "Nothing saved").foregroundStyle(Ink.muted).padding(16) }
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    if index > 0 { Hairline() }
                    let id = text(row["id"])
                    HStack(spacing: 8) {
                        Button { editing = RowPick(id: id) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(text(row["name"]).isEmpty ? text(row["label"]) : text(row["name"])).foregroundStyle(Ink.foreground)
                                    Text(Copy.money(num(row["price"]), text(row["currency"]).isEmpty ? "HKD" : text(row["currency"])))
                                        .font(.system(size: 12)).foregroundStyle(Ink.muted).monospacedDigit()
                                }
                                Spacer(minLength: 0)
                            }
                        }
                        .buttonStyle(PressStyle())
                        Button {
                            converting = BagDictPick(id: id.isEmpty ? "w-\(index)" : id, row: row)
                        } label: {
                            Text(Copy.zh ? "轉成開支紀錄" : "Record as expense")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Ink.accent)
                                .padding(.horizontal, 10)
                                .frame(height: 36)
                                .background(Ink.accent.opacity(0.12))
                                .clipShape(Capsule())
                                .lineLimit(1)
                        }
                        .buttonStyle(PressStyle())
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
            }
        }
        .sheet(isPresented: $creating) { RecordEdit(storeKey: "wishlist", rowId: nil) }
        .sheet(item: $editing) { pick in RecordEdit(storeKey: "wishlist", rowId: pick.id) }
        .sheet(item: $converting) { pick in WishlistConvertSheet(row: pick.row) }
    }
    private func text(_ value: Any?) -> String { value as? String ?? (value as? NSNumber)?.stringValue ?? "" }
    private func num(_ value: Any?) -> Double { (value as? NSNumber)?.doubleValue ?? Double(text(value)) ?? 0 }
}

struct RowPick: Identifiable { var id: String }

struct RecordEdit: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    var storeKey: String
    var rowId: String?
    @State private var values: [String: String] = [:]
    @State private var active = ""
    @State private var openDate = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(Copy.zh ? "取消" : "Cancel") { dismiss() }.foregroundStyle(Ink.accent)
                Spacer()
                Text(title).font(.system(size: 17, weight: .semibold)).foregroundStyle(Ink.foreground)
                Spacer()
                Button(Copy.zh ? "儲存" : "Save") { save() }.foregroundStyle(Ink.accent)
            }
            .font(.system(size: 17))
            .padding(16)
            .background(Ink.elevated)
            ScrollView {
                if let key = amountKey {
                    Text(Copy.money(PadMath.resolve(values[key] ?? "0"), values["currency"] ?? "HKD"))
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .foregroundStyle((values[key] ?? "0") == "0" ? Ink.faint : Ink.foreground)
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                        .onTapGesture { active = key }
                }
                Card {
                    ForEach(Array(lines.enumerated()), id: \.element.key) { index, field in
                        if index > 0 { Hairline() }
                        line(field)
                    }
                }
                .padding(.top, 8)
                if storeKey == "recurring" || storeKey == "adhocBudgets" {
                    CategoryGrid(kind: (values["type"] ?? "expense") == "income" ? "income" : "expense", selected: binding("categoryId"))
                        .padding(.horizontal, 12)
                        .padding(.top, 8)
                }
                if rowId != nil {
                    Button(Copy.zh ? "刪除" : "Delete") {
                        if let rowId { book.deleteRow(storeKey, rowId) }
                        dismiss()
                    }
                    .foregroundStyle(Ink.expense)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(Ink.elevated)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(16)
                }
            }
            if !active.isEmpty {
                AmountKeypad(value: binding(active), currency: values["currency"] ?? "HKD", onCurrencyTap: { cycleCurrency() }, short: true)
            }
        }
        .background(Ink.background)
        .onAppear(perform: load)
    }

    private var title: String {
        switch storeKey {
        case "recurring": return Copy.zh ? "定期" : "Regular"
        case "adhocBudgets": return Copy.zh ? "一次性" : "One-off"
        case "wishlist": return Copy.zh ? "想買" : "Wishlist"
        case "holdings": return Copy.zh ? "持倉" : "Holding"
        case "deposits": return Copy.zh ? "定期存款" : "Deposit"
        case "retirementAccounts": return Copy.zh ? "退休帳戶" : "Retirement account"
        case "trips": return Copy.zh ? "旅程" : "Trip"
        case "mortgage": return Copy.zh ? "按揭" : "Mortgage"
        case "yearlyPlans": return Copy.zh ? "年度" : "Year"
        default: return Copy.zh ? "紀錄" : "Record"
        }
    }
    private var amountKey: String? {
        let fields = Records.fields(storeKey)
        let prefer = ["amount", "price", "cashBudget", "outstanding", "currentBalance", "salary", "lastPrice"]
        return prefer.first { key in fields.contains { $0.key == key && $0.number } }
    }
    private var lines: [RecordField] {
        Records.fields(storeKey).filter { $0.key != amountKey }
    }
    private func line(_ field: RecordField) -> some View {
        let choices = options(field.key)
        return VStack(spacing: 0) {
            if let choices {
                Menu {
                    ForEach(choices, id: \.0) { item in Button(item.1) { values[field.key] = item.0 } }
                } label: {
                    HStack {
                        Text(Copy.zh ? field.zh : field.en).foregroundStyle(Ink.foreground)
                        Spacer()
                        Text(choices.first { $0.0 == (values[field.key] ?? "") }?.1 ?? (values[field.key] ?? "")).foregroundStyle(Ink.accent)
                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 11)).foregroundStyle(Ink.faint)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)
                }
            } else if field.number {
                Button { active = field.key } label: {
                    HStack {
                        Text(Copy.zh ? field.zh : field.en).foregroundStyle(active == field.key ? Ink.accent : Ink.foreground)
                        Spacer()
                        Text(values[field.key] ?? "0").monospacedDigit().foregroundStyle(Ink.accent)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)
                }
                .buttonStyle(PressStyle())
            } else if isDate(field.key) {
                Button { openDate = openDate == field.key ? "" : field.key; active = "" } label: {
                    HStack {
                        Text(Copy.zh ? field.zh : field.en).foregroundStyle(Ink.foreground)
                        Spacer()
                        Text((values[field.key] ?? "").isEmpty ? (Copy.zh ? "選擇" : "Choose") : (values[field.key] ?? "")).foregroundStyle(Ink.accent)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)
                }
                .buttonStyle(PressStyle())
                if openDate == field.key {
                    MonthCalendar(month: String((values[field.key] ?? TodayPage.dayKey(Date())).prefix(7)), selected: values[field.key] ?? "", marks: []) { picked in
                        values[field.key] = field.key == "month" ? String(picked.prefix(7)) : picked
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)
                }
            } else {
                HStack {
                    Text(Copy.zh ? field.zh : field.en).foregroundStyle(Ink.foreground)
                    TextField("", text: binding(field.key), prompt: Text(Copy.zh ? "可留空" : "Optional").foregroundStyle(Ink.faint))
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(Ink.foreground)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 48)
            }
        }
    }
    private func options(_ key: String) -> [(String, String)]? {
        switch key {
        case "type" where storeKey == "recurring":
            return [("expense", Copy.zh ? "支出" : "Expense"), ("income", Copy.zh ? "收入" : "Income"), ("transfer", Copy.zh ? "轉帳" : "Transfer")]
        case "frequency":
            // New picks match live web: 每月 / 每季 / 每年. Keep weekly only when editing an existing weekly row.
            var opts = [("monthly", Copy.zh ? "每月" : "Monthly"), ("quarterly", Copy.zh ? "每季" : "Quarterly"), ("yearly", Copy.zh ? "每年" : "Yearly")]
            if (values["frequency"] ?? "") == "weekly" {
                opts.insert(("weekly", Copy.zh ? "每週" : "Weekly"), at: 0)
            }
            return opts
        case "currency":
            return [("HKD", "HKD"), ("USD", "USD"), ("CNY", "CNY"), ("JPY", "JPY"), ("EUR", "EUR"), ("GBP", "GBP")]
        case "status":
            return [("planning", Copy.zh ? "計劃" : "Planning"), ("booked", Copy.zh ? "已訂" : "Booked"), ("done", Copy.zh ? "完成" : "Done")]
        case "livingMode":
            return [("own-mortgage", Copy.zh ? "自住有按揭" : "Mortgage"), ("own-outright", Copy.zh ? "已供完" : "Owned"), ("rent", Copy.zh ? "租住" : "Rent"), ("other", Copy.zh ? "其他" : "Other")]
        default:
            return nil
        }
    }
    private func isDate(_ key: String) -> Bool {
        ["date", "nextDate", "start", "end", "startDate", "endDate", "month"].contains(key)
    }
    private func cycleCurrency() {
        let codes = ["HKD", "USD", "CNY", "JPY", "EUR", "GBP"]
        let current = values["currency"] ?? "HKD"
        let index = codes.firstIndex(of: current) ?? 0
        values["currency"] = codes[(index + 1) % codes.count]
    }

    private func binding(_ key: String) -> Binding<String> {
        Binding(get: { values[key] ?? "" }, set: { values[key] = $0 })
    }

    private func load() {
        let row = book.rawRows(storeKey).first { string($0["id"]) == rowId } ?? [:]
        var next: [String: String] = [:]
        for field in Records.fields(storeKey) {
            if let value = row[field.key] {
                next[field.key] = field.number ? plain(value) : string(value)
            } else if field.key == "currency" {
                next[field.key] = "HKD"
            } else if field.key == "type", storeKey == "recurring" {
                next[field.key] = "expense"
            } else if field.key == "frequency" {
                next[field.key] = "monthly"
            } else if field.key == "status" {
                next[field.key] = "planning"
            }
        }
        if let key = amountKey { active = key }
        values = next
        if values["categoryId"] == nil { values["categoryId"] = string(book.rawRows(storeKey).first { string($0["id"]) == rowId }?["categoryId"]) }
    }

    private func save() {
        var row: [String: Any] = book.rawRows(storeKey).first { string($0["id"]) == rowId } ?? [:]
        let id = rowId ?? UUID().uuidString
        row["id"] = id
        for field in Records.fields(storeKey) {
            let text = values[field.key] ?? ""
            if field.number { row[field.key] = PadMath.resolve(text) }
            else if !text.isEmpty { row[field.key] = text }
        }
        if let category = values["categoryId"], !category.isEmpty { row["categoryId"] = category }
        if storeKey == "holdings" {
            if row["source"] == nil { row["source"] = "manual" }
            if row["market"] == nil { row["market"] = "hk" }
        }
        if storeKey == "retirementAccounts" {
            if row["status"] == nil { row["status"] = "active" }
            if row["accessRule"] == nil { row["accessRule"] = "age_based" }
            if row["contributionFrequency"] == nil { row["contributionFrequency"] = "monthly" }
            if row["withdrawalStrategy"] == nil { row["withdrawalStrategy"] = "do_not_use_in_projection" }
        }
        if storeKey == "recurring" {
            let freq = string(row["frequency"]).isEmpty ? "monthly" : string(row["frequency"])
            row["frequency"] = freq
            let day = Int(PadMath.resolve(values["chargedDay"] ?? "1"))
            let clamped = max(1, min(31, day == 0 ? RegularsCalc.chargedDay(of: row) : day))
            row["chargedDay"] = clamped
            let anchor: Int
            if let next = row["nextDate"] as? String, next.count >= 7, let m = Int(next.dropFirst(5).prefix(2)) {
                anchor = m - 1
            } else {
                anchor = max(0, (Int(TodayPage.monthKey(Date()).suffix(2)) ?? 1) - 1)
            }
            let today = TodayPage.dayKey(Date())
            row["nextDate"] = RegularsCalc.nextDate(frequency: freq, chargedDay: clamped, anchorMonth0: anchor, today: today)
        }
        book.saveRow(storeKey, row)
        dismiss()
    }

    private func string(_ value: Any?) -> String {
        if let text = value as? String { return text }
        if let number = value as? NSNumber { return number.stringValue }
        return ""
    }
    private func plain(_ value: Any) -> String {
        if let number = value as? NSNumber {
            let raw = number.doubleValue
            return raw == raw.rounded() ? String(Int(raw)) : String(raw)
        }
        return string(value)
    }
}
