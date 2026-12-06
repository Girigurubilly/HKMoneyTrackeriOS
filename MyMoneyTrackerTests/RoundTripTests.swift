import XCTest
@testable import MyMoneyTracker

/// Golden import→export round-trip. Run on a Mac: Product → Test.
final class RoundTripTests: XCTestCase {
    func testHoldingSyncBoolRoundTrip() throws {
        let fixture = Self.richFixture()
        let data = try JSONSerialization.data(withJSONObject: fixture)
        let book = Book()
        XCTAssertEqual(book.importWebJSONData(data), "ok")
        let outData = try book.exportWebJSONData()
        let out = try JSONSerialization.jsonObject(with: outData) as! [String: Any]
        let accounts = out["accounts"] as! [[String: Any]]
        let byId = Dictionary(uniqueKeysWithValues: accounts.map { ($0["id"] as! String, $0) })
        XCTAssertEqual(byId["a-sync"]?["holdingSync"] as? Bool, true)
        XCTAssertEqual(byId["a-nosync"]?["holdingSync"] as? Bool, false)
        XCTAssertNil(byId["a-absent"]?["holdingSync"])
    }

    func testDepositRatePercentPreserved() throws {
        let fixture = Self.richFixture()
        let data = try JSONSerialization.data(withJSONObject: fixture)
        let book = Book()
        XCTAssertEqual(book.importWebJSONData(data), "ok")
        let outData = try book.exportWebJSONData()
        let out = try JSONSerialization.jsonObject(with: outData) as! [String: Any]
        let deposits = out["deposits"] as! [[String: Any]]
        let td = deposits.first { ($0["id"] as? String) == "d1" }!
        XCTAssertEqual(td["rate"] as? Double, 2.8, accuracy: 0.0001)
    }

    func testLifePlanUnknownKeysSurviveOpenSave() throws {
        let fixture = Self.richFixture()
        let data = try JSONSerialization.data(withJSONObject: fixture)
        let book = Book()
        XCTAssertEqual(book.importWebJSONData(data), "ok")
        // Open+save without touching extra fields.
        let inputs = LifePlanInputs(
            currentAge: 40, plannedRetireAge: 65, planEndAge: 95,
            investableNow: 0, monthlyLifestyle: 20000,
            monthlyIncomeNow: 0, monthlySpendNow: 20000,
            preReturn: 0.05, postReturn: 0.03, inflation: 0.02
        )
        book.saveLifePlan(inputs)
        let outData = try book.exportWebJSONData()
        let out = try JSONSerialization.jsonObject(with: outData) as! [String: Any]
        let life = out["lifePlan"] as? [[String: Any]] ?? out["lifePlans"] as? [[String: Any]]
        XCTAssertNotNil(life)
        let row = life!.first!
        XCTAssertNotNil(row["currentJob"])
        XCTAssertNotNil(row["spendingStages"])
        XCTAssertNotNil(row["mortgage"])
        XCTAssertNotNil(row["publicAnnuity"])
    }

    func testLosslessTopLevelAndTripExtras() throws {
        let fixture = Self.richFixture()
        let data = try JSONSerialization.data(withJSONObject: fixture)
        let book = Book()
        XCTAssertEqual(book.importWebJSONData(data), "ok")
        let outData = try book.exportWebJSONData()
        let out = try JSONSerialization.jsonObject(with: outData) as! [String: Any]
        XCTAssertEqual(out["lastFxSyncAt"] as? String, "2026-12-01T00:00:00Z")
        XCTAssertNotNil(out["fcConfirmedFacts"])
        XCTAssertNotNil(out["fcOpenGaps"])
        XCTAssertNotNil(out["tripLibrary"])
        let trips = out["trips"] as! [[String: Any]]
        let trip = trips.first { ($0["id"] as? String) == "tr1" }!
        XCTAssertEqual(trip["customFlag"] as? String, "keep-me")
        let txs = out["transactions"] as! [[String: Any]]
        let tx = txs.first { ($0["id"] as? String) == "t-fx" }!
        XCTAssertEqual(tx["destAmount"] as? Double, 100, accuracy: 0.001)
        XCTAssertEqual(tx["fxToHkd"] as? Double, 7.8, accuracy: 0.001)
        // EN/ZH distinction preserved when untouched
        let cats = out["categories"] as! [[String: Any]]
        let food = cats.first { ($0["id"] as? String) == "c-food" }!
        XCTAssertEqual(food["name"] as? String, "Food")
        XCTAssertEqual(food["nameZh"] as? String, "飲食")
    }

