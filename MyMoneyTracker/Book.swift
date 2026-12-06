import Foundation

struct Account: Identifiable, Hashable {
    var id, name, nameZh, type, currency, group: String
    var balance: Double
    var includeInNetWorth: Bool
    var hidden: Bool
    var sortOrder: Int
    var holdingSync: Bool?
    var fxToHkd: Double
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
    var id, label, labelZh, categoryId, theme: String
    var monthly: Double
    var sortOrder: Int
}

struct Trip: Identifiable, Hashable {
    var id, name, nameZh, destination, start, end, status: String
    var cashBudget: Double
    var cashSaved: Double
    var milesTarget: Double
    var milesSaved: Double
    var monthlyCash: Double
    var plannerId: String
    var plannerTitle: String
    /// Last TripPlanner estimate amount (HKD) and ISO timestamp; count of line items.
    var plannerEstimateAmount: Double
    var plannerEstimateAt: String
    var plannerEstimateCount: Int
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
    @Published var lastFxSyncAt: String = ""
    @Published var ready = false
    @Published var icloudOn = false
    @Published var status = ""
    @Published var localeTick = 0
    /// Bumped when bag tables (adhocBudgets, wishlist, …) change so Budget refreshes.
    @Published var bagTick = 0

    private var snapshot: [String: Any] = ["schemaVersion": 3]
    private var accountRaw: [String: [String: Any]] = [:]
    private var txnRaw: [String: [String: Any]] = [:]
    private var catRaw: [String: [String: Any]] = [:]
    private var budgetRaw: [String: [String: Any]] = [:]
    private var tripRaw: [String: [String: Any]] = [:]
    /// Entity ids mutated this session — writeSnapshot materialises typed fields for these only.
    private var dirtyAccounts = Set<String>()
    private var dirtyTxns = Set<String>()
    private var dirtyCats = Set<String>()
    private var dirtyBudgets = Set<String>()
    private var dirtyTrips = Set<String>()
    private let queue = DispatchQueue(label: "hk.giriguru.book")

    /// Pending Shortcuts / Universal Link draft for the add sheet (confirm before save).
    @Published var pendingAdd: AddDraft?
    /// TripPlanner estimate / proposal / link handoff (native decode only).
    @Published var pendingTripEstimate: TripEstimate?
    @Published var pendingTripProposal: TripSpendProposal?
    @Published var pendingTripLink: TripPlanLink?

    struct AddDraft: Equatable {
        var type: String = "expense"
        var amount: String = ""
        var note: String = ""
        var accountId: String = ""
        var currency: String = ""
        var date: String = ""
        var planned: Bool = false
    }

    func bootstrap() {
        // Local Application Support only while iCloud is temporarily off.
        // Web data comes from More → Import web JSON (no webview).
        queue.async { self.publish(LedgerStore.load()) }
    }

    @discardableResult
    func importWebJSONData(_ data: Data) -> String {
        do {
            let snap = try WebSnapshotIO.parse(data)
            applySnapshot(snap)
            writeSnapshot()
            let result = LedgerStore.save(snapshot: snapshot, icloud: LedgerStore.cloudAllowed)
            DispatchQueue.main.async {
                self.icloudOn = result.icloud
                self.status = Copy.zh
                    ? "已匯入網頁備份。帳本只存喺呢部機（iCloud 暫時關閉）。"
                    : "Imported the web backup. Ledger stays on this device (iCloud temporarily off)."
            }
            return "ok"
        } catch WebSnapshotIOError.emptyLedger {
            return Copy.zh ? "檔案冇帳戶同交易。" : "That file has no accounts or transactions."
        } catch WebSnapshotIOError.notASnapshot, WebSnapshotIOError.invalidJSON {
            return Copy.zh ? "讀唔到呢個 JSON 備份。" : "Could not read that JSON backup."
        } catch {
            return Copy.zh ? "匯入失敗。" : "Import failed."
        }
    }

    func exportWebJSONData() throws -> Data {
        writeSnapshot()
        return try WebSnapshotIO.encode(snapshot)
    }

    func applyOpenURL(_ url: URL) {
        if let trip = TripLinkParse.parseURL(url) {
            pendingTripEstimate = trip.estimate
            pendingTripProposal = trip.proposal
            pendingTripLink = trip.link
            return
        }
        applyAddLink(url)
    }

    func applyTripPaste(_ text: String) {
        guard let trip = TripLinkParse.parsePasted(text) else { return }
        pendingTripEstimate = trip.estimate
        pendingTripProposal = trip.proposal
        pendingTripLink = trip.link
    }

    func applyTripEstimate(_ estimate: TripEstimate, setBudget: Bool, tripId: String?) {
        let sum = TripLinkParse.estimateInHKD(estimate) { self.toHKD($0, $1) }
        let id = tripId ?? estimate.tripId
        guard let idx = trips.firstIndex(where: { $0.id == id }) ?? trips.firstIndex(where: {
            (!$0.plannerId.isEmpty && $0.plannerId == estimate.bookId) ||
            Copy.name($0.name, $0.nameZh).localizedCaseInsensitiveContains(estimate.trip)
        }) else { return }
        var trip = trips[idx]
        trip.plannerEstimateAmount = sum.total
        trip.plannerEstimateAt = ISO8601DateFormatter().string(from: Date())
        trip.plannerEstimateCount = estimate.count > 0 ? estimate.count : estimate.lines.count
        if trip.plannerId.isEmpty, !estimate.bookId.isEmpty { trip.plannerId = estimate.bookId }
        if trip.plannerTitle.isEmpty, !estimate.trip.isEmpty { trip.plannerTitle = estimate.trip }
        if setBudget { trip.cashBudget = sum.total }
        saveTrip(trip)
        pendingTripEstimate = nil
    }

    func applyTripLink(_ link: TripPlanLink) {
        if let idx = trips.firstIndex(where: { $0.id == link.tripId }) {
            var trip = trips[idx]
            trip.plannerId = link.bookId
            if trip.plannerTitle.isEmpty { trip.plannerTitle = link.title }
            saveTrip(trip)
        } else if let idx = trips.firstIndex(where: { $0.plannerId == link.bookId }) {
            var trip = trips[idx]
            if trip.plannerTitle.isEmpty { trip.plannerTitle = link.title }
            saveTrip(trip)
        }
        pendingTripLink = nil
    }

    func applyTripProposal(_ proposal: TripSpendProposal, tripId: String, accountId: String) {
        let today = TodayPage.dayKey(Date())
        for item in proposal.items {
            let planned = item.date > today
            addTransaction(
                type: "expense",
                amount: item.amount,
                accountId: accountId,
                toAccountId: "",
                categoryId: "",
                date: item.date,
                note: item.label,
                tripId: tripId,
                adhoc: planned,
                planned: planned,
                currency: item.currency
            )
            if !item.key.isEmpty, let tx = transactions.first {
                var raw = txnRaw[tx.id] ?? [:]
                raw["plannerKey"] = item.key
                txnRaw[tx.id] = raw
            }
        }
        if !proposal.bookId.isEmpty, let idx = trips.firstIndex(where: { $0.id == tripId }) {
            var trip = trips[idx]
            if trip.plannerId.isEmpty { trip.plannerId = proposal.bookId }
            if trip.plannerTitle.isEmpty { trip.plannerTitle = proposal.trip }
            saveTrip(trip)
        }
        pendingTripProposal = nil
        persist()
    }

