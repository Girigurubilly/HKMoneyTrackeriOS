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
        var assets = 0.0
        var liab = 0.0
        for a in accounts {
            if a.hidden { continue }
            if a.currency == "MILES" || a.type == "miles" { continue }
            if !a.includeInNetWorth && a.group != "cash" { continue }
            if a.group == "cash" || a.includeInNetWorth {
                let hkd: Double
                if a.fxToHkd > 0, a.currency != "HKD" {
                    hkd = a.balance * a.fxToHkd
                } else {
                    hkd = toHKD(a.balance, a.currency)
                }
                if hkd >= 0 { assets += hkd } else { liab += -hkd }
            }
        }
        let outside = DepositInterestCalc.outsideDepositHkd(
            deposits: rawRows("deposits"),
            accounts: accounts,
            today: TodayPage.dayKey(Date()),
            toHKD: { amount, ccy in self.toHKD(amount, ccy) }
        )
        assets += outside
        return (assets, liab, assets - liab)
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