    func testGoldenDiffMostlyEmpty() throws {
        let fixture = Self.richFixture()
        let data = try JSONSerialization.data(withJSONObject: fixture)
        let parsed = try WebSnapshotIO.parse(data)
        let book = Book()
        XCTAssertEqual(book.importWebJSONData(data), "ok")
        let outData = try book.exportWebJSONData()
        let out = try JSONSerialization.jsonObject(with: outData) as! [String: Any]
        let diffs = Self.diffKeys(parsed, out, path: "")
        let unexpected = diffs.filter { key in
            let leaf = key.split(separator: ".").last.map(String.init) ?? key
            return !WebSnapshotIO.roundTripWhitelist.contains(leaf)
                && !key.hasSuffix(".exportedAt")
                && !key.hasSuffix(".lifePlans")
                // holdingSync string→bool migration is intentional
                && !key.contains("holdingSync")
        }
        XCTAssertTrue(unexpected.isEmpty, "Unexpected round-trip diffs: \(unexpected.prefix(20))")
    }

    func testSpentIncludesTransferExpenseAndDescendants() {
        let rates = ["USD": 7.8]
        let cats: [(id: String, parentId: String, kind: String, theme: String)] = [
            ("c-food", "", "expense", "living"),
            ("c-lunch", "c-food", "expense", "living"),
        ]
        let txs: [LedgerCalc.TxnRef] = [
            .init(id: "1", type: "expense", currency: "HKD", accountId: "a", toAccountId: "", amount: 50, planned: false, destAmount: nil, fxToHkd: nil, milesType: "earn", countsAsExpense: false, categoryId: "c-lunch", date: "2026-12-02"),
            .init(id: "2", type: "transfer", currency: "HKD", accountId: "a", toAccountId: "b", amount: 20, planned: false, destAmount: nil, fxToHkd: nil, milesType: "earn", countsAsExpense: true, categoryId: "c-food", date: "2026-12-03"),
            .init(id: "3", type: "expense", currency: "USD", accountId: "a", toAccountId: "", amount: 10, planned: false, destAmount: nil, fxToHkd: 8.0, milesType: "earn", countsAsExpense: false, categoryId: "c-food", date: "2026-12-04"),
        ]
        let parent = LedgerCalc.spentInMonth(txs: txs, month: "2026-12", rates: rates, categoryId: "c-food", theme: nil, categories: cats)
        // 50 + 20 + 10*8 frozen = 150
        XCTAssertEqual(parent, 150, accuracy: 0.01)
        let theme = LedgerCalc.spentInMonth(txs: txs, month: "2026-12", rates: rates, categoryId: nil, theme: "living", categories: cats)
        XCTAssertEqual(theme, 150, accuracy: 0.01)
    }

    func testBalanceDeltasDestAmountAndPayDown() {
        let accounts = [
            LedgerCalc.AccountRef(id: "cash", currency: "HKD", type: "cash", balance: 1000),
            LedgerCalc.AccountRef(id: "cc", currency: "HKD", type: "credit", balance: 500),
        ]
        let tx = LedgerCalc.TxnRef(
            id: "t", type: "transfer", currency: "HKD", accountId: "cash", toAccountId: "cc",
            amount: 100, planned: false, destAmount: 100, fxToHkd: nil, milesType: "earn",
            countsAsExpense: false, categoryId: "", date: "2026-12-01"
        )
        let deltas = LedgerCalc.balanceDeltas(tx: tx, accounts: accounts, rates: [:])
        XCTAssertEqual(deltas.first { $0.accountId == "cash" }?.delta, -100)
        XCTAssertEqual(deltas.first { $0.accountId == "cc" }?.delta, -100) // pay down positive debt
    }

    // MARK: - Fixture

