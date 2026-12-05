import SwiftUI
import UniformTypeIdentifiers

/// Native JSON ledger bridge + planning report screens (no webview).
struct LedgerBridgeCard: View {
    @EnvironmentObject private var book: Book
    @State private var importing = false
    @State private var exporting = false
    @State private var exportDoc: JSONFile?
    @State private var message = ""

    var body: some View {
        let _ = book.localeTick
        VStack(alignment: .leading, spacing: 8) {
            Text(Copy.zh ? "網頁帳本" : "Web ledger")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Ink.muted)
                .padding(.horizontal, 20)
            Card {
                Text(Copy.zh
                     ? "網頁版（Safari／主畫面）同呢個 App 唔共用同一個儲存。請用網頁「匯出 JSON」再喺呢度匯入。唔會開網頁。"
                     : "Safari / Home Screen and this app do not share storage. Export JSON from the web app, then import it here. No website is opened.")
                    .font(.system(size: 13))
                    .foregroundStyle(Ink.muted)
                    .padding(16)
                Hairline()
                Button { importing = true } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "square.and.arrow.down").frame(width: 22)
                        Text(Copy.zh ? "匯入網頁 JSON 備份" : "Import web JSON backup")
                        Spacer()
                    }
                    .padding(.horizontal, 16).frame(minHeight: 52)
                }
                .foregroundStyle(Ink.accent)
                Hairline()
                Button {
                    do {
                        let data = try book.exportWebJSONData()
                        exportDoc = JSONFile(data: data)
                        exporting = true
                    } catch {
                        message = Copy.zh ? "匯出失敗。" : "Export failed."
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "square.and.arrow.up").frame(width: 22)
                        Text(Copy.zh ? "匯出 JSON（相容網頁備份）" : "Export JSON (web-compatible)")
                        Spacer()
                    }
                    .padding(.horizontal, 16).frame(minHeight: 52)
                }
                .foregroundStyle(Ink.accent)
                if !message.isEmpty {
                    Hairline()
                    Text(message).font(.system(size: 13)).foregroundStyle(Ink.muted).padding(16)
                }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .data], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                do {
                    let data = try Data(contentsOf: url)
                    message = book.importWebJSONData(data)
                } catch {
                    message = Copy.zh ? "讀唔到檔案。" : "Could not read that file."
                }
            case .failure:
                message = Copy.zh ? "取消匯入。" : "Import cancelled."
            }
        }
        .fileExporter(isPresented: $exporting, document: exportDoc, contentType: .json, defaultFilename: "hk-life-money.json") { result in
            if case .success = result {
                message = Copy.zh ? "已匯出 JSON。" : "JSON exported."
            }
        }
    }
}

struct JSONFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct YearlyProjectionView: View {
    @EnvironmentObject private var book: Book
    private var thisYear: Int { Calendar.current.component(.year, from: Date()) }
    @State private var year: Int = Calendar.current.component(.year, from: Date())
    @State private var showWizard = false
    @State private var edit: EditCell? = nil

    struct EditCell: Identifiable {
        var id: String { "\(year)-\(month0)-\(field)" }
        var year: Int
        var month0: Int
        var field: String
        var value: String
    }

    var body: some View {
        let _ = book.localeTick
        let today = TodayPage.dayKey(Date())
        let isNext = year == thisYear + 1
        let asOfToday = year == Int(today.prefix(4)) ? today : "\(year)-01-01"
        let result = book.yearlyProjection(year: year, today: asOfToday)
        let needsSetup = isNext && result.rows.allSatisfy { abs($0.salary) < 0.005 }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    yearChip(Copy.zh ? "今年 · \(thisYear)" : "This year · \(thisYear)", thisYear)
                    yearChip(Copy.zh ? "明年 · \(thisYear + 1)" : "Next year · \(thisYear + 1)", thisYear + 1)
                }
                .padding(.horizontal, 16)

