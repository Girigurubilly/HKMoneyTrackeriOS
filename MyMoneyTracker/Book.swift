import Foundation

struct Account: Identifiable, Hashable {
    var id, name, nameZh, type, currency, group: String
    var balance: Double
    var includeInNetWorth: Bool
    var hidden: Bool
    var sortOrder: Int
}

struct Txn: Identifiable, Hashable {
    var id, type, currency, accountId, toAccountId, categoryId, date, payee, payeeZh, note: String
    var amount: Double
    var planned: Bool
}

struct Cat: Identifiable, Hashable {
    var id, name, nameZh, kind, parentId: String
    var sortOrder: Int
}

struct Cap: Identifiable, Hashable {
    var id, label, labelZh, categoryId: String
    var monthly: Double
    var sortOrder: Int
}

struct Trip: Identifiable, Hashable {
    var id, name, nameZh, start, end: String
    var cashBudget: Double
}

struct BagRow: Identifiable, Hashable {
    var id, title, detail: String
}

final class Book: ObservableObject {
    @Published var accounts: [Account] = []
    @Published var transactions: [Txn] = []
    @Published var categories: [Cat] = []
    @Published var budgets: [Cap] = []
    @Published var trips: [Trip] = []
    @Published var rates: [String: Double] = [:]
    @Published var ready = false
    @Published var icloudOn = false
    @Published var status = ""
    @Published var localeTick = 0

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
                    }
                    self.publish(LedgerStore.load())
                }
            }
        }
    }

    func reloadFromCloud() { queue.async { self.publish(LedgerStore.load()) } }

    func backupNow() {
        queue.async {
            let result = LedgerStore.save(snapshot: self.snapshot, icloud: true)
            DispatchQueue.main.async {
                self.icloudOn = result.icloud
                self.status = Self.message(result)
            }
        }
    }

    func flipLocale() {
        Copy.toggleLocale()
        localeTick += 1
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
            guard a.includeInNetWorth, a.currency != "MILES" else { return sum }
            return sum + toHKD(a.balance, a.currency)
        }
    }

    func toHKD(_ amount: Double, _ ccy: String) -> Double {
        if ccy == "HKD" || ccy == "MILES" || ccy.isEmpty { return amount }
        return amount * (rates[ccy] ?? 1)
    }

    func bag(_ key: String) -> [BagRow] {
        let rows = snapshot[key] as? [[String: Any]] ?? []
        return rows.enumerated().map { index, dict in
            let id = str(dict["id"]).isEmpty ? "\(key)-\(index)" : str(dict["id"])
            let title = Copy.name(
                str(dict["name"], str(dict["label"], str(dict["symbol"], str(dict["bank"], str(dict["title"]))))),
                str(dict["nameZh"], str(dict["labelZh"], str(dict["titleZh"])))
            )
            let amount = dict["amount"] ?? dict["balance"] ?? dict["monthly"] ?? dict["value"] ?? dict["shares"]
            let detailBits = [str(dict["currency"]), str(dict["market"]), str(dict["start"]), str(dict["endDate"]), str(dict["frequency"])].filter { !$0.isEmpty }
            var detail = detailBits.joined(separator: " · ")
            if let amount { detail = (detail.isEmpty ? "" : detail + " · ") + Copy.money(num(amount), str(dict["currency"], "HKD")) }
            return BagRow(id: id, title: title.isEmpty ? id : title, detail: detail)
        }
    }

    func rawRows(_ key: String) -> [[String: Any]] {
        if key == "mortgage", let one = snapshot[key] as? [String: Any], !(snapshot[key] is [[String: Any]]) {
            return [one]
        }
        return snapshot[key] as? [[String: Any]] ?? []
    }

    func saveRow(_ key: String, _ row: [String: Any]) {
        let id = str(row["id"])
        guard !id.isEmpty else { return }
        if key == "mortgage", snapshot[key] != nil, !(snapshot[key] is [[String: Any]]) {
            snapshot[key] = row
            persist()
            return
        }
        var rows = rawRows(key)
        if let index = rows.firstIndex(where: { str($0["id"]) == id || (key == "fxRates" && str($0["currency"]) == str(row["currency"])) }) {
            var merged = rows[index]
            for (field, value) in row { merged[field] = value }
            rows[index] = merged
        } else {
            rows.append(row)
        }
        snapshot[key] = rows
        if key == "trips" { reloadTrips() }
        if key == "fxRates" { reloadRates() }
        persist()
    }

    func deleteRow(_ key: String, _ id: String) {
        snapshot[key] = rawRows(key).filter { str($0["id"]) != id }
        if key == "trips" { reloadTrips() }
        persist()
    }

    func updateAccount(_ id: String, name: String, balance: Double, include: Bool) {
        guard let index = accounts.firstIndex(where: { $0.id == id }) else { return }
        accounts[index].name = name
        accounts[index].nameZh = name
        accounts[index].balance = balance
        accounts[index].includeInNetWorth = include
        persist()
    }

    func updateTransaction(_ id: String, amount: Double, date: String, note: String, categoryId: String) {
        guard let index = transactions.firstIndex(where: { $0.id == id }) else { return }
        apply(transactions[index], sign: -1)
        transactions[index].amount = amount
        transactions[index].date = date
        transactions[index].note = note
        transactions[index].payee = note
        transactions[index].payeeZh = note
        transactions[index].categoryId = categoryId
        apply(transactions[index], sign: 1)
        persist()
    }

    func saveCategory(id: String?, name: String, kind: String, parentId: String, icon: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        if let id, let index = categories.firstIndex(where: { $0.id == id }) {
            categories[index].name = trimmed
            categories[index].nameZh = trimmed
            categories[index].kind = kind
            categories[index].parentId = parentId
            var raw = catRaw[id] ?? [:]
            raw["id"] = id
            raw["name"] = trimmed
            raw["nameZh"] = trimmed
            raw["kind"] = kind
            raw["icon"] = icon
            if parentId.isEmpty { raw.removeValue(forKey: "parentId") } else { raw["parentId"] = parentId }
            catRaw[id] = raw
        } else {
            let newId = UUID().uuidString
            let order = (categories.map(\.sortOrder).max() ?? 0) + 1
            categories.append(Cat(id: newId, name: trimmed, nameZh: trimmed, kind: kind, parentId: parentId, sortOrder: order))
            var raw: [String: Any] = ["id": newId, "name": trimmed, "nameZh": trimmed, "kind": kind, "icon": icon, "sortOrder": order]
            if !parentId.isEmpty { raw["parentId"] = parentId }
            catRaw[newId] = raw
        }
        persist()
    }

    func addCategory(name: String, kind: String) {
        let id = UUID().uuidString
        let order = (categories.map(\.sortOrder).max() ?? 0) + 1
        categories.append(Cat(id: id, name: name, nameZh: name, kind: kind, parentId: "", sortOrder: order))
        catRaw[id] = [:]
        persist()
    }

    func addBudget(categoryId: String, monthly: Double) {
        let id = UUID().uuidString
        let order = (budgets.map(\.sortOrder).max() ?? 0) + 1
        let cat = categories.first { $0.id == categoryId }
        budgets.append(Cap(id: id, label: cat?.name ?? "", labelZh: cat?.nameZh ?? "", categoryId: categoryId, monthly: monthly, sortOrder: order))
        budgetRaw[id] = [:]
        persist()
    }

    private func reloadTrips() {
        trips = rawRows("trips").map { dict in
            Trip(id: str(dict["id"]), name: str(dict["name"]), nameZh: str(dict["nameZh"]), start: str(dict["start"]), end: str(dict["end"]), cashBudget: num(dict["cashBudget"]))
        }
    }

    private func reloadRates() {
        var fx: [String: Double] = [:]
        for row in rawRows("fxRates") {
            let code = str(row["currency"])
            if !code.isEmpty { fx[code] = num(row["perHkd"], 1) }
        }
        rates = fx
    }

    func categoryIcon(_ id: String) -> String { str(catRaw[id]?["icon"]) }
    func tripId(of txId: String) -> String { str(txnRaw[txId]?["tripId"]) }
    func linkTrip(_ txId: String, _ trip: String) {
        var raw = txnRaw[txId] ?? [:]
        if trip.isEmpty { raw.removeValue(forKey: "tripId") } else { raw["tripId"] = trip }
        txnRaw[txId] = raw
        persist()
    }

    func addAccount(name: String, type: String, currency: String, balance: Double) {
        let id = UUID().uuidString
        let group = Copy.groupFor(type)
        let order = (accounts.filter { Copy.groupFor($0.type) == group }.map(\.sortOrder).max() ?? -1) + 1
        accounts.append(Account(id: id, name: name, nameZh: name, type: type, currency: currency, group: group, balance: balance, includeInNetWorth: type != "miles", hidden: false, sortOrder: order))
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
                row.includeInNetWorth = true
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
            for (i, item) in accounts.filter({ $0.id != id && Copy.groupFor($0.type) == oldGroup }).sorted(by: { $0.sortOrder < $1.sortOrder }).enumerated() {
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

    func addTransaction(type: String, amount: Double, accountId: String, toAccountId: String, categoryId: String, date: String, note: String, tripId: String = "", adhoc: Bool = false) {
        let id = UUID().uuidString
        let ccy = accounts.first { $0.id == accountId }?.currency ?? "HKD"
        let label = note.isEmpty ? categories.first { $0.id == categoryId }.map { Copy.name($0.name, $0.nameZh) } ?? "" : note
        let tx = Txn(id: id, type: type, currency: ccy, accountId: accountId, toAccountId: toAccountId, categoryId: categoryId, date: date, payee: label, payeeZh: label, note: note, amount: amount, planned: false)
        transactions.insert(tx, at: 0)
        var raw: [String: Any] = ["createdAt": ISO8601DateFormatter().string(from: Date())]
        if !tripId.isEmpty { raw["tripId"] = tripId }
        if adhoc { raw["adhoc"] = true }
        txnRaw[id] = raw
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
                if debt, let bal = dest?.balance { bump(tx.toAccountId, bal > 0 ? -amt : amt) }
                else { bump(tx.toAccountId, amt) }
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
                if ["write-failed", "signed-out", "no-container"].contains(result.reason) { self.status = Self.message(result) }
            }
        }
    }

    private func publish(_ result: LedgerStore.Result) {
        if let obj = result.snapshot as? [String: Any] { applySnapshot(obj) }
        DispatchQueue.main.async {
            self.ready = true
            self.icloudOn = result.icloud
        }
    }

    private func ingestDump(_ dump: [String: Any]) -> Bool {
        let accounts = dump["accounts"] as? [[String: Any]] ?? []
        let txs = dump["transactions"] as? [[String: Any]] ?? []
        if accounts.isEmpty && txs.isEmpty { return false }
        var snap: [String: Any] = [:]
        for key in ["accounts", "categories", "transactions", "recurring", "budgets", "trips", "goals", "allowances", "oneOffs", "fxRates", "snapshots", "adhocBudgets", "deposits", "promoSavings", "yearlyPlans", "wishlist", "holdings", "retirementAccounts", "retirementAssetAccess"] {
            snap[key] = dump[key] ?? []
        }
        snap["mortgage"] = dump["mortgage"] ?? []
        snap["retirement"] = dump["retirement"] ?? []
        snap["lifePlan"] = dump["lifePlans"] ?? dump["lifePlan"] ?? []
        if let meta = (dump["meta"] as? [[String: Any]])?.first(where: { ($0["key"] as? String) == "settings" }) ?? (dump["meta"] as? [[String: Any]])?.first {
            snap["schemaVersion"] = meta["schemaVersion"] ?? 3
            snap["annualTravelBudget"] = meta["annualTravelBudget"] ?? 0
            snap["defaultCurrency"] = meta["defaultCurrency"] ?? "HKD"
            if meta["budgetTargetMode"] != nil { snap["budgetTargetMode"] = meta["budgetTargetMode"] as Any }
            if meta["depositCategoryId"] != nil { snap["depositCategoryId"] = meta["depositCategoryId"] as Any }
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
            return Account(id: id, name: str(dict["name"]), nameZh: str(dict["nameZh"]), type: str(dict["type"]), currency: str(dict["currency"], "HKD"), group: str(dict["group"], Copy.groupFor(str(dict["type"]))), balance: num(dict["balance"]), includeInNetWorth: dict["includeInNetWorth"] as? Bool ?? true, hidden: dict["hidden"] as? Bool ?? false, sortOrder: Int(num(dict["sortOrder"])))
        }
        let txs = (obj["transactions"] as? [[String: Any]] ?? []).map { dict -> Txn in
            let id = str(dict["id"])
            txnRaw[id] = dict
            return Txn(id: id, type: str(dict["type"]), currency: str(dict["currency"], "HKD"), accountId: str(dict["accountId"]), toAccountId: str(dict["toAccountId"]), categoryId: str(dict["categoryId"]), date: str(dict["date"]), payee: str(dict["payee"]), payeeZh: str(dict["payeeZh"]), note: str(dict["note"]), amount: num(dict["amount"]), planned: dict["planned"] as? Bool ?? false)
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
        let tripRows = (obj["trips"] as? [[String: Any]] ?? []).map { dict in
            Trip(id: str(dict["id"]), name: str(dict["name"]), nameZh: str(dict["nameZh"]), start: str(dict["start"]), end: str(dict["end"]), cashBudget: num(dict["cashBudget"]))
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
            self.trips = tripRows
            self.rates = fx
        }
    }

    private func writeSnapshot() {
        snapshot["schemaVersion"] = snapshot["schemaVersion"] ?? 3
        snapshot["accounts"] = accounts.map { a -> [String: Any] in
            var d = accountRaw[a.id] ?? [:]
            d["id"] = a.id; d["name"] = a.name; d["nameZh"] = a.nameZh; d["type"] = a.type
            d["currency"] = a.currency; d["balance"] = a.balance; d["includeInNetWorth"] = a.includeInNetWorth
            d["group"] = a.group; d["hidden"] = a.hidden; d["sortOrder"] = a.sortOrder
            return d
        }
        snapshot["transactions"] = transactions.map { t -> [String: Any] in
            var d = txnRaw[t.id] ?? [:]
            d["id"] = t.id; d["type"] = t.type; d["amount"] = t.amount; d["currency"] = t.currency
            d["accountId"] = t.accountId
            if t.toAccountId.isEmpty { d.removeValue(forKey: "toAccountId") } else { d["toAccountId"] = t.toAccountId }
            if t.categoryId.isEmpty { d.removeValue(forKey: "categoryId") } else { d["categoryId"] = t.categoryId }
            d["date"] = t.date; d["payee"] = t.payee; d["payeeZh"] = t.payeeZh; d["note"] = t.note; d["planned"] = t.planned
            return d
        }
        snapshot["categories"] = categories.map { c -> [String: Any] in
            var d = catRaw[c.id] ?? [:]
            d["id"] = c.id; d["name"] = c.name; d["nameZh"] = c.nameZh; d["kind"] = c.kind; d["sortOrder"] = c.sortOrder
            if !c.parentId.isEmpty { d["parentId"] = c.parentId }
            return d
        }
        snapshot["budgets"] = budgets.map { b -> [String: Any] in
            var d = budgetRaw[b.id] ?? [:]
            d["id"] = b.id; d["label"] = b.label; d["labelZh"] = b.labelZh; d["categoryId"] = b.categoryId
            d["monthly"] = b.monthly; d["sortOrder"] = b.sortOrder
            return d
        }
    }

    private static func message(_ result: LedgerStore.Result) -> String {
        switch result.reason {
        case "ok": return Copy.zh ? "已備份到 iCloud" : "Backed up to iCloud"
        case "signed-out": return Copy.zh ? "未登入 iCloud。請到「設定」登入。" : "Not signed in to iCloud."
        case "no-container": return Copy.zh ? "未開到 iCloud 容器。" : "iCloud container is unavailable."
        case "write-failed": return Copy.zh ? "iCloud 寫入失敗（\(result.detail ?? "")）" : "iCloud write failed (\(result.detail ?? ""))"
        default: return Copy.zh ? "未允許 iCloud" : "iCloud access is off"
        }
    }

    private func str(_ value: Any?, _ fallback: String = "") -> String {
        if let s = value as? String, !s.isEmpty { return s }
        if let s = value as? String { return fallback.isEmpty ? s : fallback }
        if let n = value as? NSNumber { return n.stringValue }
        return fallback
    }
    private func num(_ value: Any?, _ fallback: Double = 0) -> Double {
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String, let n = Double(s) { return n }
        return fallback
    }
}
