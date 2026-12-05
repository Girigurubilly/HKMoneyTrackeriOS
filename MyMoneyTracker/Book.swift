import Foundation

struct Account: Identifiable, Hashable {
    var id: String
    var name: String
    var nameZh: String
    var type: String
    var currency: String
    var balance: Double
    var includeInNetWorth: Bool
    var group: String
    var hidden: Bool
    var sortOrder: Int
}

struct Txn: Identifiable, Hashable {
    var id: String
    var type: String
    var amount: Double
    var currency: String
    var accountId: String
    var toAccountId: String
    var categoryId: String
    var date: String
    var payee: String
    var payeeZh: String
    var note: String
    var planned: Bool
}

struct Cat: Identifiable, Hashable {
    var id: String
    var name: String
    var nameZh: String
    var kind: String
    var parentId: String
    var sortOrder: Int
}

struct Cap: Identifiable, Hashable {
    var id: String
    var label: String
    var labelZh: String
    var categoryId: String
    var monthly: Double
    var sortOrder: Int
}

enum Copy {
    static var zh: Bool { Locale.preferredLanguages.first?.hasPrefix("zh") == true }
    static func name(_ en: String, _ z: String) -> String {
        if zh, !z.isEmpty { return z }
        return en.isEmpty ? z : en
    }
    static func money(_ n: Double, _ ccy: String) -> String {
        if ccy == "MILES" {
            return zh ? "\(Int(n.rounded())) 里" : "\(Int(n.rounded())) mi"
        }
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.currencyCode = ccy.isEmpty ? "HKD" : ccy
        f.maximumFractionDigits = ccy == "JPY" ? 0 : 2
        return f.string(from: NSNumber(value: n)) ?? String(format: "%.2f", n)
    }
    static let groups = ["cash", "credit", "assets", "housing", "loyalty"]
    static func groupTitle(_ id: String) -> String {
        switch id {
        case "cash": return zh ? "現金" : "Cash"
        case "credit": return zh ? "信貸" : "Credit"
        case "assets": return zh ? "投資" : "Investments"
        case "housing": return zh ? "物業" : "Housing"
        case "loyalty": return zh ? "里數" : "Miles"
        default: return id
        }
    }
    static func defaultType(_ group: String) -> String {
        switch group {
        case "credit": return "credit"
        case "assets": return "investment"
        case "housing": return "property"
        case "loyalty": return "miles"
        default: return "current"
        }
    }
    static func groupFor(_ type: String) -> String {
        switch type {
        case "credit", "loan": return "credit"
        case "investment", "mpf", "other_asset": return "assets"
        case "property", "mortgage": return "housing"
        case "miles": return "loyalty"
        default: return "cash"
        }
    }
}

final class Book: ObservableObject {
    @Published var accounts: [Account] = []
    @Published var transactions: [Txn] = []
    @Published var categories: [Cat] = []
    @Published var budgets: [Cap] = []
    @Published var rates: [String: Double] = [:]
    @Published var ready = false
    @Published var icloudOn = false
    @Published var status = ""

    private var snapshot: [String: Any] = ["schemaVersion": 3]
    private var accountRaw: [String: [String: Any]] = [:]
    private var txnRaw: [String: [String: Any]] = [:]
    private var catRaw: [String: [String: Any]] = [:]
    private var budgetRaw: [String: [String: Any]] = [:]
    private let queue = DispatchQueue(label: "hk.giriguru.book")

    func bootstrap() {
        queue.async {
            if LedgerStore.localFileExists() {
                self.publish(LedgerStore.load())
                return
            }
            BookMigrator.importWebBook { dump in
                self.queue.async {
                    if let dump, self.ingestDump(dump) {
                        _ = LedgerStore.save(snapshot: self.snapshot, icloud: false)
                        self.publish(LedgerStore.load())
                    } else {
                        self.publish(LedgerStore.load())
                    }
                }
            }
        }
    }

    func reloadFromCloud() {
        queue.async { self.publish(LedgerStore.load()) }
    }

    func backupNow() {
        queue.async {
            let result = LedgerStore.save(snapshot: self.snapshot, icloud: true)
            DispatchQueue.main.async {
                self.icloudOn = result.icloud
                self.status = Self.message(result)
            }
        }
    }

    func addAccount(name: String, type: String, currency: String, balance: Double) {
        let id = UUID().uuidString
        let group = Copy.groupFor(type)
        let order = (accounts.filter { Copy.groupFor($0.type) == group }.map(\.sortOrder).max() ?? -1) + 1
        let row = Account(id: id, name: name, nameZh: name, type: type, currency: currency, balance: balance, includeInNetWorth: type != "miles", group: group, hidden: false, sortOrder: order)
        accounts.append(row)
        accountRaw[id] = [:]
        persist()
    }