                if isNext {
                    Card {
                        HStack(alignment: .center, spacing: 10) {
                            Text(needsSetup
                                 ? (Copy.zh ? "\(year) 年未設預設薪金／開支，開支同其他收入會跟固定同定期。" : "\(year) has no salary/spend defaults yet; other income and deposits still follow schedules.")
                                 : (Copy.zh ? "可重設明年每月薪金同開支預設。" : "You can reset next-year monthly salary and spend defaults."))
                                .font(.system(size: 12)).foregroundStyle(Ink.muted)
                            Spacer(minLength: 8)
                            Button { showWizard = true } label: {
                                Text(Copy.zh ? "設定 \(year)" : "Set up \(year)")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Color.white)
                                    .padding(.horizontal, 12)
                                    .frame(height: 36)
                                    .background(Ink.accent)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(PressStyle())
                        }
                        .padding(12)
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(Copy.zh ? "全年儲蓄" : "Year saving")
                            .font(.system(size: 12)).foregroundStyle(Ink.muted)
                        Text(Copy.money(result.yearSaving, "HKD"))
                            .font(.system(size: 28, weight: .bold)).monospacedDigit()
                            .foregroundStyle(result.yearSaving >= 0 ? Ink.income : Ink.expense)
                        HStack(spacing: 8) {
                            summaryTile(Copy.zh ? "收入" : "Income", result.yearIncome, Ink.income)
                            summaryTile(Copy.zh ? "開支" : "Expense", result.yearExpense, Ink.expense)
                        }
                        if year == Int(today.prefix(4)) {
                            Text(Copy.zh
                                 ? "截至今日：收入 \(Copy.money(result.asOfIncome, "HKD")) · 開支 \(Copy.money(result.asOfExpense, "HKD")) · 儲蓄 \(Copy.money(result.asOfSaving, "HKD"))"
                                 : "As of today: income \(Copy.money(result.asOfIncome, "HKD")) · spend \(Copy.money(result.asOfExpense, "HKD")) · save \(Copy.money(result.asOfSaving, "HKD"))")
                                .font(.system(size: 11)).foregroundStyle(Ink.muted)
                        }
                        Text(Copy.zh
                             ? "其他收入跟固定收支；存款利息跟定期到期月。點格可改薪金／開支（同埋解鎖後嘅其他）。"
                             : "Other income follows regulars; deposit interest follows maturity months. Tap a cell to edit salary / spend (and unlocked other).")
                            .font(.system(size: 11)).foregroundStyle(Ink.faint)
                    }
                    .padding(16)
                }

                let maxAbs = max(1.0, result.rows.map { abs($0.saving) }.max() ?? 1)
                ForEach(result.rows, id: \.id) { row in
                    monthCard(row, maxAbs: maxAbs)
                }
            }
            .padding(.bottom, 24)
        }
        .background(Ink.background)
        .sheet(item: $edit) { cell in
            YearlyCellEditor(cell: cell, onSave: { value in
                book.setYearlyCell(year: cell.year, month0: cell.month0, field: cell.field, value: value)
                edit = nil
            }, onCancel: { edit = nil })
        }
        .sheet(isPresented: $showWizard) {
            NextYearWizard(
                year: year,
                initialSalary: result.rows.first(where: { $0.salary > 0 })?.salary ?? 0,
                initialExpense: result.rows.first(where: { $0.expense > 0 })?.expense
                    ?? result.rows.first(where: { $0.planExpense > 0 })?.planExpense
                    ?? 0
            ) { salary, expense in
                book.applyYearlyDefaults(year: year, salary: salary, expense: expense)
                showWizard = false
            }
        }
    }

    private func yearChip(_ title: String, _ value: Int) -> some View {
        Button { year = value } label: {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(year == value ? Color.white : Ink.muted)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(year == value ? Ink.accent : Ink.elevated)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(PressStyle())
    }

    private func summaryTile(_ title: String, _ value: Double, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11)).foregroundStyle(Ink.muted)
            Text(Copy.money(value, "HKD")).font(.system(size: 14, weight: .semibold)).foregroundStyle(color).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Ink.background)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    @ViewBuilder
    private func monthCard(_ row: YearlyMonthRow, maxAbs: Double) -> some View {
        let monthsZh = ["1月","2月","3月","4月","5月","6月","7月","8月","9月","10月","11月","12月"]
        let monthsEn = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"]
        let label = Copy.zh ? monthsZh[row.month0] : monthsEn[row.month0]
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(label).font(.system(size: 15, weight: .semibold))
                    if row.isCurrent {
                        Text(Copy.zh ? "本月" : "Now")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Ink.accentSoft).foregroundStyle(Ink.accent).clipShape(Capsule())
                    }
                    if row.fromLedger {
                        Text(Copy.zh ? "帳本" : "Ledger")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Ink.background).foregroundStyle(Ink.muted).clipShape(Capsule())
                    }
                    Spacer()
                    Text(Copy.money(row.saving, "HKD"))
                        .font(.system(size: 14, weight: .semibold)).monospacedDigit()
                        .foregroundStyle(row.saving >= 0 ? Ink.income : Ink.expense)
                }
                GeometryReader { geo in
                    let w = max(4, geo.size.width * min(1, abs(row.saving) / maxAbs))
                    ZStack(alignment: .leading) {
                        Capsule().fill(Ink.background).frame(height: 6)
                        Capsule()
                            .fill(row.saving >= 0 ? Ink.income.opacity(0.7) : Ink.expense.opacity(0.7))
                            .frame(width: w, height: 6)
                    }
                }
                .frame(height: 6)
                HStack(spacing: 0) {
                    cellButton(Copy.zh ? "薪金" : "Salary", row.salary, locked: row.incomeLocked || row.fromLedger) {
                        if !(row.incomeLocked || row.fromLedger) {
                            edit = EditCell(year: year, month0: row.month0, field: "salary", value: String(format: "%g", row.salary))
                        }
                    }
                    cellButton(
                        Copy.zh ? "其他" : "Other",
                        row.other,
                        locked: row.otherLocked || row.incomeLocked || row.fromLedger,
                        note: row.otherLocked ? (Copy.zh ? "跟排程" : "Scheduled") : nil
                    ) {
                        if !(row.otherLocked || row.incomeLocked || row.fromLedger) {
                            edit = EditCell(year: year, month0: row.month0, field: "other", value: String(format: "%g", row.other))
                        }
                    }
                    cellButton(Copy.zh ? "利息" : "Interest", row.depInt, locked: true, note: nil) {}
                    cellButton(
                        Copy.zh ? "開支" : "Spend",
                        row.fromLedger ? row.expense : row.planExpense,
                        locked: row.fromLedger,
                        note: (!row.fromLedger && row.planExpense <= 0 && row.expense > 0)
                            ? (Copy.zh ? "參考 \(Copy.money(row.expense, "HKD"))" : "Ref \(Copy.money(row.expense, "HKD"))")
                            : nil
                    ) {
                        if !row.fromLedger {
                            edit = EditCell(year: year, month0: row.month0, field: "expense", value: String(format: "%g", row.planExpense))
                        }
                    }
                }
            }
            .padding(14)
        }
    }

    private func cellButton(_ title: String, _ value: Double, locked: Bool, note: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(title).font(.system(size: 10)).foregroundStyle(Ink.muted)
                    if let note {
                        Text(note).font(.system(size: 9)).foregroundStyle(Ink.faint).lineLimit(1)
                    }
                }
                Text(Copy.money(value, "HKD"))
                    .font(.system(size: 12, weight: .semibold)).monospacedDigit()
                    .foregroundStyle(locked ? Ink.muted : Ink.foreground)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
        }
        .buttonStyle(PressStyle())
        .disabled(locked)
    }
}