    /// Web `recentNoteLabels` — three newest distinct remarks already used on this exact category.
    func recentNoteLabels(categoryId: String, limit: Int = 3) -> [String] {
        guard !categoryId.isEmpty else { return [] }
        let placeholders: Set<String> = [
            "expense", "income", "transfer", "asia miles", "principal", "interest",
            "費用", "收入", "轉帳", "亞洲萬里通", "本金", "利息",
        ]
        let rows = transactions
            .filter { $0.type == "expense" && $0.categoryId == categoryId }
            .sorted { a, b in
                if a.date != b.date { return a.date > b.date }
                let ca = str(txnRaw[a.id]?["createdAt"])
                let cb = str(txnRaw[b.id]?["createdAt"])
                if ca != cb { return ca > cb }
                return a.id > b.id
            }
        var out: [String] = []
        var seen = Set<String>()
        for tx in rows {
            let label = (tx.payee.isEmpty ? tx.payeeZh : tx.payee)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let key = label.lowercased()
            if label.isEmpty || placeholders.contains(key) || seen.contains(key) { continue }
            seen.insert(key)
            out.append(label)
            if out.count >= limit { break }
        }
        return out
    }


    func applyAddLink(_ url: URL) {
        var draft = AddLinkParse.parse(url: url)
        if draft == nil {
            // mymoneytracker://add?amount=… or mymoneytracker://expense?amount=…
            var comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
            var items = comps?.queryItems ?? []
            if items.first(where: { $0.name.lowercased() == "add" }) == nil {
                let host = (url.host ?? url.pathComponents.drop(while: { $0 == "/" }).first ?? "expense").lowercased()
                let kind = host.contains("income") ? "income" : "expense"
                items.insert(URLQueryItem(name: "add", value: kind), at: 0)
                comps?.queryItems = items
                if let rebuilt = comps?.url { draft = AddLinkParse.parse(url: rebuilt) }
                else if let q = comps?.percentEncodedQuery { draft = AddLinkParse.parse(query: "?\(q)") }
            }
        }
        guard let draft else { return }
        let accounts = self.accounts.filter { !$0.hidden }.map {
            (id: $0.id, name: $0.name, nameZh: $0.nameZh, type: $0.type, institution: "")
        }
        let matched = AddLinkParse.matchAccount(cardHint: draft.cardHint, accounts: accounts)
        let payee = AddLinkParse.payee(draft: draft, accountMatched: matched != nil)
        pendingAdd = AddDraft(
            type: draft.type,
            amount: draft.amountText,
            note: payee,
            accountId: matched ?? "",
            currency: draft.currency ?? "",
            date: draft.date ?? "",
            planned: false
        )
    }

    func reloadFromCloud() { queue.async { self.publish(LedgerStore.load()) } }

