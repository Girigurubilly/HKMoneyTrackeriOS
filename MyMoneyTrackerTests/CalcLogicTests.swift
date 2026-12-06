import XCTest
@testable import MyMoneyTracker

/// Run these on Mac with Xcode (Product → Test) once a unit-test target is attached,
/// or call the assertions from a local scheme. They document the High-item contracts.
final class CalcLogicTests: XCTestCase {
    func testRegularsQuarterlyOccurrence() {
        let row: [String: Any] = [
            "frequency": "quarterly",
            "nextDate": "2026-01-15",
            "chargedDay": 15,
            "type": "expense",
            "amount": 300,
        ]
        XCTAssertEqual(RegularsCalc.occurrenceCount(row, year: 2026, month0: 0), 1) // Jan
        XCTAssertEqual(RegularsCalc.occurrenceCount(row, year: 2026, month0: 1), 0) // Feb
        XCTAssertEqual(RegularsCalc.occurrenceCount(row, year: 2026, month0: 3), 1) // Apr
        XCTAssertEqual(RegularsCalc.dueDatesInMonth(row, month: "2026-04"), ["2026-04-15"])
    }

    func testRegularsYearlyAndMonthly() {
        let yearly: [String: Any] = ["frequency": "yearly", "nextDate": "2026-08-20", "type": "income", "amount": 1000]
        XCTAssertEqual(RegularsCalc.occurrenceCount(yearly, year: 2026, month0: 7), 1)
        XCTAssertEqual(RegularsCalc.occurrenceCount(yearly, year: 2026, month0: 6), 0)
        let monthly: [String: Any] = ["frequency": "monthly", "nextDate": "2026-03-05", "type": "expense", "amount": 10]
        XCTAssertEqual(RegularsCalc.occurrenceCount(monthly, year: 2027, month0: 11), 1)
    }

    func testAddLinkParse() {
        let draft = AddLinkParse.parse(query: "?add=expense&amount=HK$12.50&merchant=Starbucks&card=HSBC%20Red")
        XCTAssertEqual(draft?.type, "expense")
        XCTAssertEqual(draft?.amount, 12.5)
        XCTAssertEqual(draft?.merchant, "Starbucks")
        XCTAssertEqual(draft?.cardHint, "HSBC Red")
        XCTAssertNil(AddLinkParse.parse(query: "?amount=12&merchant=X"))
        XCTAssertNil(AddLinkParse.parseAmount("abc"))
        XCTAssertEqual(AddLinkParse.parseAmount("1,234.50"), 1234.5)
    }

    func testDepositInterestMaturityMonthOnly() {
        let deposits: [[String: Any]] = [
            ["endDate": "2026-03-10", "interest": 100, "currency": "HKD"],
            ["endDate": "2026-04-01", "interest": 50, "currency": "HKD"],
        ]
        let mar = DepositInterestCalc.monthlyDepositInterest(deposits: deposits, year: 2026, month0: 2) { $0 }
        let apr = DepositInterestCalc.monthlyDepositInterest(deposits: deposits, year: 2026, month0: 3) { $0 }
        XCTAssertEqual(mar, 100)
        XCTAssertEqual(apr, 50)
    }

    func testYearlyDefaultsKeepOther() {
        let plans = [YearlyPlanRow(id: "2027-01", salary: 1, other: 999, expense: 2)]
        let next = YearlyProjectionCalc.applyDefaults(plans: plans, year: 2027, salary: 40_000, expense: 20_000)
        let jan = next.first { $0.id == "2027-01" }!
        XCTAssertEqual(jan.salary, 40_000)
        XCTAssertEqual(jan.expense, 20_000)
        XCTAssertEqual(jan.other, 999)
    }

    func testYearlyOtherFromQuarterlyRegular() {
        let recurring: [[String: Any]] = [[
            "id": "r1", "type": "income", "frequency": "quarterly", "nextDate": "2027-02-01",
            "amount": 3000, "currency": "HKD", "categoryId": "bonus", "label": "Bonus",
        ]]
        let cats = [(id: "bonus", name: "Bonus", nameZh: "花紅")]
        let feb = YearlyProjectionCalc.plannedOtherIncome(
            recurring: recurring, plannedTxs: [], categories: cats, year: 2027, month0: 1, toHKD: { a, _ in a }
        )
        let mar = YearlyProjectionCalc.plannedOtherIncome(
            recurring: recurring, plannedTxs: [], categories: cats, year: 2027, month0: 2, toHKD: { a, _ in a }
        )
        XCTAssertEqual(feb, 3000)
        XCTAssertEqual(mar, 0)
    }