private struct NextYearWizard: View {
    var year: Int
    var initialSalary: Double
    var initialExpense: Double
    var onApply: (Double, Double) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var salary = ""
    @State private var expense = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(Copy.zh
                         ? "為 \(year) 年填每月預設薪金同開支。其他收入同存款利息仍然跟排程／到期月。"
                         : "Set monthly salary and spend defaults for \(year). Other income and deposit interest still follow schedules / maturity months.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section(Copy.zh ? "每月預設" : "Monthly defaults") {
                    TextField(Copy.zh ? "薪金" : "Salary", text: $salary).keyboardType(.decimalPad)
                    TextField(Copy.zh ? "開支" : "Expense", text: $expense).keyboardType(.decimalPad)
                }
            }
            .navigationTitle(Copy.zh ? "設定 \(year)" : "Set up \(year)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.zh ? "取消" : "Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.zh ? "套用全年" : "Apply year") {
                        onApply(PadMath.resolve(salary), PadMath.resolve(expense))
                    }
                }
            }
            .onAppear {
                salary = initialSalary > 0 ? String(format: "%g", initialSalary) : ""
                expense = initialExpense > 0 ? String(format: "%g", initialExpense) : ""
            }
        }
    }
}

private struct YearlyCellEditor: View {
    var cell: YearlyProjectionView.EditCell
    var onSave: (Double) -> Void
    var onCancel: () -> Void
    @State private var value: String = ""
    var body: some View {
        NavigationStack {
            Form {
                TextField(label, text: $value).keyboardType(.decimalPad)
                if cell.field == "other" {
                    Text(Copy.zh ? "未來月份「其他」通常跟固定收支；改咗會寫入年度計劃。" : "Future “other” usually follows regulars; editing writes the yearly plan cell.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(Copy.zh ? "編輯格子" : "Edit cell")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.zh ? "取消" : "Cancel", action: onCancel) }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.zh ? "儲存" : "Save") { onSave(PadMath.resolve(value)) }
                }
            }
            .onAppear { value = cell.value }
        }
    }
    private var label: String {
        switch cell.field {
        case "salary": return Copy.zh ? "薪金" : "Salary"
        case "other": return Copy.zh ? "其他收入" : "Other income"
        default: return Copy.zh ? "開支" : "Expense"
        }
    }
}

struct DepositsReportView: View {
    @EnvironmentObject private var book: Book
    @State private var showBrief = false
    @State private var editingDeposit: RowPick? = nil
    @State private var creatingDeposit = false
    @State private var creatingPromo = false
    @State private var editingPromo: RowPick? = nil