    func backupNow() {
        // TEMPORARY: local persist only while LedgerStore.iCloudEnabled is false.
        queue.async {
            let result = LedgerStore.save(snapshot: self.snapshot, icloud: LedgerStore.cloudAllowed)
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

    func spent(in month: String, category: String? = nil, theme: String? = nil) -> Double {
        let catMeta = categories.map { (id: $0.id, parentId: $0.parentId, kind: $0.kind, theme: categoryTheme($0.id)) }
        let refs = transactions.map { txnRef(for: $0) }
        return LedgerCalc.spentInMonth(
            txs: refs,
            month: month,
            rates: rates,
            categoryId: category,
            theme: theme,
            categories: catMeta
        )
    }

    func income(in month: String) -> Double {
        transactions.reduce(0) { sum, tx in
            guard !tx.planned, tx.type == "income", tx.date.hasPrefix(month) else { return sum }
            return sum + txnToHKD(tx)
        }
    }

    func netWorth() -> Double {
        netWorthPartsIncludingOutsideDeposits().net
    }

    func toHKD(_ amount: Double, _ ccy: String, fxToHkd: Double? = nil) -> Double {
        LedgerCalc.toHkd(amount: amount, currency: ccy, rates: rates, fxToHkd: fxToHkd)
    }

    func txnToHKD(_ tx: Txn) -> Double {
        let fx = num(txnRaw[tx.id]?["fxToHkd"])
        return toHKD(tx.amount, tx.currency, fxToHkd: fx > 0 ? fx : nil)
    }

    private func txnRef(for tx: Txn) -> LedgerCalc.TxnRef {
        let raw = txnRaw[tx.id] ?? [:]
        let dest: Double? = {
            if raw["destAmount"] == nil { return nil }
            return num(raw["destAmount"])
        }()
        let fx = num(raw["fxToHkd"])
        return LedgerCalc.TxnRef(
            id: tx.id,
            type: tx.type,
            currency: tx.currency,
            accountId: tx.accountId,
            toAccountId: tx.toAccountId,
            amount: tx.amount,
            planned: tx.planned,
            destAmount: dest,
            fxToHkd: fx > 0 ? fx : nil,
            milesType: str(raw["milesType"], "earn"),
            countsAsExpense: RawDict.bool(raw["countsAsExpense"]),
            categoryId: tx.categoryId,
            date: tx.date
        )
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

    func recurringId(for txnId: String) -> String {
        str(txnRaw[txnId]?["recurringId"])
    }

    func adhocId(for txnId: String) -> String {
        str(txnRaw[txnId]?["adhocId"])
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
        if key == "adhocBudgets" || key == "wishlist" { bagTick += 1 }
        persist()
    }

    func deleteRow(_ key: String, _ id: String) {
        snapshot[key] = rawRows(key).filter { str($0["id"]) != id }
        if key == "trips" { reloadTrips() }
        if key == "adhocBudgets" || key == "wishlist" { bagTick += 1 }
        persist()
    }

    func replaceRawRows(_ key: String, _ rows: [[String: Any]]) {
        snapshot[key] = rows
        if key == "trips" { reloadTrips() }
        if key == "fxRates" { reloadRates() }
        if key == "adhocBudgets" || key == "wishlist" { bagTick += 1 }
        persist()
    }

    var budgetTargetMode: String {
        get { str(snapshot["budgetTargetMode"], "all") }
        set {
            snapshot["budgetTargetMode"] = newValue
            persist()
        }
    }

    func updateAccount(
        _ id: String,
        name: String? = nil,
        nameZh: String? = nil,
        balance: Double? = nil,
        include: Bool? = nil,
        type: String? = nil,
        group: String? = nil,
        currency: String? = nil,
        hidden: Bool? = nil,
        holdingSync: Bool? = nil,
        setHoldingSync: Bool = false,
        fxToHkd: Double? = nil
    ) {
        guard let index = accounts.firstIndex(where: { $0.id == id }) else { return }
        if let name { accounts[index].name = name }
        if let nameZh { accounts[index].nameZh = nameZh }
        if let balance { accounts[index].balance = balance }
        if let include { accounts[index].includeInNetWorth = include }
        if let type { accounts[index].type = type }
        if let group { accounts[index].group = group }
        if let currency { accounts[index].currency = currency }
        if let hidden { accounts[index].hidden = hidden }
        if setHoldingSync { accounts[index].holdingSync = holdingSync }
        if let fxToHkd { accounts[index].fxToHkd = fxToHkd }
        dirtyAccounts.insert(id)
        // Mirror edited fields into raw so clean writeSnapshot still sees them when dirty.
        var raw = accountRaw[id] ?? [:]
        raw["id"] = id
        raw["name"] = accounts[index].name
        raw["nameZh"] = accounts[index].nameZh
        raw["type"] = accounts[index].type
        raw["currency"] = accounts[index].currency
        raw["group"] = accounts[index].group
        raw["balance"] = accounts[index].balance
        raw["includeInNetWorth"] = accounts[index].includeInNetWorth
        raw["hidden"] = accounts[index].hidden
        raw["sortOrder"] = accounts[index].sortOrder
        if let hs = accounts[index].holdingSync { raw["holdingSync"] = hs } else { raw.removeValue(forKey: "holdingSync") }
        if accounts[index].fxToHkd != 0 { raw["fxToHkd"] = accounts[index].fxToHkd }
        accountRaw[id] = raw
        persist()
    }

    func updateTransaction(
        _ id: String,
        amount: Double,
        date: String,
        note: String,
        categoryId: String,
        accountId: String? = nil,
        toAccountId: String? = nil,
        type: String? = nil,
        currency: String? = nil,
        tripId: String? = nil,
        time: String? = nil,
        planned: Bool? = nil,
        adhoc: Bool? = nil,
        housing: Bool? = nil,
        destAmount: Double? = nil,
        setDestAmount: Bool = false
    ) {
        guard let index = transactions.firstIndex(where: { $0.id == id }) else { return }
        let wasPlanned = transactions[index].planned
        let old = transactions[index]
        if !wasPlanned { apply(transactions[index], sign: -1) }
        transactions[index].amount = amount
        transactions[index].date = date
        transactions[index].note = note
        // Preserve EN/ZH payee distinction: only overwrite the active locale side (and the other if it was mirrored).
        if Copy.zh {
            transactions[index].payeeZh = note
            if old.payee.isEmpty || old.payee == old.note || old.payee == old.payeeZh {
                transactions[index].payee = note
            }
        } else {
            transactions[index].payee = note
            if old.payeeZh.isEmpty || old.payeeZh == old.note || old.payeeZh == old.payee {
                transactions[index].payeeZh = note
            }
        }
        transactions[index].categoryId = categoryId
        if let accountId { transactions[index].accountId = accountId }
        if let toAccountId { transactions[index].toAccountId = toAccountId }
        if let type { transactions[index].type = type }
        if let currency { transactions[index].currency = currency }
        if let planned { transactions[index].planned = planned }
        var raw = txnRaw[id] ?? [:]
        if let tripId {
            if tripId.isEmpty { raw.removeValue(forKey: "tripId") } else { raw["tripId"] = tripId }
        }
        if let time {
            if time.isEmpty { raw.removeValue(forKey: "time") } else { raw["time"] = time }
        }
        if let housing {
            if housing { raw["housing"] = true } else { raw.removeValue(forKey: "housing") }
        }
        if setDestAmount {
            if let destAmount, destAmount > 0 { raw["destAmount"] = destAmount }
            else { raw.removeValue(forKey: "destAmount") }
        }
        // Refresh frozen FX when currency changes or missing.
        let ccy = transactions[index].currency
        if ccy != "HKD", ccy != "MILES", ccy != "" {
            if raw["fxToHkd"] == nil, let r = rates[ccy], r > 0 { raw["fxToHkd"] = r }
        } else {
            raw.removeValue(forKey: "fxToHkd")
        }
        let nextPlanned = transactions[index].planned
        if nextPlanned { raw["planned"] = true } else { raw.removeValue(forKey: "planned") }
        txnRaw[id] = raw
        dirtyTxns.insert(id)
        if !nextPlanned { apply(transactions[index], sign: 1) }
        if let adhoc {
            syncAdhocBudget(
                txnId: id,
                enabled: adhoc && transactions[index].type == "expense",
                label: note.isEmpty
                    ? (categories.first { $0.id == categoryId }.map { Copy.name($0.name, $0.nameZh) } ?? "")
                    : note,
                amount: amount,
                currency: transactions[index].currency,
                date: date,
                categoryId: categoryId,
                accountId: transactions[index].accountId,
                tripId: tripId ?? self.tripId(of: id),
                paid: !nextPlanned
            )
        } else {
            persist()
        }
    }

    func saveCategory(id: String?, name: String, kind: String, parentId: String, icon: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        if let id, let index = categories.firstIndex(where: { $0.id == id }) {
            let old = categories[index]
            if Copy.zh {
                categories[index].nameZh = trimmed
                if old.name.isEmpty || old.name == old.nameZh {
                    categories[index].name = trimmed
                }
            } else {
                categories[index].name = trimmed
                if old.nameZh.isEmpty || old.nameZh == old.name {
                    categories[index].nameZh = trimmed
                }
            }
            categories[index].kind = kind
            categories[index].parentId = parentId
            var raw = catRaw[id] ?? [:]
            raw["id"] = id
            raw["name"] = categories[index].name
            raw["nameZh"] = categories[index].nameZh
            raw["kind"] = kind
            raw["icon"] = icon
            if parentId.isEmpty { raw.removeValue(forKey: "parentId") } else { raw["parentId"] = parentId }
            catRaw[id] = raw
            dirtyCats.insert(id)
        } else {
            let newId = UUID().uuidString
            let order = (categories.map(\.sortOrder).max() ?? 0) + 1
            categories.append(Cat(id: newId, name: trimmed, nameZh: trimmed, kind: kind, parentId: parentId, sortOrder: order))
            var raw: [String: Any] = ["id": newId, "name": trimmed, "nameZh": trimmed, "kind": kind, "icon": icon, "sortOrder": order]
            if !parentId.isEmpty { raw["parentId"] = parentId }
            catRaw[newId] = raw
            dirtyCats.insert(newId)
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

    func updateBudget(_ id: String, monthly: Double? = nil, theme: String? = nil, label: String? = nil, labelZh: String? = nil) {
        guard let index = budgets.firstIndex(where: { $0.id == id }) else { return }
        if let monthly { budgets[index].monthly = monthly }
        if let theme { budgets[index].theme = theme }
        if let label { budgets[index].label = label }
        if let labelZh { budgets[index].labelZh = labelZh }
        dirtyBudgets.insert(id)
        persist()
    }

    func addBudget(categoryId: String, monthly: Double) {
        let id = UUID().uuidString
        let order = (budgets.map(\.sortOrder).max() ?? 0) + 1
        let cat = categories.first { $0.id == categoryId }
        budgets.append(Cap(id: id, label: cat?.name ?? "", labelZh: cat?.nameZh ?? "", categoryId: categoryId, theme: "", monthly: monthly, sortOrder: order))
        budgetRaw[id] = [:]
        dirtyBudgets.insert(id)
        persist()
    }

    private func reloadTrips() {
        let rows = rawRows("trips")
        tripRaw = [:]
        trips = rows.map { decodeTrip($0) }
    }

    private func decodeTrip(_ dict: [String: Any]) -> Trip {
        let id = str(dict["id"])
        tripRaw[id] = dict
        let est = dict["plannerEstimate"] as? [String: Any] ?? [:]
        return Trip(
            id: id,
            name: str(dict["name"]),
            nameZh: str(dict["nameZh"]),
            destination: str(dict["destination"]),
            start: str(dict["start"]),
            end: str(dict["end"]),
            status: str(dict["status"], "planning"),
            cashBudget: num(dict["cashBudget"]),
            cashSaved: num(dict["cashSaved"]),
            milesTarget: num(dict["milesTarget"]),
            milesSaved: num(dict["milesSaved"]),
            monthlyCash: num(dict["monthlyCash"]),
            plannerId: str(dict["plannerId"]),
            plannerTitle: str(dict["plannerTitle"]),
            plannerEstimateAmount: num(est["amount"], num(dict["plannerEstimateAmount"])),
            plannerEstimateAt: str(est["at"], str(dict["plannerEstimateAt"])),
            plannerEstimateCount: Int(num(est["count"], num(dict["plannerEstimateCount"])))
        )
    }

    func encodeTrip(_ trip: Trip) -> [String: Any] {
        // Start from raw bag so unknown trip fields survive.
        var d = tripRaw[trip.id] ?? [:]
        d["id"] = trip.id
        d["name"] = trip.name
        d["nameZh"] = trip.nameZh
        d["destination"] = trip.destination
        d["start"] = trip.start
        d["end"] = trip.end
        d["status"] = trip.status
        d["cashBudget"] = trip.cashBudget
        d["cashSaved"] = trip.cashSaved
        d["milesTarget"] = trip.milesTarget
        d["milesSaved"] = trip.milesSaved
        d["monthlyCash"] = trip.monthlyCash
        if !trip.plannerId.isEmpty { d["plannerId"] = trip.plannerId }
        else if dirtyTrips.contains(trip.id) { d.removeValue(forKey: "plannerId") }
        if !trip.plannerTitle.isEmpty { d["plannerTitle"] = trip.plannerTitle }
        else if dirtyTrips.contains(trip.id) { d.removeValue(forKey: "plannerTitle") }
        if trip.plannerEstimateAmount > 0 || !trip.plannerEstimateAt.isEmpty {
            d["plannerEstimate"] = [
                "amount": trip.plannerEstimateAmount,
                "at": trip.plannerEstimateAt,
                "count": trip.plannerEstimateCount,
            ]
        }
        return d
    }

    func saveTrip(_ trip: Trip) {
        dirtyTrips.insert(trip.id)
        tripRaw[trip.id] = encodeTrip(trip)
        saveRow("trips", tripRaw[trip.id]!)
    }

    func deleteTrip(_ id: String) {
        deleteRow("trips", id)
        // Unlink txs that pointed at this trip.
        for tx in transactions where tripId(of: tx.id) == id {
            linkTrip(tx.id, "")
        }
    }

    var annualTravelBudget: Double {
        get { num(snapshot["annualTravelBudget"]) }
        set {
            snapshot["annualTravelBudget"] = newValue
            persist()
        }
    }

    func setYearlyCell(year: Int, month0: Int, field: String, value: Double) {
        let id = YearlyProjectionCalc.yearMonthKey(year, month0)
        var plans = rawRows("yearlyPlans")
        if let idx = plans.firstIndex(where: { str($0["id"]) == id }) {
            plans[idx][field] = value
        } else {
            var row: [String: Any] = ["id": id, "salary": 0, "other": 0, "expense": 0]
            row[field] = value
            plans.append(row)
        }
        snapshot["yearlyPlans"] = plans
        persist()
    }

    func tripMoneySplit(for tripId: String) -> TripMoneySplit {
        let linked = transactions.filter { self.tripId(of: $0.id) == tripId && $0.type == "expense" }.map {
            (amount: $0.amount, currency: $0.currency, planned: $0.planned)
        }
        let adhoc = rawRows("adhocBudgets").compactMap { row -> (Double, String)? in
            guard str(row["tripId"]) == tripId, row["paidOn"] == nil else { return nil }
            return (num(row["amount"]), str(row["currency"], "HKD"))
        }
        return TripsCalc.moneySplit(linked: linked, adhocScheduled: adhoc) { self.toHKD($0, $1) }
    }

    func tripDaySpent(tripId: String, day: String) -> Double {
        transactions.filter {
            self.tripId(of: $0.id) == tripId && $0.type == "expense" && !$0.planned && $0.date == day
        }.reduce(0) { $0 + abs(toHKD($1.amount, $1.currency)) }
    }

    func categoryTheme(_ id: String) -> String { str(catRaw[id]?["theme"]) }

    func travelCategoryIds() -> Set<String> {
        var ids = Set<String>()
        for c in categories {
            if categoryTheme(c.id) == "travel" { ids.insert(c.id); continue }
            let n = (c.name + " " + c.nameZh).lowercased()
            if n.contains("旅") || n.contains("travel") || n.contains("trip") || c.id.contains("travel") {
                ids.insert(c.id)
            }
        }
        var grew = true
        while grew {
            grew = false
            for c in categories where !c.parentId.isEmpty && ids.contains(c.parentId) && !ids.contains(c.id) {
                ids.insert(c.id)
                grew = true
            }
        }
        return ids
    }

    /// Web `isTravelAdhoc` — trip-linked, planner-linked, or travel-themed category.
    func isTravelAdhoc(_ row: [String: Any]) -> Bool {
        if !str(row["tripId"]).isEmpty || !str(row["plannerKey"]).isEmpty { return true }
        let catId = str(row["categoryId"])
        guard !catId.isEmpty else { return false }
        return travelCategoryIds().contains(catId)
    }

    func lifePlanInputs() -> LifePlanInputs? {
        // Same investable rule as Balance report / web: property + mortgage out, outside TDs in.
        let investable = investableNow()
        let month = TodayPage.monthKey(Date())
        return LifePlanCalc.parseLifePlan(
            from: snapshot,
            investableNow: investable,
            monthlyIncome: income(in: month),
            monthlySpend: spent(in: month)
        )
    }

    func saveLifePlan(_ inputs: LifePlanInputs, birthday: String = "") {
        // Merge into the existing web-shaped lifePlan row — never replace wholesale
        // (preserves currentJob / spendingStages / mortgage / inheritedProperty / …).
        var existing: [String: Any] = [:]
        var storeAsArray = true
        if let arr = snapshot["lifePlan"] as? [[String: Any]], let first = arr.first {
            existing = first
            storeAsArray = true
        } else if let one = snapshot["lifePlan"] as? [String: Any] {
            existing = one
            storeAsArray = false
        } else if let arr = snapshot["lifePlans"] as? [[String: Any]], let first = arr.first {
            existing = first
            storeAsArray = true
        }

        var personal = existing["personal"] as? [String: Any] ?? [:]
        personal["retireAge"] = inputs.plannedRetireAge
        personal["planEndAge"] = inputs.planEndAge
        personal["currentAge"] = inputs.currentAge
        if !birthday.isEmpty {
            personal["birthday"] = birthday
            // Web uses dateOfBirth; keep both in sync when the UI supplies a birthday.
            if personal["dateOfBirth"] == nil { personal["dateOfBirth"] = birthday }
        }

        var spend = existing["spend"] as? [String: Any] ?? [:]
        spend["monthlyLifestyle"] = inputs.monthlyLifestyle
        spend["coreMonthly"] = inputs.monthlyLifestyle

        var returns = existing["returns"] as? [String: Any] ?? [:]
        returns["preRetireReturn"] = inputs.preReturn
        returns["postRetireReturn"] = inputs.postReturn
        returns["inflation"] = inputs.inflation

        existing["personal"] = personal
        existing["spend"] = spend
        existing["returns"] = returns
        if existing["id"] == nil { existing["id"] = "life-plan-default" }

        if storeAsArray {
            if var arr = snapshot["lifePlan"] as? [[String: Any]], !arr.isEmpty {
                arr[0] = existing
                snapshot["lifePlan"] = arr
            } else if var arr = snapshot["lifePlans"] as? [[String: Any]], !arr.isEmpty {
                arr[0] = existing
                snapshot["lifePlans"] = arr
                snapshot["lifePlan"] = arr
            } else {
                snapshot["lifePlan"] = [existing]
            }
        } else {
            snapshot["lifePlan"] = existing
        }
        persist()
    }

    private func reloadRates() {
        var fx: [String: Double] = [:]
        for row in rawRows("fxRates") {
            let code = str(row["currency"])
            if !code.isEmpty { fx[code] = num(row["perHkd"], 1) }
        }
        rates = fx
        if let synced = snapshot["lastFxSyncAt"] as? String {
            lastFxSyncAt = synced
        }
    }

    /// Current fxRates rows as typed structs (for live refresh merge).
    func fxRateRows() -> [FxRateRow] {
        rawRows("fxRates").compactMap { row in
            let code = str(row["currency"])
            if code.isEmpty { return nil }
            return FxRateRow(
                currency: code,
                perHkd: num(row["perHkd"], 1),
                asOf: str(row["asOf"]),
                source: str(row["source"], "manual")
            )
        }
    }

    /// Web `refreshFx` — pull Frankfurter + ER-API and merge into stored rates.
    @MainActor
    func refreshFx() async throws {
        let current = fxRateRows()
        let pulled = try await FxFetch.fetchLiveFx(current: current)
        var rows: [[String: Any]] = []
        for r in pulled.sorted(by: { $0.currency < $1.currency }) {
            rows.append([
                "id": r.currency,
                "currency": r.currency,
                "perHkd": r.perHkd,
                "asOf": r.asOf,
                "source": r.source,
            ] as [String: Any])
        }
        let synced = ISO8601DateFormatter().string(from: Date())
        snapshot["lastFxSyncAt"] = synced
        lastFxSyncAt = synced
        replaceRawRows("fxRates", rows)
    }

    var defaultCurrency: String {
        get {
            let c = str(snapshot["defaultCurrency"], "HKD")
            return c.isEmpty ? "HKD" : c
        }
        set {
            snapshot["defaultCurrency"] = newValue
            persist()
        }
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
        accounts.append(Account(id: id, name: name, nameZh: name, type: type, currency: currency, group: group, balance: balance, includeInNetWorth: type != "miles", hidden: false, sortOrder: order, holdingSync: nil, fxToHkd: 0))
        accountRaw[id] = [:]
        dirtyAccounts.insert(id)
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
            budgets.append(Cap(id: "b-month-total", label: "Month", labelZh: "本月", categoryId: "", theme: "", monthly: value, sortOrder: -1))
        }
        persist()
    }

    @discardableResult
    func addTransaction(type: String, amount: Double, accountId: String, toAccountId: String, categoryId: String, date: String, note: String, tripId: String = "", adhoc: Bool = false, planned: Bool = false, currency: String? = nil, recurringId: String = "", time: String = "", housing: Bool = false, linkAdhocId: String = "", destAmount: Double? = nil, milesType: String? = nil, countsAsExpense: Bool? = nil) -> String {
        let id = UUID().uuidString
        let ccy = currency ?? accounts.first { $0.id == accountId }?.currency ?? "HKD"
        let label = note.isEmpty ? categories.first { $0.id == categoryId }.map { Copy.name($0.name, $0.nameZh) } ?? "" : note
        let tx = Txn(id: id, type: type, currency: ccy, accountId: accountId, toAccountId: toAccountId, categoryId: categoryId, date: date, payee: label, payeeZh: label, note: note, amount: amount, planned: planned)
        transactions.insert(tx, at: 0)
        var raw: [String: Any] = ["createdAt": ISO8601DateFormatter().string(from: Date())]
        if !tripId.isEmpty { raw["tripId"] = tripId }
        if !time.isEmpty { raw["time"] = time }
        if housing { raw["housing"] = true }
        if adhoc { raw["adhoc"] = true }
        if !linkAdhocId.isEmpty { raw["adhocId"] = linkAdhocId; raw["adhoc"] = true }
        if planned { raw["planned"] = true }
        if !recurringId.isEmpty { raw["recurringId"] = recurringId }
        if type == "miles" { raw["milesType"] = milesType ?? "earn" }
        if let destAmount, destAmount > 0 { raw["destAmount"] = destAmount }
        if let countsAsExpense { raw["countsAsExpense"] = countsAsExpense }
        // Capture entry FX like web captureFxToHkd.
        if ccy != "HKD", ccy != "MILES", let r = rates[ccy], r > 0 {
            raw["fxToHkd"] = r
        }
        txnRaw[id] = raw
        dirtyTxns.insert(id)
        if !planned { apply(tx, sign: 1) }
        if (adhoc || !linkAdhocId.isEmpty) && type == "expense" {
            syncAdhocBudget(
                txnId: id,
                enabled: true,
                label: label,
                amount: amount,
                currency: ccy,
                date: date,
                categoryId: categoryId,
                accountId: accountId,
                tripId: tripId,
                paid: !planned
            )
        } else {
            persist()
        }
        return id
    }

    /// Walk category → parent for `adhocDefault` (web `infersAdhoc`).
    func infersAdhoc(categoryId: String) -> Bool {
        guard !categoryId.isEmpty else { return false }
        var cur = categoryId
        var seen = Set<String>()
        while !cur.isEmpty, !seen.contains(cur) {
            seen.insert(cur)
            if catRaw[cur]?["adhocDefault"] != nil {
                return RawDict.bool(catRaw[cur]?["adhocDefault"])
            }
            cur = categories.first { $0.id == cur }?.parentId ?? ""
        }
        return false
    }

    func txnTime(of id: String) -> String {
        str(txnRaw[id]?["time"])
    }

    func txnIsAdhoc(_ id: String) -> Bool {
        RawDict.bool(txnRaw[id]?["adhoc"])
    }

    func txnIsHousing(_ id: String) -> Bool {
        RawDict.bool(txnRaw[id]?["housing"])
    }

    func txnDestAmount(of id: String) -> Double {
        num(txnRaw[id]?["destAmount"])
    }

    func txnFxToHkd(of id: String) -> Double {
        num(txnRaw[id]?["fxToHkd"])
    }

    /// Keep `adhocBudgets` in sync with an expense flagged adhoc (Billy / mock pairing).
    /// Match by `adhocId` / row `txnId` first, else amount+date+label. Stores both links.
    func syncAdhocBudget(
        txnId: String,
        enabled: Bool,
        label: String,
        amount: Double,
        currency: String,
        date: String,
        categoryId: String,
        accountId: String,
        tripId: String,
        paid: Bool
    ) {
        if !enabled {
            let linked = adhocId(for: txnId)
            let rid: String = {
                if !linked.isEmpty { return linked }
                let rows = rawRows("adhocBudgets")
                if let hit = rows.first(where: { RawDict.text($0["txnId"]) == txnId }) {
                    return RawDict.text(hit["id"])
                }
                if let hit = rows.first(where: { row in
                    abs(RawDict.number(row["amount"]) - amount) < 0.01
                        && RawDict.text(row["date"]) == date
                        && (RawDict.text(row["label"]) == label || RawDict.text(row["labelZh"]) == label)
                }) {
                    return RawDict.text(hit["id"])
                }
                return ""
            }()
            if !rid.isEmpty {
                // Drop only the paired one-off; leave the expense.
                var rows = rawRows("adhocBudgets").filter { RawDict.text($0["id"]) != rid }
                replaceRawRows("adhocBudgets", rows)
            }
            var raw = txnRaw[txnId] ?? [:]
            raw.removeValue(forKey: "adhoc")
            raw.removeValue(forKey: "adhocId")
            txnRaw[txnId] = raw
            bagTick += 1
            persist()
            return
        }
        let rows = rawRows("adhocBudgets")
        let linked = adhocId(for: txnId)
        let matchId: String = {
            if !linked.isEmpty, rows.contains(where: { RawDict.text($0["id"]) == linked }) {
                return linked
            }
            if let hit = rows.first(where: { RawDict.text($0["txnId"]) == txnId }) {
                return RawDict.text(hit["id"])
            }
            if let hit = rows.first(where: { row in
                abs(RawDict.number(row["amount"]) - amount) < 0.01
                    && RawDict.text(row["date"]) == date
                    && (RawDict.text(row["label"]) == label || RawDict.text(row["labelZh"]) == label)
            }) {
                return RawDict.text(hit["id"])
            }
            return "a-" + String(Int(Date().timeIntervalSince1970 * 1000))
        }()
        var row: [String: Any] = rows.first { RawDict.text($0["id"]) == matchId } ?? [:]
        row["id"] = matchId
        row["label"] = label
        row["labelZh"] = label
        row["amount"] = amount
        row["currency"] = currency.isEmpty ? "HKD" : currency
        row["month"] = String(date.prefix(7))
        row["date"] = date
        row["txnId"] = txnId
        if !categoryId.isEmpty { row["categoryId"] = categoryId }
        else { row.removeValue(forKey: "categoryId") }
        if !accountId.isEmpty { row["accountId"] = accountId }
        else { row.removeValue(forKey: "accountId") }
        if !tripId.isEmpty { row["tripId"] = tripId }
        else { row.removeValue(forKey: "tripId") }
        if paid { row["paidOn"] = date } else { row.removeValue(forKey: "paidOn") }
        var list = rows.filter { RawDict.text($0["id"]) != matchId }
        list.append(row)
        replaceRawRows("adhocBudgets", list)
        var raw = txnRaw[txnId] ?? [:]
        raw["adhoc"] = true
        raw["adhocId"] = matchId
        txnRaw[txnId] = raw
        bagTick += 1
        persist()
    }

    /// Reverse link: adhoc row → transaction id (row.txnId or txnRaw.adhocId).
    func linkedTxnId(forAdhocId aid: String) -> String {
        guard !aid.isEmpty else { return "" }
        if let row = rawRows("adhocBudgets").first(where: { RawDict.text($0["id"]) == aid }) {
            let tid = RawDict.text(row["txnId"])
            if !tid.isEmpty { return tid }
        }
        for (tid, raw) in txnRaw {
            if str(raw["adhocId"]) == aid { return tid }
        }
        return ""
    }

    /// Delete a one-off and clear adhoc flags on the linked expense (keep the expense).
    func deleteAdhocBudget(_ id: String) {
        guard !id.isEmpty else { return }
        clearTxnAdhocFlags(forAdhocId: id)
        deleteRow("adhocBudgets", id)
    }

    /// Unflag txn.adhoc / adhocId when the paired one-off goes away (wishlist / delete).
    func clearTxnAdhocFlags(forAdhocId aid: String) {
        let tid = linkedTxnId(forAdhocId: aid)
        guard !tid.isEmpty else { return }
        var raw = txnRaw[tid] ?? [:]
        raw.removeValue(forKey: "adhoc")
        raw.removeValue(forKey: "adhocId")
        txnRaw[tid] = raw
        bagTick += 1
        persist()
    }

    /// Push edits from the one-off composer onto the linked expense (if any).
    func syncLinkedTxnFromAdhoc(
        adhocId: String,
        label: String,
        amount: Double,
        currency: String,
        date: String,
        categoryId: String,
        accountId: String,
        tripId: String,
        paid: Bool
    ) {
        let tid = linkedTxnId(forAdhocId: adhocId)
        guard !tid.isEmpty, transactions.contains(where: { $0.id == tid }) else { return }
        updateTransaction(
            tid,
            amount: amount,
            date: date,
            note: label,
            categoryId: categoryId,
            accountId: accountId.isEmpty ? nil : accountId,
            currency: currency.isEmpty ? nil : currency,
            tripId: tripId,
            planned: !paid,
            adhoc: true
        )
    }

    /// Mortgage principal + interest as two posted rows (web split behaviour).
    func addMortgageSplit(principal: Double, interest: Double, accountId: String, toAccountId: String, date: String, note: String, principalCategoryId: String, interestCategoryId: String) {
        let mate = UUID().uuidString
        var principalId = ""
        var interestId = ""
        if principal > 0 {
            let before = Set(transactions.map(\.id))
            addTransaction(type: "transfer", amount: principal, accountId: accountId, toAccountId: toAccountId, categoryId: principalCategoryId, date: date, note: note.isEmpty ? (Copy.zh ? "本金" : "Principal") : note)
            principalId = transactions.map(\.id).first { !before.contains($0) } ?? ""
        }
        if interest > 0 {
            let before = Set(transactions.map(\.id))
            addTransaction(type: "expense", amount: interest, accountId: accountId, toAccountId: "", categoryId: interestCategoryId, date: date, note: note.isEmpty ? (Copy.zh ? "利息" : "Interest") : note)
            interestId = transactions.map(\.id).first { !before.contains($0) } ?? ""
        }
        if !principalId.isEmpty, !interestId.isEmpty {
            var pRaw = txnRaw[principalId] ?? [:]
            var iRaw = txnRaw[interestId] ?? [:]
            pRaw["splitWithId"] = interestId
            iRaw["splitWithId"] = principalId
            pRaw["splitMate"] = mate
            iRaw["splitMate"] = mate
            txnRaw[principalId] = pRaw
            txnRaw[interestId] = iRaw
            persist()
        }
    }

    func applyYearlyDefaults(year: Int, salary: Double, expense: Double) {
        var plans = rawRows("yearlyPlans").map { dict -> YearlyPlanRow in
            YearlyPlanRow(id: str(dict["id"]), salary: num(dict["salary"]), other: num(dict["other"]), expense: num(dict["expense"]))
        }
        plans = YearlyProjectionCalc.applyDefaults(plans: plans, year: year, salary: salary, expense: expense)
        snapshot["yearlyPlans"] = plans.map { ["id": $0.id, "salary": $0.salary, "other": $0.other, "expense": $0.expense] as [String: Any] }
        persist()
    }

    func yearlyProjection(year: Int, today: String) -> YearlyProjectionResult {
        let currentYear = Int(TodayPage.dayKey(Date()).prefix(4)) ?? year
        let month0Now: Int
        if year > currentYear {
            month0Now = -1
        } else if year < currentYear {
            month0Now = 11
        } else {
            month0Now = max(0, (Int(today.dropFirst(5).prefix(2)) ?? 1) - 1)
        }
        let asOfDay = year == currentYear ? today : (year > currentYear ? "" : "\(year)-12-31")
        let plans = rawRows("yearlyPlans").map {
            YearlyPlanRow(id: str($0["id"]), salary: num($0["salary"]), other: num($0["other"]), expense: num($0["expense"]))
        }
        let cats = categories.map { (id: $0.id, name: $0.name, nameZh: $0.nameZh) }
        let posted = transactions.map {
            (date: $0.date, type: $0.type, amount: $0.amount, currency: $0.currency, planned: $0.planned, categoryId: $0.categoryId, payee: $0.payee)
        }
        let plannedIncome = transactions.filter { $0.planned && $0.type == "income" }.map {
            (date: $0.date, amount: $0.amount, currency: $0.currency, categoryId: $0.categoryId, payee: $0.payee, recurringId: str(txnRaw[$0.id]?["recurringId"]))
        }
        let plannedExpense = transactions.filter { $0.planned && $0.type == "expense" }.map {
            (date: $0.date, amount: $0.amount, currency: $0.currency, recurringId: str(txnRaw[$0.id]?["recurringId"]))
        }
        let adhoc = rawRows("adhocBudgets").map {
            (month: str($0["month"]), amount: num($0["amount"]), spent: num($0["spent"]))
        }
        return YearlyProjectionCalc.project(
            plans: plans,
            deposits: rawRows("deposits"),
            year: year,
            month0Now: month0Now,
            today: asOfDay,
            currentMonthCap: monthCap,
            recurring: rawRows("recurring"),
            posted: posted,
            plannedIncome: plannedIncome,
            plannedExpenseTxs: plannedExpense,
            adhoc: adhoc,
            categories: cats,
            toHKD: { amt, ccy in self.toHKD(amt, ccy) }
        )
    }

    func earliestRetire() -> EarliestRetire {
        let investable = investableNow()
        let month = TodayPage.monthKey(Date())
        let income = income(in: month)
        let spend = spent(in: month)
        let inputs = LifePlanCalc.parseLifePlan(
            from: snapshot,
            investableNow: investable,
            monthlyIncome: income,
            monthlySpend: spend
        ) ?? LifePlanInputs(
            currentAge: 40,
            plannedRetireAge: 65,
            planEndAge: 95,
            investableNow: investable,
            monthlyLifestyle: spend > 0 ? spend : 0,
            monthlyIncomeNow: income,
            monthlySpendNow: spend,
            preReturn: 0.05,
            postReturn: 0.03,
            inflation: 0.02
        )
        return LifePlanCalc.earliestSustainableRetireAge(inputs)
    }

    func deleteTransaction(_ id: String) {
        guard let tx = transactions.first(where: { $0.id == id }) else { return }
        let linked = adhocId(for: id)
        if !tx.planned { apply(tx, sign: -1) }
        transactions.removeAll { $0.id == id }
        txnRaw[id] = nil
        if !linked.isEmpty {
            // Drop the paired one-off when the expense is deleted.
            var rows = rawRows("adhocBudgets").filter { RawDict.text($0["id"]) != linked }
            replaceRawRows("adhocBudgets", rows)
        }
        persist()
    }

    private func apply(_ tx: Txn, sign: Double) {
        let refs = accounts.map {
            LedgerCalc.AccountRef(id: $0.id, currency: $0.currency, type: $0.type, balance: $0.balance)
        }
        let deltas = LedgerCalc.balanceDeltas(tx: txnRef(for: tx), accounts: refs, rates: rates)
        for row in deltas {
            guard let i = accounts.firstIndex(where: { $0.id == row.accountId }) else { continue }
            let digits = (accounts[i].currency == "JPY" || accounts[i].currency == "MILES") ? 0 : 2
            accounts[i].balance = LedgerCalc.roundMoney(accounts[i].balance + row.delta * sign, digits: digits)
            dirtyAccounts.insert(accounts[i].id)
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
        // Preserve unknown top-level keys (same policy as WebSnapshotIO.parse).
        var snap = dump
        for key in WebSnapshotIO.defaultEmptyArrayKeys {
            if snap[key] == nil { snap[key] = [] }
        }
        if snap["mortgage"] == nil { snap["mortgage"] = [] }
        if snap["retirement"] == nil { snap["retirement"] = [] }
        if snap["lifePlan"] == nil { snap["lifePlan"] = dump["lifePlans"] ?? [] }
        if let meta = (dump["meta"] as? [[String: Any]])?.first(where: { ($0["key"] as? String) == "settings" }) ?? (dump["meta"] as? [[String: Any]])?.first {
            if snap["schemaVersion"] == nil { snap["schemaVersion"] = meta["schemaVersion"] ?? 3 }
            if snap["annualTravelBudget"] == nil { snap["annualTravelBudget"] = meta["annualTravelBudget"] ?? 0 }
            if snap["defaultCurrency"] == nil { snap["defaultCurrency"] = meta["defaultCurrency"] ?? "HKD" }
            if snap["budgetTargetMode"] == nil, meta["budgetTargetMode"] != nil { snap["budgetTargetMode"] = meta["budgetTargetMode"] as Any }
            if snap["depositCategoryId"] == nil, meta["depositCategoryId"] != nil { snap["depositCategoryId"] = meta["depositCategoryId"] as Any }
        } else if snap["schemaVersion"] == nil {
            snap["schemaVersion"] = 3
        }
        applySnapshot(snap)
        return true
    }

    private func applySnapshot(_ obj: [String: Any]) {
        snapshot = obj
        dirtyAccounts.removeAll()
        dirtyTxns.removeAll()
        dirtyCats.removeAll()
        dirtyBudgets.removeAll()
        dirtyTrips.removeAll()
        tripRaw.removeAll()
        migrateDepositRatesIfNeeded()
        let acc = (obj["accounts"] as? [[String: Any]] ?? []).map { dict -> Account in
            let id = str(dict["id"])
            var raw = dict
            // Normalize holdingSync in the raw bag to Bool / omit so export matches web.
            if let hs = Self.parseHoldingSync(dict["holdingSync"]) {
                raw["holdingSync"] = hs
            } else {
                raw.removeValue(forKey: "holdingSync")
            }
            accountRaw[id] = raw
            return Account(id: id, name: str(dict["name"]), nameZh: str(dict["nameZh"]), type: str(dict["type"]), currency: str(dict["currency"], "HKD"), group: str(dict["group"], Copy.groupFor(str(dict["type"]))), balance: num(dict["balance"]), includeInNetWorth: dict["includeInNetWorth"] as? Bool ?? true, hidden: dict["hidden"] as? Bool ?? false, sortOrder: Int(num(dict["sortOrder"])), holdingSync: Self.parseHoldingSync(dict["holdingSync"]), fxToHkd: num(dict["fxToHkd"]))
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
            return Cap(id: id, label: str(dict["label"]), labelZh: str(dict["labelZh"]), categoryId: str(dict["categoryId"]), theme: str(dict["theme"]), monthly: num(dict["monthly"]), sortOrder: Int(num(dict["sortOrder"], 1_000_000)))
        }
        let tripRows = (obj["trips"] as? [[String: Any]] ?? []).map { decodeTrip($0) }
        var fx: [String: Double] = [:]
        for row in obj["fxRates"] as? [[String: Any]] ?? [] {
            let c = str(row["currency"])
            if !c.isEmpty { fx[c] = num(row["perHkd"], 1) }
        }
        let syncedAt = str(obj["lastFxSyncAt"])
        let applyUI = {
            self.accounts = acc
            self.transactions = txs
            self.categories = cats
            self.budgets = caps
            self.trips = tripRows
            self.rates = fx
            self.lastFxSyncAt = syncedAt
        }
        // Must apply synchronously so import→writeSnapshot sees the new rows (main.async raced before).
        if Thread.isMainThread {
            applyUI()
        } else {
            DispatchQueue.main.sync(execute: applyUI)
        }
    }

    private func writeSnapshot() {
        snapshot["schemaVersion"] = snapshot["schemaVersion"] ?? 3
        snapshot["accounts"] = accounts.map { a -> [String: Any] in
            var d = accountRaw[a.id] ?? [:]
            let dirty = dirtyAccounts.contains(a.id) || d.isEmpty
            d["id"] = a.id
            d["balance"] = a.balance
            // Always sync holdingSync from typed Bool? (migrates legacy strings).
            if let hs = a.holdingSync { d["holdingSync"] = hs } else { d.removeValue(forKey: "holdingSync") }
            if dirty {
                d["name"] = a.name
                d["nameZh"] = a.nameZh
                d["type"] = a.type
                d["currency"] = a.currency
                d["group"] = a.group
                d["includeInNetWorth"] = a.includeInNetWorth
                d["hidden"] = a.hidden
                d["sortOrder"] = a.sortOrder
                if a.fxToHkd != 0 { d["fxToHkd"] = a.fxToHkd }
                else { d.removeValue(forKey: "fxToHkd") }
            } else {
                // Clean import: do not materialise absent defaults; only refresh live balance / holdingSync.
                if d["name"] != nil { d["name"] = a.name }
                if d["nameZh"] != nil { d["nameZh"] = a.nameZh }
                if d["type"] != nil { d["type"] = a.type }
                if d["currency"] != nil { d["currency"] = a.currency }
                if d["group"] != nil { d["group"] = a.group }
                if d["includeInNetWorth"] != nil { d["includeInNetWorth"] = a.includeInNetWorth }
                if d["hidden"] != nil { d["hidden"] = a.hidden }
                if d["sortOrder"] != nil { d["sortOrder"] = a.sortOrder }
                if d["fxToHkd"] != nil {
                    if a.fxToHkd != 0 { d["fxToHkd"] = a.fxToHkd } else { d.removeValue(forKey: "fxToHkd") }
                }
            }
            accountRaw[a.id] = d
            return d
        }
        snapshot["transactions"] = transactions.map { t -> [String: Any] in
            var d = txnRaw[t.id] ?? [:]
            let dirty = dirtyTxns.contains(t.id) || d.isEmpty
            d["id"] = t.id
            d["type"] = t.type
            d["amount"] = t.amount
            d["date"] = t.date
            d["planned"] = t.planned
            if dirty {
                d["currency"] = t.currency
                d["accountId"] = t.accountId
                if t.toAccountId.isEmpty { d.removeValue(forKey: "toAccountId") } else { d["toAccountId"] = t.toAccountId }
                if t.categoryId.isEmpty { d.removeValue(forKey: "categoryId") } else { d["categoryId"] = t.categoryId }
                d["payee"] = t.payee
                d["payeeZh"] = t.payeeZh
                d["note"] = t.note
            } else {
                if d["currency"] != nil { d["currency"] = t.currency }
                if d["accountId"] != nil { d["accountId"] = t.accountId }
                if d["toAccountId"] != nil {
                    if t.toAccountId.isEmpty { d.removeValue(forKey: "toAccountId") } else { d["toAccountId"] = t.toAccountId }
                }
                if d["categoryId"] != nil {
                    if t.categoryId.isEmpty { d.removeValue(forKey: "categoryId") } else { d["categoryId"] = t.categoryId }
                }
                if d["payee"] != nil { d["payee"] = t.payee }
                if d["payeeZh"] != nil { d["payeeZh"] = t.payeeZh }
                if d["note"] != nil { d["note"] = t.note }
            }
            txnRaw[t.id] = d
            return d
        }
        snapshot["categories"] = categories.map { c -> [String: Any] in
            var d = catRaw[c.id] ?? [:]
            let dirty = dirtyCats.contains(c.id) || d.isEmpty
            d["id"] = c.id
            if dirty {
                d["name"] = c.name
                d["nameZh"] = c.nameZh
                d["kind"] = c.kind
                d["sortOrder"] = c.sortOrder
                if !c.parentId.isEmpty { d["parentId"] = c.parentId }
                else { d.removeValue(forKey: "parentId") }
            } else {
                if d["name"] != nil { d["name"] = c.name }
                if d["nameZh"] != nil { d["nameZh"] = c.nameZh }
                if d["kind"] != nil { d["kind"] = c.kind }
                if d["sortOrder"] != nil { d["sortOrder"] = c.sortOrder }
                if d["parentId"] != nil {
                    if c.parentId.isEmpty { d.removeValue(forKey: "parentId") } else { d["parentId"] = c.parentId }
                }
            }
            catRaw[c.id] = d
            return d
        }
        snapshot["budgets"] = budgets.map { b -> [String: Any] in
            var d = budgetRaw[b.id] ?? [:]
            let dirty = dirtyBudgets.contains(b.id) || d.isEmpty
            d["id"] = b.id
            d["monthly"] = b.monthly
            if dirty {
                d["label"] = b.label
                d["labelZh"] = b.labelZh
                if !b.categoryId.isEmpty { d["categoryId"] = b.categoryId }
                d["sortOrder"] = b.sortOrder
                if !b.theme.isEmpty { d["theme"] = b.theme } else { d.removeValue(forKey: "theme") }
            } else {
                if d["label"] != nil { d["label"] = b.label }
                if d["labelZh"] != nil { d["labelZh"] = b.labelZh }
                if d["categoryId"] != nil {
                    if b.categoryId.isEmpty { d.removeValue(forKey: "categoryId") } else { d["categoryId"] = b.categoryId }
                }
                if d["sortOrder"] != nil { d["sortOrder"] = b.sortOrder }
                if d["theme"] != nil {
                    if b.theme.isEmpty { d.removeValue(forKey: "theme") } else { d["theme"] = b.theme }
                }
            }
            budgetRaw[b.id] = d
            return d
        }
        snapshot["trips"] = trips.map { encodeTrip($0) }
    }

    private static func message(_ result: LedgerStore.Result) -> String {
        switch result.reason {
        case "local-only", "skipped", "needs-access":
            return Copy.zh ? "已存到本機（iCloud 暫時關閉）" : "Saved on this device (iCloud temporarily off)"
        case "ok": return Copy.zh ? "已備份到 iCloud" : "Backed up to iCloud"
        case "signed-out": return Copy.zh ? "未登入 iCloud。請到「設定」登入。" : "Not signed in to iCloud."
        case "no-container": return Copy.zh ? "未開到 iCloud 容器。" : "iCloud container is unavailable."
        case "write-failed": return Copy.zh ? "iCloud 寫入失敗（\(result.detail ?? "")）" : "iCloud write failed (\(result.detail ?? ""))"
        case "local-failed": return Copy.zh ? "本機儲存失敗（\(result.detail ?? "")）" : "Local save failed (\(result.detail ?? ""))"
        default: return Copy.zh ? "未允許 iCloud" : "iCloud access is off"
        }
    }

    /// Web `holdingSync?: boolean`. Accept bool, legacy "1"/"0"/"true"/"false", and treat
    /// other non-empty strings as true (old free-text sync key UI). Empty / missing → nil.
    private static func parseHoldingSync(_ value: Any?) -> Bool? {
        guard let value else { return nil }
        if let b = value as? Bool { return b }
        // JSONSerialization encodes JSON bool as NSNumber; prefer CFBoolean when available.
        if let n = value as? NSNumber {
            let typeID = CFGetTypeID(n as CFTypeRef)
            if typeID == CFBooleanGetTypeID() {
                return n.boolValue
            }
            // Legacy numeric 0/1 only
            let d = n.doubleValue
            if d == 0 { return false }
            if d == 1 { return true }
            return nil
        }
        if let s = value as? String {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if t.isEmpty { return nil }
            if t == "0" || t == "false" || t == "no" { return false }
            if t == "1" || t == "true" || t == "yes" { return true }
            // Old free-text "Holding sync key" — any other non-empty string meant on.
            return true
        }
        return nil
    }

    /// TD `rate` is percent on web (2.8). Older iOS builds saved a fraction (0.028).
    /// Heuristic: only migrate when 0 < rate ≤ 1 so a real 0.5% stays rare-but-possible
    /// as 0.5 and is NOT multiplied; values already > 1 (2.8) stay put. Documented trade-off.
    private func migrateDepositRatesIfNeeded() {
        guard var rows = snapshot["deposits"] as? [[String: Any]] else { return }
        var changed = false
        for i in rows.indices {
            let r = num(rows[i]["rate"])
            // Conservative: treat (0, 1] as a mistaken fraction from the old editor.
            if r > 0, r <= 1 {
                rows[i]["rate"] = r * 100
                changed = true
            }
        }
        if changed { snapshot["deposits"] = rows }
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
