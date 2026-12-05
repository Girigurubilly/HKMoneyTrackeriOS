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
}