    var body: some View {
        let _ = book.localeTick
        let rows = book.rawRows("deposits")
        let promos = book.rawRows("promoSavings")
        let today = TodayPage.dayKey(Date())
        let year = Int(today.prefix(4)) ?? 2026
        let month0 = max(0, (Int(today.dropFirst(5).prefix(2)) ?? 1) - 1)
        let thisMonth = DepositInterestCalc.monthlyDepositInterest(deposits: rows, year: year, month0: month0) { book.toHKD($0, $1) }
        let summary = DepositInterestCalc.summarize(deposits: rows, today: today) { book.toHKD($0, $1) }
        let brief = DepositInterestCalc.buildBrief(deposits: rows, today: today) { book.toHKD($0, $1) }
        let ladder = brief.rows
        let promoTotal = promos.reduce(0.0) { sum, p in
            sum + book.toHKD(((p["residualHkd"] as? NSNumber)?.doubleValue ?? (p["residual"] as? NSNumber)?.doubleValue ?? 0), (p["currency"] as? String) ?? "HKD")
        }
        VStack(alignment: .leading, spacing: 12) {
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    Text(Copy.zh ? "進行中定期" : "Active deposits")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.accent)
                    Text(Copy.money(summary.depHKD, "HKD")).font(.system(size: 28, weight: .semibold)).monospacedDigit()
                    Text((Copy.zh ? "利息待收 " : "Interest to earn ") + Copy.money(summary.intHKD - summary.realizedHKD, "HKD"))
                        .font(.system(size: 12)).foregroundStyle(Ink.muted)
                    HStack(spacing: 8) {
                        tile(Copy.zh ? "已實現利息" : "Realized", Copy.money(summary.realizedHKD, "HKD"), Ink.income)
                        tile(Copy.zh ? "今年未實現" : "Unrealized this year", Copy.money(summary.unrealizedThisYearHKD, "HKD"), Ink.foreground)
                    }
                    Text((Copy.zh ? "今年之後利息 " : "Interest after this year ") + Copy.money(summary.unrealizedAfterYearHKD, "HKD"))
                        .font(.system(size: 11)).foregroundStyle(Ink.faint)
                    Text((Copy.zh ? "本月到期利息 " : "Maturing this month ") + Copy.money(thisMonth, "HKD"))
                        .font(.system(size: 12)).foregroundStyle(Ink.muted)
                    if let w = brief.weightedRate {
                        Text(String(format: (Copy.zh ? "加權年利率 %.2f%%" : "Weighted annual rate %.2f%%"), w))
                            .font(.system(size: 12)).foregroundStyle(Ink.muted)
                    }
                    if !brief.nextMaturity.isEmpty {
                        Text((Copy.zh ? "下一筆到期 " : "Next maturity ") + brief.nextMaturity)
                            .font(.system(size: 12)).foregroundStyle(Ink.muted)
                    }
                    Button(Copy.zh ? "到期簡報" : "Maturity briefing") { showBrief = true }
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.accent)
                }
                .padding(16)
            }

            HStack {
                Text(Copy.zh ? "優惠／Marathon" : "Promos / Marathon")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted)
                Spacer()
                Button {
                    creatingPromo = true
                } label: {
                    HStack(spacing: 2) {
                        Image(systemName: "plus")
                        Text(Copy.zh ? "新增 Marathon" : "Add Marathon")
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Ink.accent)
                }
                .buttonStyle(PressStyle())
            }
            .padding(.horizontal, 20)
            Card {
                HStack {
                    Text(Copy.zh ? "剩餘本金合計" : "Residual total")
                    Spacer()
                    Text(Copy.money(promoTotal, "HKD")).fontWeight(.semibold).monospacedDigit()
                }
                .padding(.horizontal, 16).padding(.top, 12)
                if promos.isEmpty {
                    Text(Copy.zh ? "未有優惠存款。撳「新增 Marathon」開波。" : "No promo savings yet. Tap Add Marathon to start.")
                        .font(.system(size: 12)).foregroundStyle(Ink.muted).padding(16)
                } else {
                    ForEach(Array(promos.enumerated()), id: \.offset) { _, p in
                        Hairline()
                        let pid = (p["id"] as? String) ?? ""
                        let title = Copy.name((p["name"] as? String) ?? "", (p["nameZh"] as? String) ?? "")
                        let residual = (p["residualHkd"] as? NSNumber)?.doubleValue ?? 0
                        let ccy = (p["currency"] as? String) ?? "HKD"
                        let schedule = p["rateSchedule"] as? [[String: Any]] ?? []
                        let tiers = schedule.enumerated().map { i, step in
                            MarathonTier(
                                id: "saved-\(i)",
                                from: (step["from"] as? String) ?? "",
                                to: (step["to"] as? String) ?? "",
                                rate: (step["rate"] as? NSNumber)?.doubleValue ?? 0
                            )
                        }
                        let est = MarathonCalc.marathonInterest(amount: residual, tiers: tiers)
                        Button {
                            if !pid.isEmpty { editingPromo = RowPick(id: pid) }
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(title.isEmpty ? (pid.isEmpty ? "promo" : pid) : title)
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundStyle(Ink.foreground)
                                    Text(ccy + (est.total > 0 ? " · +" + Copy.money(est.total, ccy) : ""))
                                        .font(.system(size: 11)).foregroundStyle(Ink.muted)
                                }
                                Spacer()
                                Text(Copy.money(residual, ccy)).monospacedDigit().foregroundStyle(Ink.foreground)
                                Image(systemName: "chevron.right").font(.system(size: 11)).foregroundStyle(Ink.faint)
                            }
                            .padding(.horizontal, 16).frame(minHeight: 52)
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }

            Text(Copy.zh ? "到期階梯" : "Maturity ladder")
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
            Card {
                ForEach(Array(ladder.enumerated()), id: \.element.id) { i, row in
                    if i > 0 { Hairline() }
                    Button { editingDeposit = RowPick(id: row.id) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(row.bank.isEmpty ? row.id : row.bank).font(.system(size: 14, weight: .medium)).foregroundStyle(Ink.foreground)
                                    Text(row.status == "matured" ? (Copy.zh ? "已到期" : "Matured") : (Copy.zh ? "進行中" : "Active"))
                                        .font(.system(size: 10, weight: .semibold))
                                        .padding(.horizontal, 6).padding(.vertical, 2)
                                        .background(row.status == "matured" ? Ink.background : Color(red: 0.89, green: 0.97, blue: 0.91))
                                        .foregroundStyle(row.status == "matured" ? Ink.muted : Ink.income)
                                        .clipShape(Capsule())
                                }
                                Text([row.start, row.end].filter { !$0.isEmpty }.joined(separator: " → "))
                                    .font(.system(size: 12)).foregroundStyle(Ink.muted)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(Copy.money(row.principalHkd, "HKD")).font(.system(size: 13)).monospacedDigit().foregroundStyle(Ink.foreground)
                                Text((Copy.zh ? "利息 " : "Int ") + Copy.money(row.interestHkd, "HKD"))
                                    .font(.system(size: 11)).foregroundStyle(Ink.income).monospacedDigit()
                                if let d = row.daysLeft, row.status == "active" {
                                    Text(Copy.zh ? "剩 \(d) 日" : "\(d)d left").font(.system(size: 10)).foregroundStyle(Ink.faint)
                                }
                            }
                            Image(systemName: "chevron.right").font(.system(size: 11)).foregroundStyle(Ink.faint)
                        }
                        .padding(.horizontal, 16).frame(minHeight: 56)
                    }
                    .buttonStyle(PressStyle())
                }
                if ladder.isEmpty {
                    Text(Copy.zh ? "未有定期存款" : "No deposits").foregroundStyle(Ink.muted).padding(16)
                }
            }
            HStack(spacing: 10) {
                Button {
                    creatingDeposit = true
                } label: {
                    Text(Copy.zh ? "新增定期" : "Add TD")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(Ink.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(PressStyle())
                Button {
                    creatingPromo = true
                } label: {
                    Text(Copy.zh ? "新增 Marathon" : "Add Marathon")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Ink.accent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(Ink.elevated)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Ink.line, lineWidth: 1))
                }
                .buttonStyle(PressStyle())
            }
            .padding(.horizontal, 16)
        }
        .sheet(isPresented: $creatingDeposit) { TimeDepositEditor(rowId: nil) }
        .sheet(item: $editingDeposit) { pick in TimeDepositEditor(rowId: pick.id) }
        .sheet(isPresented: $creatingPromo) { MarathonPromoEditor(rowId: nil) }
        .sheet(item: $editingPromo) { pick in MarathonPromoEditor(rowId: pick.id) }
        .sheet(isPresented: $showBrief) {
            NavigationStack {
                List {
                    Section(Copy.zh ? "摘要" : "Summary") {
                        Text((Copy.zh ? "進行中 " : "Active ") + "\(brief.activeCount)")
                        Text((Copy.zh ? "已到期 " : "Matured ") + "\(brief.maturedCount)")
                        Text((Copy.zh ? "本金 " : "Principal ") + Copy.money(brief.activePrincipalHkd, "HKD"))
                        Text((Copy.zh ? "待收利息 " : "Interest to earn ") + Copy.money(brief.interestToEarnHkd, "HKD"))
                        Text((Copy.zh ? "已實現 " : "Realized ") + Copy.money(brief.realizedInterestHkd, "HKD"))
                        if let w = brief.weightedRate {
                            Text(String(format: (Copy.zh ? "加權年利率 %.2f%%" : "Weighted rate %.2f%%"), w))
                        }
                    }
                    Section(Copy.zh ? "明細" : "Detail") {
                        ForEach(brief.rows) { row in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(row.bank.isEmpty ? row.id : row.bank).fontWeight(.semibold)
                                Text("\(row.start) → \(row.end) · \(row.currency)")
                                    .font(.caption).foregroundStyle(.secondary)
                                Text(Copy.money(row.principalHkd, "HKD") + " · +" + Copy.money(row.interestHkd, "HKD"))
                                    .monospacedDigit()
                            }
                        }
                    }
                }
                .navigationTitle(Copy.zh ? "到期簡報" : "Maturity briefing")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button(Copy.zh ? "完成" : "Done") { showBrief = false } } }
            }
        }
    }

    private func tile(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11)).foregroundStyle(Ink.muted)
            Text(value).font(.system(size: 14, weight: .semibold)).foregroundStyle(color).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Ink.background)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct RetirementReportView: View {
    @EnvironmentObject private var book: Book
    @State private var showSetup = false
    @State private var pathRetireAge: Double? = nil

    var body: some View {
        let _ = book.localeTick
        let result = book.earliestRetire()
        let inputs = book.lifePlanInputs()
        let retireAt = pathRetireAge ?? result.age ?? inputs?.plannedRetireAge ?? 65
        let path = inputs.map { LifePlanCalc.yearPath(plan: $0, retireAge: retireAt) } ?? []
        VStack(alignment: .leading, spacing: 12) {
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    Text(Copy.zh ? "可以真正退休嘅年齡" : "Age you can truly retire")
                        .font(.system(size: 13, weight: .semibold))
                    Text(headline(result))
                        .font(.system(size: 22, weight: .bold))
                    Text(sub(result))
                        .font(.system(size: 13))
                        .foregroundStyle(Ink.muted)
                    Text(Copy.zh
                         ? "官方主指標：按而家收入同儲蓄速度，幾早可以停工、即刻用設定嘅生活費，用到計劃結束年齡仲有錢剩。唔用 4% FIRE 做官方目標。自住房產預設唔計入可動用。"
                         : "Official indicator: earliest age you can stop work at today’s income and savings pace, spend the set lifestyle immediately, and still have money left at plan-through. 4% FIRE is not the official target. Self-occupied property is excluded from spendable by default.")
                        .font(.system(size: 12))
                        .foregroundStyle(Ink.muted)
                    Button(Copy.zh ? "設定生活計劃" : "Set up life plan") { showSetup = true }
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.accent)
                        .padding(.top, 4)
                }
                .padding(16)
            }

            if let inputs {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(Copy.zh ? "計劃摘要" : "Plan summary")
                            .font(.system(size: 13, weight: .semibold))
                        row(Copy.zh ? "而家年齡" : "Current age", String(format: "%.0f", inputs.currentAge))
                        row(Copy.zh ? "計劃退休" : "Planned retire", String(format: "%.0f", inputs.plannedRetireAge))
                        row(Copy.zh ? "計劃結束" : "Plan through", String(format: "%.0f", inputs.planEndAge))
                        row(Copy.zh ? "可動用" : "Spendable", Copy.money(inputs.investableNow, "HKD"))
                        row(Copy.zh ? "退休生活費／月" : "Lifestyle / mo", Copy.money(inputs.monthlyLifestyle, "HKD"))
                        row(Copy.zh ? "而家儲蓄／月" : "Saving / mo", Copy.money(inputs.monthlyIncomeNow - inputs.monthlySpendNow, "HKD"))
                    }
                    .padding(16)
                }

                HStack {
                    Text(Copy.zh ? "路徑年齡" : "Path at age")
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted)
                    Spacer()
                    Stepper(value: Binding(
                        get: { pathRetireAge ?? retireAt },
                        set: { pathRetireAge = $0 }
                    ), in: max(inputs.currentAge, 40)...max(inputs.planEndAge, 65), step: 1) {
                        Text(String(format: "%.0f", pathRetireAge ?? retireAt))
                            .font(.system(size: 14, weight: .semibold)).monospacedDigit()
                    }
                }
                .padding(.horizontal, 20)

                Text(Copy.zh ? "年份路徑（工作 → 退休）" : "Year path (work → retire)")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted)
                    .padding(.horizontal, 20)
                Card {
                    ForEach(Array(path.enumerated()), id: \.offset) { i, pt in
                        if i > 0 { Hairline() }
                        HStack {
                            Text(String(format: "%.0f", pt.age))
                                .frame(width: 36, alignment: .leading)
                                .font(.system(size: 13, weight: .semibold))
                            Text(pt.stage == "work" ? (Copy.zh ? "工作" : "Work") : (Copy.zh ? "退休" : "Retire"))
                                .font(.system(size: 12))
                                .foregroundStyle(pt.stage == "work" ? Ink.accent : Ink.income)
                                .frame(width: 44, alignment: .leading)
                            Text(Copy.money(pt.pot, "HKD")).font(.system(size: 12)).monospacedDigit().frame(maxWidth: .infinity, alignment: .trailing)
                            Text(Copy.money(pt.annualSpend, "HKD")).font(.system(size: 11)).foregroundStyle(Ink.muted).monospacedDigit().frame(width: 72, alignment: .trailing)
                        }
                        .padding(.horizontal, 16).frame(minHeight: 40)
                        .background(abs(pt.age - retireAt) < 0.1 ? Ink.accent.opacity(0.08) : Color.clear)
                    }
                    if path.isEmpty {
                        Text(Copy.zh ? "未有路徑" : "No path").foregroundStyle(Ink.muted).padding(16)
                    }
                }
            }

            Text(Copy.zh ? "退休帳戶" : "Retirement accounts")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Ink.muted)
                .padding(.horizontal, 20)
            RetirementAccountsView()
        }
        .sheet(isPresented: $showSetup) {
            LifePlanSetupSheet()
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(Ink.muted)
            Spacer()
            Text(value).fontWeight(.semibold).monospacedDigit()
        }
        .font(.system(size: 13))
    }
    private func headline(_ r: EarliestRetire) -> String {
        switch r.kind {
        case .already: return Copy.zh ? "而家已經可以" : "Already possible"
        case .found: return Copy.zh ? "\(Int(r.age ?? 0)) 歲" : "Age \(Int(r.age ?? 0))"
        case .never: return Copy.zh ? "計劃結束前未夠" : "Not enough before plan end"
        case .unknown: return Copy.zh ? "資料未齊" : "Not enough data"
        }
    }
    private func sub(_ r: EarliestRetire) -> String {
        let end = Int(r.planEndAge)
        switch r.kind {
        case .already:
            return Copy.zh ? "即刻按你設定嘅生活費嚟用，用到 \(end) 歲仲有錢剩" : "Spend the lifestyle you set and still have money left at \(end)"
        case .found:
            let vs: String
            switch r.vsPlanned {
            case .earlier: vs = Copy.zh ? "早過計劃退休年齡 \(Int(r.plannedAge))" : "Earlier than planned \(Int(r.plannedAge))"
            case .same: vs = Copy.zh ? "同計劃退休年齡一致" : "Matches planned retire age"
            case .later: vs = Copy.zh ? "遲過計劃退休年齡 \(Int(r.plannedAge))" : "Later than planned \(Int(r.plannedAge))"
            case .none: vs = ""
            }
            return (Copy.zh ? "之後即刻按設定生活費嚟用，用到 \(end) 歲仲有錢剩。 " : "Then spend the set lifestyle through \(end). ") + vs
        case .never:
            return Copy.zh ? "按而家收入同儲蓄速度，計到 \(end) 歲都未夠真正退休" : "At today’s pace, not sustainable through \(end)"
        case .unknown:
            return Copy.zh ? "請設定生活計劃（年齡、生活費、回報）。" : "Set a life plan (ages, lifestyle, returns)."
        }
    }
}