    func testWebSnapshotRejectsEmpty() {
        let empty = try? JSONSerialization.data(withJSONObject: ["schemaVersion": 3])
        XCTAssertThrowsError(try WebSnapshotIO.parse(empty!))
    }

    func testWebSnapshotRoundTripAccounts() throws {
        let snap: [String: Any] = [
            "schemaVersion": 3,
            "accounts": [["id": "a1", "name": "Cash", "nameZh": "現金", "type": "cash", "currency": "HKD", "balance": 10, "includeInNetWorth": true, "group": "cash"]],
            "transactions": [["id": "t1", "type": "expense", "amount": 5, "currency": "HKD", "accountId": "a1", "date": "2026-01-02", "planned": false]],
            "categories": [],
            "recurring": [],
        ]
        let data = try JSONSerialization.data(withJSONObject: snap)
        let parsed = try WebSnapshotIO.parse(data)
        XCTAssertEqual((parsed["accounts"] as? [[String: Any]])?.count, 1)
        let encoded = try WebSnapshotIO.encode(parsed)
        XCTAssertFalse(encoded.isEmpty)
    }

    func testEarliestRetireAlreadyWhenPotHuge() {
        let plan = LifePlanInputs(
            currentAge: 50, plannedRetireAge: 65, planEndAge: 85,
            investableNow: 50_000_000, monthlyLifestyle: 20_000,
            monthlyIncomeNow: 50_000, monthlySpendNow: 20_000,
            preReturn: 0.04, postReturn: 0.03, inflation: 0.02
        )
        let result = LifePlanCalc.earliestSustainableRetireAge(plan)
        XCTAssertEqual(result.kind, .already)
    }

    func testEarliestRetireNeverWhenEmpty() {
        let plan = LifePlanInputs(
            currentAge: 40, plannedRetireAge: 65, planEndAge: 90,
            investableNow: 0, monthlyLifestyle: 50_000,
            monthlyIncomeNow: 0, monthlySpendNow: 50_000,
            preReturn: 0.04, postReturn: 0.03, inflation: 0.02
        )
        let result = LifePlanCalc.earliestSustainableRetireAge(plan)
        XCTAssertEqual(result.kind, .never)
    }

    func testHoldingsNormalize() {
        XCTAssertEqual(HoldingsCalc.normalizeSymbol(market: "hk", raw: "5"), "0005")
        XCTAssertEqual(HoldingsCalc.normalizeSymbol(market: "us", raw: "aapl"), "AAPL")
    }

    func testHoldingsMarketValue() {
        let rows = HoldingsCalc.parse([[
            "id": "1", "symbol": "2800", "name": "Tracker", "market": "hk",
            "quantity": 100, "currency": "HKD", "lastPrice": 20, "avgCost": 18
        ]])
        XCTAssertEqual(rows.first?.marketValue, 2000)
        XCTAssertEqual(rows.first?.gain, 200)
    }

    func testReportSeriesMonths() {
        let pts = ReportSeriesCalc.monthsBack(3, income: { _ in 10 }, spent: { _ in 4 })
        XCTAssertEqual(pts.count, 3)
        XCTAssertEqual(pts.last?.net, 6)
    }

    func testTripPhaseAndBudget() {
        let trip = Trip(
            id: "t1", name: "Tokyo", nameZh: "東京", destination: "Tokyo",
            start: "2026-06-01", end: "2026-06-05", status: "booked",
            cashBudget: 10000, cashSaved: 0, milesTarget: 0, milesSaved: 0, monthlyCash: 0,
            plannerId: "", plannerTitle: "", plannerEstimateAmount: 0, plannerEstimateAt: "", plannerEstimateCount: 0
        )
        XCTAssertEqual(TripsCalc.phase(trip, today: "2026-06-03"), .on)
        XCTAssertEqual(TripsCalc.phase(trip, today: "2026-05-01"), .upcoming)
        XCTAssertEqual(TripsCalc.phase(trip, today: "2026-07-01"), .past)
        let split = TripsCalc.moneySplit(
            linked: [(amount: 1000, currency: "HKD", planned: false), (amount: 500, currency: "HKD", planned: true)],
            adhocScheduled: [(amount: 200, currency: "HKD")],
            toHKD: { a, _ in a }
        )
        XCTAssertEqual(split.paid, 1000)
        XCTAssertEqual(split.scheduled, 700)
        let used = TripsCalc.budgetUsed(spent: split.total, budget: 10000)
        XCTAssertEqual(used.remaining, 8300)
        let days = TripsCalc.days(start: "2026-06-01", end: "2026-06-03")
        XCTAssertEqual(days, ["2026-06-01", "2026-06-02", "2026-06-03"])
        let idx = TripsCalc.dayIndex(start: "2026-06-01", end: "2026-06-05", iso: "2026-06-03")
        XCTAssertEqual(idx.day, 3)
        XCTAssertEqual(idx.total, 5)
    }

