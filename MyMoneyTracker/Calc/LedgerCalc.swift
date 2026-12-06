import Foundation

/// Port of web `src/lib/calc/ledger.ts` balance / spend helpers (frozen FX aware).
enum LedgerCalc {
    static func isSpendLike(type: String, countsAsExpense: Bool) -> Bool {
        type == "expense" || (type == "transfer" && countsAsExpense)
    }

    static func isDebtAccount(type: String) -> Bool {
        type == "mortgage" || type == "loan" || type == "credit"
    }

    /// Move a liability toward zero.
    static func payDownDelta(balance: Double, amount: Double) -> Double {
        let pay = abs(amount)
        if pay == 0 { return 0 }
        if balance > 0 { return -pay }
        return pay
    }

    static func roundMoney(_ n: Double, digits: Int = 2) -> Double {
        let f = pow(10.0, Double(digits))
        return (n * f).rounded() / f
    }

    static func hkdPerUnit(currency: String, rates: [String: Double], override: Double?) -> Double {
        if currency == "HKD" || currency == "MILES" || currency.isEmpty { return 1 }
        if let override, override > 0 { return override }
        return rates[currency] ?? 1
    }

    static func toHkd(amount: Double, currency: String, rates: [String: Double], fxToHkd: Double? = nil) -> Double {
        amount * hkdPerUnit(currency: currency, rates: rates, override: fxToHkd)
    }

    static func fromHkd(hkd: Double, currency: String, rates: [String: Double]) -> Double {
        let per = hkdPerUnit(currency: currency, rates: rates, override: nil)
        if per == 0 { return hkd }
        return hkd / per
    }

    static func convertAmount(
        amount: Double,
        from: String,
        to: String,
        rates: [String: Double],
        fxToHkd: Double? = nil
    ) -> Double {
        if from == to { return amount }
        let hkd = toHkd(amount: amount, currency: from, rates: rates, fxToHkd: fxToHkd)
        return fromHkd(hkd: hkd, currency: to, rates: rates)
    }

    static func amountInAccount(
        amount: Double,
        from: String,
        accountCurrency: String?,
        rates: [String: Double],
        fxToHkd: Double?
    ) -> Double {
        guard let accountCurrency, from != accountCurrency else { return amount }
        return convertAmount(amount: amount, from: from, to: accountCurrency, rates: rates, fxToHkd: fxToHkd)
    }

    struct AccountRef {
        var id: String
        var currency: String
        var type: String
        var balance: Double
    }

    struct TxnRef {
        var id: String
        var type: String
        var currency: String
        var accountId: String
        var toAccountId: String
        var amount: Double
        var planned: Bool
        var destAmount: Double?
        var fxToHkd: Double?
        var milesType: String
        var countsAsExpense: Bool
        var categoryId: String
        var date: String
    }

    static func balanceDeltas(
        tx: TxnRef,
        accounts: [AccountRef],
        rates: [String: Double]
    ) -> [(accountId: String, delta: Double)] {
        if tx.planned { return [] }
        let src = accounts.first { $0.id == tx.accountId }
        let srcAmt = abs(amountInAccount(
            amount: tx.amount,
            from: tx.currency,
            accountCurrency: src?.currency,
            rates: rates,
            fxToHkd: tx.fxToHkd
        ))
        if tx.type == "expense" {
            return [(tx.accountId, -srcAmt)]
        }
        if tx.type == "income" {
            return [(tx.accountId, srcAmt)]
        }
        if tx.type == "transfer" {
            var rows: [(String, Double)] = [(tx.accountId, -srcAmt)]
            if !tx.toAccountId.isEmpty {
                let dest = accounts.first { $0.id == tx.toAccountId }
                let destAmt: Double = {
                    if let d = tx.destAmount { return abs(d) }
                    return abs(amountInAccount(
                        amount: tx.amount,
                        from: tx.currency,
                        accountCurrency: dest?.currency,
                        rates: rates,
                        fxToHkd: tx.fxToHkd
                    ))
                }()
                let delta: Double
                if let dest, isDebtAccount(type: dest.type) {
                    delta = payDownDelta(balance: dest.balance, amount: destAmt)
                } else {
                    delta = destAmt
                }
                rows.append((tx.toAccountId, delta))
            }
            return rows
        }
        if tx.type == "miles" {
            if tx.milesType == "earn" {
                return [(tx.accountId, abs(tx.amount))]
            }
            if tx.milesType == "adjust" {
                return [(tx.accountId, tx.amount)]
            }
            // burn / default: subtract
            return [(tx.accountId, -abs(tx.amount))]
        }
        return [(tx.accountId, -srcAmt)]
    }

    static func categoryWithDescendants(categoryId: String, categories: [(id: String, parentId: String)]) -> Set<String> {
        var ids: Set<String> = [categoryId]
        var grew = true
        while grew {
            grew = false
            for c in categories {
                if !c.parentId.isEmpty, c.parentId != c.id, ids.contains(c.parentId), !ids.contains(c.id) {
                    ids.insert(c.id)
                    grew = true
                }
            }
        }
        return ids
    }

    /// Port of web `spentInMonth`.
    static func spentInMonth(
        txs: [TxnRef],
        month: String,
        rates: [String: Double],
        categoryId: String?,
        theme: String?,
        categories: [(id: String, parentId: String, kind: String, theme: String)]
    ) -> Double {
        let themeIds: Set<String> = {
            guard let theme, !theme.isEmpty else { return [] }
            return Set(categories.filter { $0.theme == theme && $0.kind == "expense" }.map(\.id))
        }()
        let catIds: Set<String>? = {
            guard let categoryId, !categoryId.isEmpty else { return nil }
            return categoryWithDescendants(
                categoryId: categoryId,
                categories: categories.map { ($0.id, $0.parentId) }
            )
        }()
        var sum = 0.0
        for tx in txs {
            guard !tx.planned else { continue }
            guard isSpendLike(type: tx.type, countsAsExpense: tx.countsAsExpense) else { continue }
            guard tx.date.hasPrefix(month) else { continue }
            if let catIds {
                if tx.categoryId.isEmpty || !catIds.contains(tx.categoryId) { continue }
            }
            if let theme, !theme.isEmpty {
                if tx.categoryId.isEmpty || !themeIds.contains(tx.categoryId) { continue }
            }
            sum += abs(toHkd(amount: tx.amount, currency: tx.currency, rates: rates, fxToHkd: tx.fxToHkd))
        }
        return sum
    }
}