    func deleteAccount(_ id: String) -> Bool {
        if transactions.contains(where: { $0.accountId == id || $0.toAccountId == id }) { return false }
        accounts.removeAll { $0.id == id }
        accountRaw[id] = nil
        persist()
        return true
    }

    func place(_ id: String, before: String?, group: String) {
        guard let current = accounts.first(where: { $0.id == id }) else { return }
        let oldGroup = Copy.groupFor(current.type)
        var row = current
        let staying = oldGroup == group
        if !staying {
            row.group = group
            row.type = Copy.defaultType(group)
            if row.type == "miles" {
                row.currency = "MILES"
                row.includeInNetWorth = false
            } else if row.currency == "MILES" {
                row.currency = "HKD"
            }
        }
        var dest = accounts.filter { $0.id != id && Copy.groupFor($0.type) == group }.sorted { $0.sortOrder < $1.sortOrder }
        let at = before.flatMap { marker in dest.firstIndex { $0.id == marker } } ?? dest.count
        dest.insert(row, at: min(max(0, at), dest.count))
        for (i, item) in dest.enumerated() {
            guard let idx = accounts.firstIndex(where: { $0.id == item.id }) else { continue }
            if item.id == id { accounts[idx] = row }
            accounts[idx].sortOrder = i
        }
        if !staying {
            let leftovers = accounts.filter { $0.id != id && Copy.groupFor($0.type) == oldGroup }.sorted { $0.sortOrder < $1.sortOrder }
            for (i, item) in leftovers.enumerated() {
                if let idx = accounts.firstIndex(where: { $0.id == item.id }) { accounts[idx].sortOrder = i }
            }
        }
        persist()
    }

    func reorder(group: String, ids: [String]) {
        for (i, id) in ids.enumerated() {
            if let idx = accounts.firstIndex(where: { $0.id == id }) { accounts[idx].sortOrder = i }
        }
        persist()
    }

    func reorderBudgets(_ ids: [String]) {
        for (i, id) in ids.enumerated() {
            if let idx = budgets.firstIndex(where: { $0.id == id }) { budgets[idx].sortOrder = i }
        }
        persist()
    }

    func setMonthCap(_ value: Double) {
        if let idx = budgets.firstIndex(where: { $0.id == "b-month-total" }) {
            budgets[idx].monthly = value
        } else {
            budgets.append(Cap(id: "b-month-total", label: "Month", labelZh: "本月", categoryId: "", monthly: value, sortOrder: -1))
        }
        persist()
    }

    func addTransaction(type: String, amount: Double, accountId: String, toAccountId: String, categoryId: String, date: String, note: String) {
        let id = UUID().uuidString
        let acct = accounts.first { $0.id == accountId }
        let ccy = acct?.currency ?? "HKD"
        let tx = Txn(id: id, type: type, amount: amount, currency: ccy, accountId: accountId, toAccountId: toAccountId, categoryId: categoryId, date: date, payee: note, payeeZh: note, note: note, planned: false)
        transactions.insert(tx, at: 0)
        txnRaw[id] = ["createdAt": ISO8601DateFormatter().string(from: Date())]
        apply(tx, sign: 1)
        persist()
    }

    func deleteTransaction(_ id: String) {
        guard let tx = transactions.first(where: { $0.id == id }) else { return }
        apply(tx, sign: -1)
        transactions.removeAll { $0.id == id }
        txnRaw[id] = nil
        persist()
    }

    var monthCap: Double { budgets.first { $0.id == "b-month-total" }?.monthly ?? 0 }

    func spent(in month: String, category: String? = nil) -> Double {
        transactions.reduce(0) { sum, tx in
            guard !tx.planned, tx.type == "expense", tx.date.hasPrefix(month) else { return sum }
            if let category, tx.categoryId != category { return sum }
            return sum + toHKD(tx.amount, tx.currency)
        }
    }

    func income(in month: String) -> Double {
        transactions.reduce(0) { sum, tx in
            guard !tx.planned, tx.type == "income", tx.date.hasPrefix(month) else { return sum }
            return sum + toHKD(tx.amount, tx.currency)
        }
    }

    func netWorth() -> Double {
        accounts.reduce(0) { sum, a in
            guard a.includeInNetWorth, a.type != "miles", a.currency != "MILES" else { return sum }
            return sum + toHKD(a.balance, a.currency)
        }
    }

    func toHKD(_ amount: Double, _ ccy: String) -> Double {
        if ccy == "HKD" || ccy == "MILES" || ccy.isEmpty { return amount }
        return amount * (rates[ccy] ?? 1)
    }

