import SwiftUI

extension Book {
    func monthBudgetActuals(month: String, spent: Double, cap: Double) -> MonthBudgetActuals {
        let today = TodayPage.dayKey(Date())
        let adhoc = rawRows("adhocBudgets")
        return BudgetActualsCalc.monthTotal(
            month: month,
            today: today,
            cap: cap,
            spent: spent,
            recurring: rawRows("recurring"),
            adhoc: adhoc,
            mode: budgetTargetMode,
            toHKD: { amount, ccy in self.toHKD(amount, ccy) },
            isAdhocTxnSettled: { id in
                self.transactions.contains { tx in
                    !tx.planned && self.adhocId(for: tx.id) == id
                } || adhoc.contains { row in
                    RegularsCalc.string(row["id"]) == id && !RegularsCalc.string(row["paidOn"]).isEmpty
                }
            }
        )
    }

    func netWorthPartsIncludingOutsideDeposits() -> (assets: Double, liab: Double, net: Double) {
        NetWorthCalc.netWorthNow(
            accounts: accounts,
            deposits: rawRows("deposits"),
            today: TodayPage.dayKey(Date()),
            toHKD: { amount, ccy in self.toHKD(amount, ccy) }
        )
    }

    func netWorthBreakdown() -> (assets: [WorthRow], liabilities: [WorthRow]) {
        NetWorthCalc.breakdown(
            accounts: accounts,
            deposits: rawRows("deposits"),
            today: TodayPage.dayKey(Date()),
            toHKD: { amount, ccy in self.toHKD(amount, ccy) }
        )
    }

    func investableNow() -> Double {
        NetWorthCalc.investableNow(
            accounts: accounts,
            deposits: rawRows("deposits"),
            today: TodayPage.dayKey(Date()),
            toHKD: { amount, ccy in self.toHKD(amount, ccy) }
        )
    }

    func depositsOutsideBalances() -> [[String: Any]] {
        // Web cover treats hidden accounts as visible for TD coverage.
        let cover = accounts.map { a -> Account in
            var copy = a
            if copy.hidden { copy.hidden = false }
            return copy
        }
        return DepositInterestCalc.depositsOutsideBalances(
            deposits: rawRows("deposits"),
            accounts: cover,
            today: TodayPage.dayKey(Date()),
            toHKD: { amount, ccy in self.toHKD(amount, ccy) }
        )
    }

    func avgSpend3Months(categoryId: String) -> Double {
        let cal = Calendar.current
        let now = Date()
        var sum = 0.0
        for back in 1...3 {
            guard let date = cal.date(byAdding: .month, value: -back, to: now) else { continue }
            let month = TodayPage.monthKey(date)
            sum += transactions.filter {
                !$0.planned && $0.type == "expense" && $0.categoryId == categoryId && $0.date.hasPrefix(month)
            }.reduce(0) { $0 + toHKD($1.amount, $1.currency) }
        }
        return sum / 3.0
    }
}