    func testYearCompareRanges() {
        let same = ReportSeriesCalc.yearCompareRanges(today: "2026-09-03", mode: "same-stage")
        XCTAssertEqual(same.thisFrom, "2026-01-01")
        XCTAssertEqual(same.thisTo, "2026-09-03")
        XCTAssertEqual(same.lastFrom, "2025-01-01")
        XCTAssertEqual(same.lastTo, "2025-09-03")
        let full = ReportSeriesCalc.yearCompareRanges(today: "2026-09-03", mode: "full-last-year")
        XCTAssertEqual(full.lastTo, "2025-12-31")
        let proj = ReportSeriesCalc.yearCompareRanges(today: "2026-09-03", mode: "projected-year")
        XCTAssertEqual(proj.thisTo, "2026-12-31")
    }

    func testLifePlanYearPath() {
        let plan = LifePlanInputs(
            currentAge: 40, plannedRetireAge: 65, planEndAge: 70,
            investableNow: 1_000_000, monthlyLifestyle: 20_000,
            monthlyIncomeNow: 50_000, monthlySpendNow: 25_000,
            preReturn: 0.05, postReturn: 0.03, inflation: 0.02
        )
        let path = LifePlanCalc.yearPath(plan: plan, retireAge: 65)
        XCTAssertFalse(path.isEmpty)
        XCTAssertEqual(path.first?.stage, "work")
        XCTAssertTrue(path.contains { $0.stage == "retire" })
        let earliest = LifePlanCalc.earliestSustainableRetireAge(plan)
        XCTAssertTrue([EarliestRetireKind.found, .already, .never].contains(earliest.kind))
    }

    func testCashflowCustomBounds() {
        let b = ReportSeriesCalc.bounds(preset: "custom", today: "2026-12-05", customFrom: "2026-03-01", customTo: "2026-03-31")
        XCTAssertEqual(b.0, "2026-03-01")
        XCTAssertEqual(b.1, "2026-03-31")
    }