    private func apply(_ tx: Txn, sign: Double) {
        let amt = abs(tx.amount) * sign
        func bump(_ id: String, _ delta: Double) {
            guard let i = accounts.firstIndex(where: { $0.id == id }) else { return }
            accounts[i].balance += delta
        }
        if tx.type == "expense" { bump(tx.accountId, -amt) }
        else if tx.type == "income" { bump(tx.accountId, amt) }
        else if tx.type == "transfer" {
            bump(tx.accountId, -amt)
            if !tx.toAccountId.isEmpty {
                let dest = accounts.first { $0.id == tx.toAccountId }
                let debt = dest?.type == "credit" || dest?.type == "loan" || dest?.type == "mortgage"
                if debt, let bal = dest?.balance {
                    bump(tx.toAccountId, bal > 0 ? -amt : amt)
                } else {
                    bump(tx.toAccountId, amt)
                }
            }
        }
    }

    private func persist() {
        writeSnapshot()
        let snap = snapshot
        queue.async {
            let result = LedgerStore.save(snapshot: snap, icloud: LedgerStore.cloudAllowed)
            DispatchQueue.main.async {
                self.icloudOn = result.icloud
                if result.reason == "write-failed" || result.reason == "signed-out" || result.reason == "no-container" {
                    self.status = Self.message(result)
                }
            }
        }
    }

    private func publish(_ result: LedgerStore.Result) {
        if let obj = result.snapshot as? [String: Any] { applySnapshot(obj) }
        DispatchQueue.main.async {
            self.ready = true
            self.icloudOn = result.icloud
            self.status = ""
        }
    }

    private func ingestDump(_ dump: [String: Any]) -> Bool {
        let accounts = dump["accounts"] as? [[String: Any]] ?? []
        let txs = dump["transactions"] as? [[String: Any]] ?? []
        if accounts.isEmpty && txs.isEmpty { return false }
        var snap: [String: Any] = [:]
        let lists = ["accounts", "categories", "transactions", "recurring", "budgets", "trips", "goals", "allowances", "oneOffs", "fxRates", "snapshots", "adhocBudgets", "deposits", "promoSavings", "yearlyPlans", "wishlist", "holdings", "retirementAccounts", "retirementAssetAccess"]
        for key in lists { snap[key] = dump[key] ?? [] }
        snap["mortgage"] = dump["mortgage"] ?? []
        snap["retirement"] = dump["retirement"] ?? []
        snap["lifePlan"] = dump["lifePlans"] ?? dump["lifePlan"] ?? []
        if let meta = (dump["meta"] as? [[String: Any]])?.first(where: { ($0["key"] as? String) == "settings" }) ?? (dump["meta"] as? [[String: Any]])?.first {
            snap["schemaVersion"] = meta["schemaVersion"] ?? 3
            snap["annualTravelBudget"] = meta["annualTravelBudget"] ?? 0
            snap["defaultCurrency"] = meta["defaultCurrency"] ?? "HKD"
            snap["budgetTargetMode"] = meta["budgetTargetMode"] as Any
            snap["depositCategoryId"] = meta["depositCategoryId"] as Any
            snap["lastFxSyncAt"] = meta["lastFxSyncAt"] as Any
        } else {
            snap["schemaVersion"] = 3
        }
        applySnapshot(snap)
        return true
    }

