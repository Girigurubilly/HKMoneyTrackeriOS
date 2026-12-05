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
                RecordField(key: "nextDate", zh: "下次日期", en: "Next date", number: false),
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

struct RowPick: Identifiable { var id: String }

struct RecordEdit: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    var storeKey: String
    var rowId: String?
    @State private var values: [String: String] = [:]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(Copy.zh ? "取消" : "Cancel") { dismiss() }.foregroundStyle(Ink.accent)
                Spacer()
                Button(Copy.zh ? "儲存" : "Save") { save() }.foregroundStyle(Ink.accent)
            }
            .font(.system(size: 17, weight: .semibold))
            .padding(16)
            .background(Ink.elevated)
            ScrollView {
                Card {
                    ForEach(Array(Records.fields(storeKey).enumerated()), id: \.element.key) { index, field in
                        if index > 0 { Hairline() }
                        HStack {
                            Text(Copy.zh ? field.zh : field.en).foregroundStyle(Ink.muted).frame(width: 96, alignment: .leading)
                            TextField("", text: binding(field.key))
                                .multilineTextAlignment(.trailing)
                                .keyboardType(field.number ? .decimalPad : .default)
                                .foregroundStyle(Ink.foreground)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 48)
                    }
                }
                .padding(.top, 12)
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
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                }
            }
        }
        .background(Ink.background)
        .onAppear(perform: load)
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
        values = next
    }

    private func save() {
        var row: [String: Any] = book.rawRows(storeKey).first { string($0["id"]) == rowId } ?? [:]
        let id = rowId ?? UUID().uuidString
        row["id"] = id
        for field in Records.fields(storeKey) {
            let text = values[field.key] ?? ""
            if field.number { row[field.key] = Double(text.replacingOccurrences(of: ",", with: "")) ?? 0 }
            else { row[field.key] = text }
        }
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