    func testTripEstimateDecodeRoundTripShape() {
        // {"v":1,"trip":"Tokyo","tripId":"t1","bookId":"b1","start":"2026-06-01","end":"2026-06-05","count":2,"guess":0,"lines":[{"category":"hotel","currency":"HKD","amount":1000},{"category":"meal","currency":"USD","amount":10}]}
        let json = Data(#"{"v":1,"trip":"Tokyo","tripId":"t1","bookId":"b1","start":"2026-06-01","end":"2026-06-05","count":2,"guess":0,"lines":[{"category":"hotel","currency":"HKD","amount":1000},{"category":"meal","currency":"USD","amount":10}]}"#.utf8)
        let b64 = json.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .trimmingCharacters(in: CharacterSet(charactersIn: "="))
        let est = TripLinkParse.decodeEstimate(b64)
        XCTAssertEqual(est?.tripId, "t1")
        XCTAssertEqual(est?.lines.count, 2)
        let sum = TripLinkParse.estimateInHKD(est!) { amount, ccy in ccy == "USD" ? amount * 7.8 : amount }
        XCTAssertEqual(sum.total, (1000 + 78).rounded())
        XCTAssertNotNil(TripLinkParse.estimateFromHash("#estimate=\(b64)"))
        XCTAssertNil(TripLinkParse.estimateFromHash("#proposal=abc"))
    }

    func testDepositSummarize() {
        let deposits: [[String: Any]] = [
            ["amount": 10000, "interest": 100, "currency": "HKD", "endDate": "2027-01-01"],
            ["amount": 5000, "interest": 50, "currency": "HKD", "endDate": "2026-01-01"],
        ]
        let s = DepositInterestCalc.summarize(deposits: deposits, today: "2026-06-01") { $0 }
        XCTAssertEqual(s.depHKD, 10000)
        XCTAssertEqual(s.realizedHKD, 50)
        XCTAssertEqual(s.unrealizedAfterYearHKD, 100)
    }

    func testHoldingsCSVDetectsHeader() {
        let csv = "Symbol,Quantity,Price,Currency\nAAPL,10,100,USD\n0005,100,50,HKD\n"
        let parsed = HoldingsCalc.parseHoldingsFile(csv)
        XCTAssertEqual(parsed.rows.count, 2)
        XCTAssertEqual(parsed.rows.first?.symbol, "AAPL")
    }

    func testMortgagePaymentPositive() {
        let pay = MortgageCalc.monthlyPayment(principal: 1_000_000, annualRate: 0.03, months: 360)
        XCTAssertGreaterThan(pay, 0)
        XCTAssertLessThan(pay, 1_000_000)
    }

    func testYearProjectionCompareRows() {
        let proj = YearlyProjectionResult(
            rows: (0..<12).map { YearlyMonthRow(month0: $0, id: String(format: "2026-%02d", $0+1), salary: 100, other: 10, expense: 80, planExpense: 80, depInt: 5, income: 115, saving: 35, isCurrent: $0 == 0, fromLedger: false, otherLocked: true, incomeLocked: false) },
            yearIncome: 115 * 12, yearExpense: 80 * 12, yearSaving: 35 * 12,
            asOfIncome: 115, asOfExpense: 80, asOfSaving: 35
        )
        let posted: [(String, String, Double, String, Bool, String, String)] = [
            ("2025-03-01", "income", 200, "HKD", false, "salary", "Pay"),
            ("2025-03-02", "expense", 50, "HKD", false, "food", "Lunch"),
        ]
        let cmp = ReportSeriesCalc.yearProjectionCompare(
            projection: proj, year: 2026, lastYearPosted: posted,
            categories: [(id: "salary", name: "Salary", nameZh: "薪金")],
            toHKD: { a, _ in a }
        )
        XCTAssertEqual(cmp.rows.first { $0.id == "salary" }?.thisYear, 1200)
        XCTAssertEqual(cmp.lastExpense, 50)
    }

    func testFxFetchParseAndHkdSupplement() {
        let frank: [String: Any] = [
            "date": "2026-12-06",
            "rates": ["USD": 0.1282, "JPY": 19.5, "EUR": 0.118],
        ]
        let rows = FxFetch.parseFrankfurter(frank)
        XCTAssertEqual(rows.count, 3)
        let usd = rows.first { $0.currency == "USD" }!
        XCTAssertEqual(usd.asOf, "2026-12-06")
        XCTAssertEqual(usd.source, "frankfurter.dev")
        XCTAssertEqual(usd.perHkd, 1 / 0.1282, accuracy: 0.0001)

        let er: [String: Any] = [
            "date": "2026-12-05",
            "rates": ["TWD": 4.05, "MOP": 1.03, "USD": 0.128],
        ]
        let erRows = FxFetch.parseErApi(er)
        let merged = FxFetch.mergeRates(erRows, rows)
        // Frankfurter USD wins on overlap
        let mergedUsd = merged.first { $0.currency == "USD" }!
        XCTAssertEqual(mergedUsd.source, "frankfurter.dev")
        XCTAssertTrue(merged.contains { $0.currency == "TWD" })

        let rates = Dictionary(uniqueKeysWithValues: merged.map { ($0.currency, $0.perHkd) })
        XCTAssertNil(Copy.hkdSupplement(amount: 100, currency: "HKD", rates: rates))
        XCTAssertNil(Copy.hkdSupplement(amount: 0, currency: "USD", rates: rates))
        let remark = Copy.hkdSupplement(amount: 100, currency: "USD", rates: rates)
        XCTAssertNotNil(remark)
        XCTAssertTrue(remark!.contains("≈") || remark!.contains("約"))
        let frozen = Copy.hkdSupplement(amount: 100, currency: "USD", rates: rates, fxToHkd: 7.8)
        XCTAssertNotNil(frozen)
    }
}