    private func applySnapshot(_ obj: [String: Any]) {
        snapshot = obj
        let acc = (obj["accounts"] as? [[String: Any]] ?? []).map { dict -> Account in
            let id = str(dict["id"])
            accountRaw[id] = dict
            return Account(id: id, name: str(dict["name"]), nameZh: str(dict["nameZh"]), type: str(dict["type"]), currency: str(dict["currency"], "HKD"), balance: num(dict["balance"]), includeInNetWorth: dict["includeInNetWorth"] as? Bool ?? true, group: str(dict["group"], Copy.groupFor(str(dict["type"]))), hidden: dict["hidden"] as? Bool ?? false, sortOrder: Int(num(dict["sortOrder"])))
        }
        let txs = (obj["transactions"] as? [[String: Any]] ?? []).map { dict -> Txn in
            let id = str(dict["id"])
            txnRaw[id] = dict
            return Txn(id: id, type: str(dict["type"]), amount: num(dict["amount"]), currency: str(dict["currency"], "HKD"), accountId: str(dict["accountId"]), toAccountId: str(dict["toAccountId"]), categoryId: str(dict["categoryId"]), date: str(dict["date"]), payee: str(dict["payee"]), payeeZh: str(dict["payeeZh"]), note: str(dict["note"]), planned: dict["planned"] as? Bool ?? false)
        }
        let cats = (obj["categories"] as? [[String: Any]] ?? []).map { dict -> Cat in
            let id = str(dict["id"])
            catRaw[id] = dict
            return Cat(id: id, name: str(dict["name"]), nameZh: str(dict["nameZh"]), kind: str(dict["kind"]), parentId: str(dict["parentId"]), sortOrder: Int(num(dict["sortOrder"])))
        }
        let caps = (obj["budgets"] as? [[String: Any]] ?? []).map { dict -> Cap in
            let id = str(dict["id"])
            budgetRaw[id] = dict
            return Cap(id: id, label: str(dict["label"]), labelZh: str(dict["labelZh"]), categoryId: str(dict["categoryId"]), monthly: num(dict["monthly"]), sortOrder: Int(num(dict["sortOrder"], 1_000_000)))
        }
        var fx: [String: Double] = [:]
        for row in obj["fxRates"] as? [[String: Any]] ?? [] {
            let c = str(row["currency"])
            if !c.isEmpty { fx[c] = num(row["perHkd"], 1) }
        }
        DispatchQueue.main.async {
            self.accounts = acc
            self.transactions = txs
            self.categories = cats
            self.budgets = caps
            self.rates = fx
        }
    }

    private func writeSnapshot() {
        snapshot["schemaVersion"] = snapshot["schemaVersion"] ?? 3
        snapshot["accounts"] = accounts.map { a -> [String: Any] in
            var d = accountRaw[a.id] ?? [:]
            d["id"] = a.id
            d["name"] = a.name
            d["nameZh"] = a.nameZh
            d["type"] = a.type
            d["currency"] = a.currency
            d["balance"] = a.balance
            d["includeInNetWorth"] = a.includeInNetWorth
            d["group"] = a.group
            d["hidden"] = a.hidden
            d["sortOrder"] = a.sortOrder
            return d
        }
        snapshot["transactions"] = transactions.map { t -> [String: Any] in
            var d = txnRaw[t.id] ?? [:]
            d["id"] = t.id
            d["type"] = t.type
            d["amount"] = t.amount
            d["currency"] = t.currency
            d["accountId"] = t.accountId
            if t.toAccountId.isEmpty { d.removeValue(forKey: "toAccountId") } else { d["toAccountId"] = t.toAccountId }
            if t.categoryId.isEmpty { d.removeValue(forKey: "categoryId") } else { d["categoryId"] = t.categoryId }
            d["date"] = t.date
            d["payee"] = t.payee
            d["payeeZh"] = t.payeeZh
            d["note"] = t.note
            d["planned"] = t.planned
            return d
        }
        snapshot["categories"] = categories.map { c -> [String: Any] in
            var d = catRaw[c.id] ?? [:]
            d["id"] = c.id
            d["name"] = c.name
            d["nameZh"] = c.nameZh
            d["kind"] = c.kind
            if !c.parentId.isEmpty { d["parentId"] = c.parentId }
            d["sortOrder"] = c.sortOrder
            return d
        }
        snapshot["budgets"] = budgets.map { b -> [String: Any] in
            var d = budgetRaw[b.id] ?? [:]
            d["id"] = b.id
            d["label"] = b.label
            d["labelZh"] = b.labelZh
            d["categoryId"] = b.categoryId
            d["monthly"] = b.monthly
            d["sortOrder"] = b.sortOrder
            return d
        }
    }

    private static func message(_ result: LedgerStore.Result) -> String {
        let zh = Copy.zh
        switch result.reason {
        case "ok": return zh ? "已備份到 iCloud" : "Backed up to iCloud"
        case "signed-out": return zh ? "未登入 iCloud。請到「設定」登入。" : "Not signed in to iCloud. Sign in from Settings."
        case "no-container": return zh ? "未開到 iCloud 容器。請用付費開發者帳號重新簽名。" : "iCloud container is unavailable. Sign with a paid developer account."
        case "write-failed": return zh ? "iCloud 寫入失敗（\(result.detail ?? "")）" : "iCloud write failed (\(result.detail ?? ""))"
        case "needs-access", "denied": return zh ? "未允許 iCloud" : "iCloud access is off"
        default: return ""
        }
    }

    private func str(_ value: Any?, _ fallback: String = "") -> String {
        if let s = value as? String { return s }
        if let n = value as? NSNumber { return n.stringValue }
        return fallback
    }
    private func num(_ value: Any?, _ fallback: Double = 0) -> Double {
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String, let n = Double(s) { return n }
        return fallback
    }
}