    static func richFixture() -> [String: Any] {
        [
            "schemaVersion": 3,
            "defaultCurrency": "HKD",
            "lastFxSyncAt": "2026-12-01T00:00:00Z",
            "fcConfirmedFacts": ["fact-a"],
            "fcOpenGaps": ["gap-b"],
            "tripLibrary": [["id": "lib1", "name": "Ideas"]],
            "accounts": [
                ["id": "a-sync", "name": "Broker", "nameZh": "券商", "type": "investment", "currency": "HKD", "balance": 1, "includeInNetWorth": true, "group": "invest", "holdingSync": true],
                ["id": "a-nosync", "name": "Broker2", "nameZh": "券商2", "type": "investment", "currency": "HKD", "balance": 2, "includeInNetWorth": true, "group": "invest", "holdingSync": false],
                ["id": "a-absent", "name": "Cash", "nameZh": "現金", "type": "cash", "currency": "HKD", "balance": 100, "includeInNetWorth": true, "group": "cash"],
                ["id": "a-usd", "name": "USD", "nameZh": "美元", "type": "cash", "currency": "USD", "balance": 50, "includeInNetWorth": true, "group": "cash"],
            ],
            "categories": [
                ["id": "c-food", "name": "Food", "nameZh": "飲食", "kind": "expense", "sortOrder": 1, "theme": "living"],
                ["id": "c-lunch", "name": "Lunch", "nameZh": "午餐", "kind": "expense", "parentId": "c-food", "sortOrder": 2, "theme": "living"],
            ],
            "transactions": [
                [
                    "id": "t-fx", "type": "transfer", "amount": 780, "currency": "HKD",
                    "accountId": "a-absent", "toAccountId": "a-usd", "date": "2026-11-01",
                    "payee": "Move", "payeeZh": "轉帳", "note": "Move", "planned": false,
                    "destAmount": 100, "fxToHkd": 7.8,
                ],
                [
                    "id": "t-exp", "type": "expense", "amount": 12, "currency": "HKD",
                    "accountId": "a-absent", "categoryId": "c-lunch", "date": "2026-12-01",
                    "payee": "Cafe", "payeeZh": "咖啡", "note": "Cafe", "planned": false,
                ],
            ],
            "recurring": [],
            "budgets": [
                ["id": "b-month-total", "label": "Month", "labelZh": "本月", "monthly": 20000, "sortOrder": -1],
            ],
            "trips": [
                [
                    "id": "tr1", "name": "Tokyo", "nameZh": "東京", "destination": "TYO",
                    "start": "2026-06-01", "end": "2026-06-05", "status": "planning",
                    "cashBudget": 10000, "cashSaved": 0, "milesTarget": 0, "milesSaved": 0, "monthlyCash": 0,
                    "customFlag": "keep-me",
                ],
            ],
            "deposits": [
                ["id": "d1", "bank": "HSBC", "amount": 100000, "rate": 2.8, "currency": "HKD", "startDate": "2026-01-01", "endDate": "2026-07-01", "interest": 1400],
            ],
            "fxRates": [
                ["id": "USD", "currency": "USD", "perHkd": 7.8, "source": "manual"],
            ],
            "adhocBudgets": [],
            "goals": [],
            "allowances": [],
            "oneOffs": [],
            "snapshots": [],
            "promoSavings": [],
            "yearlyPlans": [],
            "wishlist": [],
            "holdings": [],
            "retirementAccounts": [],
            "retirementAssetAccess": [],
            "lifePlan": [[
                "personal": ["currentAge": 40, "plannedRetireAge": 65, "planEndAge": 95],
                "spend": ["monthlyLifestyle": 20000],
                "returns": ["preReturn": 0.05, "postReturn": 0.03, "inflation": 0.02],
                "currentJob": ["title": "Eng", "monthlyPay": 50000],
                "spendingStages": [["fromAge": 65, "monthly": 18000]],
                "mortgage": ["balance": 1_000_000],
                "inheritedProperty": ["value": 0],
                "publicAnnuity": ["monthly": 0],
            ]],
        ]
    }

    /// Shallow+nested key paths that differ (values compared via description).
    static func diffKeys(_ a: Any, _ b: Any, path: String) -> [String] {
        if let ad = a as? [String: Any], let bd = b as? [String: Any] {
            var out: [String] = []
            let keys = Set(ad.keys).union(bd.keys)
            for k in keys.sorted() {
                let p = path.isEmpty ? k : "\(path).\(k)"
                switch (ad[k], bd[k]) {
                case (nil, _): out.append(p + " (missing in a)")
                case (_, nil): out.append(p + " (missing in b)")
                case let (av?, bv?): out += diffKeys(av, bv, path: p)
                }
            }
            return out
        }
        if let aa = a as? [[String: Any]], let bb = b as? [[String: Any]] {
            // Compare by id when present
            func idMap(_ rows: [[String: Any]]) -> [String: [String: Any]] {
                Dictionary(uniqueKeysWithValues: rows.compactMap { r in
                    guard let id = r["id"] as? String else { return nil }
                    return (id, r)
                })
            }
            let am = idMap(aa), bm = idMap(bb)
            if !am.isEmpty || !bm.isEmpty {
                var out: [String] = []
                for id in Set(am.keys).union(bm.keys).sorted() {
                    let p = "\(path)[\(id)]"
                    switch (am[id], bm[id]) {
                    case (nil, _): out.append(p + " (missing in a)")
                    case (_, nil): out.append(p + " (missing in b)")
                    case let (av?, bv?): out += diffKeys(av, bv, path: p)
                    }
                }
                return out
            }
        }
        let as_ = String(describing: a)
        let bs = String(describing: b)
        if as_ != bs {
            // Numeric tolerance
            if let an = a as? NSNumber, let bn = b as? NSNumber, abs(an.doubleValue - bn.doubleValue) < 0.0001 {
                return []
            }
            if as_ == bs { return [] }
            return [path]
        }
        return []
    }
}
