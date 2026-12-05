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
    @State private var year: Int = Calendar.current.component(.year, from: Date())
    @State private var salaryDefault = ""
    @State private var expenseDefault = ""
    var body: some View {
        let _ = book.localeTick
        let today = TodayPage.dayKey(Date())
        let result = book.yearlyProjection(year: year, today: year == Int(today.prefix(4)) ? today : "\(year)-01-01")
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button { year -= 1 } label: { Image(systemName: "chevron.left") }
                Text(Copy.zh ? "\(year) 年推算" : "\(year) projection").font(.system(size: 18, weight: .semibold))
                Button { year += 1 } label: { Image(systemName: "chevron.right") }
                Spacer()
            }
            .foregroundStyle(Ink.accent)
            .padding(.horizontal, 16)
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Text(Copy.zh ? "全年收入 / 開支 / 儲蓄" : "Year income / expense / saving")
                        .font(.system(size: 12)).foregroundStyle(Ink.muted)
                    Text("\(Copy.money(result.yearIncome, "HKD"))  ·  \(Copy.money(result.yearExpense, "HKD"))  ·  \(Copy.money(result.yearSaving, "HKD"))")
                        .font(.system(size: 15, weight: .semibold)).monospacedDigit()
                }
                .padding(16)
            }
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    Text(Copy.zh ? "設定預設每月薪金同開支" : "Default monthly salary and spending")
                        .font(.system(size: 13, weight: .semibold))
                    Text(Copy.zh
                         ? "只改薪金同開支；其他收入跟固定收支同已排程項目，存款利息跟定期存款到期月。"
                         : "Only fills salary and spending. Other income still follows regulars and scheduled items; deposit interest follows time deposits in the maturity month.")
                        .font(.system(size: 12)).foregroundStyle(Ink.muted)
                    HStack {
                        TextField(Copy.zh ? "薪金" : "Salary", text: $salaryDefault).keyboardType(.decimalPad)
                        TextField(Copy.zh ? "開支" : "Expense", text: $expenseDefault).keyboardType(.decimalPad)
                    }
                    Button(Copy.zh ? "套用到全年" : "Apply to year") {
                        book.applyYearlyDefaults(year: year, salary: PadMath.resolve(salaryDefault), expense: PadMath.resolve(expenseDefault))
                    }
                    .fontWeight(.semibold).foregroundStyle(Ink.accent)
                }
                .padding(16)
            }
            Card {
                ForEach(Array(result.rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { Hairline() }
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.id).font(.system(size: 13, weight: .semibold))
                            Text(Copy.zh
                                 ? "薪 \(fmt(row.salary)) · 其他 \(fmt(row.other)) · 利息 \(fmt(row.depInt))"
                                 : "Sal \(fmt(row.salary)) · Other \(fmt(row.other)) · Int \(fmt(row.depInt))")
                                .font(.system(size: 11)).foregroundStyle(Ink.muted)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(fmt(row.expense)).font(.system(size: 13)).monospacedDigit()
                            Text(fmt(row.saving)).font(.system(size: 12, weight: .semibold)).foregroundStyle(row.saving >= 0 ? Ink.income : Ink.expense).monospacedDigit()
                        }
                    }
                    .padding(.horizontal, 16).frame(minHeight: 52)
                    .background(row.isCurrent ? Ink.accent.opacity(0.08) : Color.clear)
                }
            }
        }
    }
    private func fmt(_ n: Double) -> String { Copy.money(n, "HKD") }
}

struct DepositsReportView: View {
    @EnvironmentObject private var book: Book
    var body: some View {
        let _ = book.localeTick
        let rows = book.rawRows("deposits")
        let today = TodayPage.dayKey(Date())
        let year = Int(today.prefix(4)) ?? 2026
        let month0 = max(0, (Int(today.dropFirst(5).prefix(2)) ?? 1) - 1)
        let thisMonth = DepositInterestCalc.monthlyDepositInterest(deposits: rows, year: year, month0: month0) { book.toHKD($0, $1) }
        VStack(alignment: .leading, spacing: 12) {
            Card {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Copy.zh ? "本月到期利息" : "Interest maturing this month")
                        .font(.system(size: 12)).foregroundStyle(Ink.muted)
                    Text(Copy.money(thisMonth, "HKD")).font(.system(size: 28, weight: .semibold)).monospacedDigit()
                    Text(Copy.zh ? "利息只計入到期月份。" : "Interest is counted in the maturity month only.")
                        .font(.system(size: 12)).foregroundStyle(Ink.muted)
                }
                .padding(16)
            }
            RecordBrowser(storeKey: "deposits")
        }
    }
}

struct RetirementReportView: View {
    @EnvironmentObject private var book: Book
    var body: some View {
        let _ = book.localeTick
        let result = book.earliestRetire()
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
                }
                .padding(16)
            }
            Text(Copy.zh ? "退休帳戶" : "Retirement accounts")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Ink.muted)
                .padding(.horizontal, 20)
            RecordBrowser(storeKey: "retirementAccounts")
        }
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
            return Copy.zh ? "請喺網頁或匯入備份入面設定生活計劃。" : "Set a life plan on the web or in an imported backup."
        }
    }
}