struct CapEditorSheet: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    var cap: Cap
    @State private var monthly = "0"
    @State private var theme = ""
    var body: some View {
        ComposerEditorPage(
            title: Copy.name(cap.label, cap.labelZh),
            onCancel: { dismiss() },
            onSave: {
                book.updateBudget(cap.id, monthly: PadMath.resolve(monthly), theme: theme.trimmingCharacters(in: .whitespaces))
                dismiss()
            }
        ) {
            ComposerLabeledRow(label: Copy.zh ? "每月上限" : "Monthly") {
                TextField("0", text: $monthly).keyboardType(.decimalPad).multilineTextAlignment(.trailing).foregroundStyle(Ink.accent).monospacedDigit()
            }
            ComposerLabeledRow(label: Copy.zh ? "主題（選填）" : "Theme (optional)") {
                TextField("", text: $theme).multilineTextAlignment(.trailing).foregroundStyle(Ink.accent)
            }
            let suggest = book.avgSpend3Months(categoryId: cap.categoryId)
            if suggest > 0 {
                Button {
                    monthly = String(format: "%.0f", suggest.rounded())
                } label: {
                    Text((Copy.zh ? "建議（近3月平均）" : "Suggest (3-mo avg)") + " " + Copy.money(suggest, "HKD"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Ink.accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                }
                .buttonStyle(PressStyle())
            }
        }
        .onAppear {
            monthly = cap.monthly == 0 ? "0" : String(format: "%g", cap.monthly)
            theme = cap.theme
        }
    }
}


// MARK: - Net worth (web `lib/calc/networth.ts`)

struct WorthRow: Identifiable, Equatable {
    var id: String
    var label: String
    var labelZh: String
    var group: String
    var type: String
    var amount: Double
    var accounts: [Account]
}

enum NetWorthCalc {
    /// Web `countsInNetWorth` — miles out; cash group always in; else includeInNetWorth.
    static func countsInNetWorth(_ a: Account) -> Bool {
        if a.currency == "MILES" || a.type == "miles" { return false }
        if Copy.groupFor(a.type) == "cash" { return true }
        return a.includeInNetWorth
    }

    static func accountHkd(_ a: Account, toHKD: (Double, String) -> Double) -> Double {
        if a.fxToHkd > 0, a.currency != "HKD", a.currency != "MILES" {
            return a.balance * a.fxToHkd
        }
        return toHKD(a.balance, a.currency)
    }

    static func outsideDepositHkd(
        accounts: [Account],
        deposits: [[String: Any]],
        today: String,
        toHKD: (Double, String) -> Double
    ) -> Double {
        let cover = accounts.map { a -> Account in
            var copy = a
            if copy.hidden { copy.hidden = false }
            return copy
        }
        return DepositInterestCalc.outsideDepositHkd(
            deposits: deposits,
            accounts: cover,
            today: today,
            toHKD: toHKD
        )
    }

    static func netWorthNow(
        accounts: [Account],
        deposits: [[String: Any]],
        today: String,
        toHKD: (Double, String) -> Double
    ) -> (assets: Double, liab: Double, net: Double) {
        var assets = 0.0
        var liab = 0.0
        for a in accounts {
            guard countsInNetWorth(a) else { continue }
            let hkd = accountHkd(a, toHKD: toHKD)
            if hkd >= 0 { assets += hkd } else { liab += -hkd }
        }
        assets += outsideDepositHkd(accounts: accounts, deposits: deposits, today: today, toHKD: toHKD)
        return (assets, liab, assets - liab)
    }

    static func breakdown(
        accounts: [Account],
        deposits: [[String: Any]],
        today: String,
        toHKD: (Double, String) -> Double
    ) -> (assets: [WorthRow], liabilities: [WorthRow]) {
        var assetMap: [String: WorthRow] = [:]
        var liabMap: [String: WorthRow] = [:]
        for a in accounts {
            guard countsInNetWorth(a) else { continue }
            let hkd = accountHkd(a, toHKD: toHKD)
            if hkd == 0 { continue }
            let key = "\(Copy.groupFor(a.type)):\(a.type)"
            let group = a.group.isEmpty ? Copy.groupFor(a.type) : a.group
            if hkd >= 0 {
                var row = assetMap[key] ?? WorthRow(
                    id: key,
                    label: a.name,
                    labelZh: a.nameZh.isEmpty ? a.name : a.nameZh,
                    group: group,
                    type: a.type,
                    amount: 0,
                    accounts: []
                )
                row.amount += abs(hkd)
                row.accounts.append(a)
                assetMap[key] = row
            } else {
                var row = liabMap[key] ?? WorthRow(
                    id: key,
                    label: a.name,
                    labelZh: a.nameZh.isEmpty ? a.name : a.nameZh,
                    group: group,
                    type: a.type,
                    amount: 0,
                    accounts: []
                )
                row.amount += abs(hkd)
                row.accounts.append(a)
                liabMap[key] = row
            }
        }
        let extra = outsideDepositHkd(accounts: accounts, deposits: deposits, today: today, toHKD: toHKD)
        if extra > 0 {
            assetMap["deposits"] = WorthRow(
                id: "deposits",
                label: "Time deposits",
                labelZh: "定期存款",
                group: "cash",
                type: "savings",
                amount: extra,
                accounts: []
            )
        }
        let assets = assetMap.values.sorted { $0.amount > $1.amount }
        let liabilities = liabMap.values.sorted { $0.amount > $1.amount }
        return (Array(assets), Array(liabilities))
    }

    /// Liquid / investable: property and linked mortgage excluded (PRD / web).
    static func investableNow(
        accounts: [Account],
        deposits: [[String: Any]],
        today: String,
        toHKD: (Double, String) -> Double
    ) -> Double {
        var n = 0.0
        for a in accounts {
            guard countsInNetWorth(a) else { continue }
            if a.type == "property" || a.type == "mortgage" { continue }
            n += accountHkd(a, toHKD: toHKD)
        }
        return n + outsideDepositHkd(accounts: accounts, deposits: deposits, today: today, toHKD: toHKD)
    }
}