struct LifePlanSetupSheet: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    @State private var step = 0
    @State private var currentAge = "40"
    @State private var planned = "65"
    @State private var planEnd = "95"
    @State private var income = ""
    @State private var spend = ""
    @State private var lifestyle = ""
    @State private var pre = "5"
    @State private var post = "3"
    @State private var infl = "2"

    var body: some View {
        let _ = book.localeTick
        NavigationStack {
            Form {
                if step == 0 {
                    Section(Copy.zh ? "幾時" : "When") {
                        TextField(Copy.zh ? "而家年齡" : "Current age", text: $currentAge).keyboardType(.decimalPad)
                        TextField(Copy.zh ? "計劃退休年齡" : "Planned retire age", text: $planned).keyboardType(.decimalPad)
                        TextField(Copy.zh ? "計劃結束年齡" : "Plan-through age", text: $planEnd).keyboardType(.decimalPad)
                    }
                } else if step == 1 {
                    Section(Copy.zh ? "而家收入同開支" : "Income and spend now") {
                        TextField(Copy.zh ? "每月收入" : "Monthly income", text: $income).keyboardType(.decimalPad)
                        TextField(Copy.zh ? "每月開支" : "Monthly spend", text: $spend).keyboardType(.decimalPad)
                    }
                } else if step == 2 {
                    Section(Copy.zh ? "退休生活費" : "Retire lifestyle") {
                        TextField(Copy.zh ? "退休後每月生活費" : "Monthly lifestyle after retire", text: $lifestyle).keyboardType(.decimalPad)
                        Text(Copy.zh ? "呢個係官方路徑用嘅生活費，唔係 4% FIRE。" : "This is the lifestyle for the official path — not a 4% FIRE rule.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                } else {
                    Section(Copy.zh ? "回報同通脹（%）" : "Returns and inflation (%)") {
                        TextField(Copy.zh ? "退休前回報" : "Pre-retire return", text: $pre).keyboardType(.decimalPad)
                        TextField(Copy.zh ? "退休後回報" : "Post-retire return", text: $post).keyboardType(.decimalPad)
                        TextField(Copy.zh ? "通脹" : "Inflation", text: $infl).keyboardType(.decimalPad)
                    }
                }
            }
            .navigationTitle(Copy.zh ? "生活計劃" : "Life plan")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.zh ? "取消" : "Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if step < 3 {
                        Button(Copy.zh ? "下一步" : "Next") { step += 1 }
                    } else {
                        Button(Copy.zh ? "儲存" : "Save", action: save)
                    }
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        if let p = book.lifePlanInputs() {
            currentAge = String(format: "%.0f", p.currentAge)
            planned = String(format: "%.0f", p.plannedRetireAge)
            planEnd = String(format: "%.0f", p.planEndAge)
            income = p.monthlyIncomeNow > 0 ? String(format: "%.0f", p.monthlyIncomeNow) : ""
            spend = p.monthlySpendNow > 0 ? String(format: "%.0f", p.monthlySpendNow) : ""
            lifestyle = p.monthlyLifestyle > 0 ? String(format: "%.0f", p.monthlyLifestyle) : ""
            pre = String(format: "%.1f", p.preReturn * 100)
            post = String(format: "%.1f", p.postReturn * 100)
            infl = String(format: "%.1f", p.inflation * 100)
        } else {
            let month = TodayPage.monthKey(Date())
            income = String(format: "%.0f", book.income(in: month))
            spend = String(format: "%.0f", book.spent(in: month))
            lifestyle = spend
        }
    }

    private func save() {
        let pct = { (s: String) -> Double in
            let n = PadMath.resolve(s)
            return n > 1 ? n / 100 : n
        }
        let investable = book.lifePlanInputs()?.investableNow ?? book.accounts.reduce(0.0) { sum, a in
            guard a.includeInNetWorth, a.currency != "MILES" else { return sum }
            if a.group == "housing" || a.type == "property" { return sum }
            return sum + book.toHKD(a.balance, a.currency)
        }
        let inputs = LifePlanInputs(
            currentAge: PadMath.resolve(currentAge),
            plannedRetireAge: PadMath.resolve(planned),
            planEndAge: PadMath.resolve(planEnd),
            investableNow: investable,
            monthlyLifestyle: PadMath.resolve(lifestyle),
            monthlyIncomeNow: PadMath.resolve(income),
            monthlySpendNow: PadMath.resolve(spend),
            preReturn: pct(pre),
            postReturn: pct(post),
            inflation: pct(infl)
        )
        book.saveLifePlan(inputs)
        dismiss()
    }
}

