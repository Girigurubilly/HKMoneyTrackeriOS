import SwiftUI

// MARK: - Retirement accounts (More → 退休帳戶) — port of web retirement-accounts.tsx

struct RetirementAccountsView: View {
    @EnvironmentObject private var book: Book
    @State private var editing: RowPick? = nil
    @State private var creating = false

    private var rows: [[String: Any]] { book.rawRows("retirementAccounts") }

    var body: some View {
        let _ = book.localeTick
        let totals = summarize()
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(Copy.zh ? "退休帳戶合計" : "Retirement accounts total")
                            .font(.system(size: 12)).foregroundStyle(Ink.muted)
                        Text(Copy.money(totals.balance, "HKD"))
                            .font(.system(size: 28, weight: .semibold)).monospacedDigit()
                        HStack(spacing: 8) {
                            tile(Copy.zh ? "每月供款" : "Monthly contrib", Copy.money(totals.monthly, "HKD"))
                            tile(Copy.zh ? "帳戶數" : "Accounts", "\(rows.count)")
                        }
                        Text(Copy.zh
                             ? "MPF／ORSO／年金等鎖定帳戶。自住房產唔計入可動用。"
                             : "MPF / ORSO / annuity and other locked accounts. Self-occupied property stays out of spendable.")
                            .font(.system(size: 11)).foregroundStyle(Ink.faint)
                    }
                    .padding(16)
                }

                if rows.isEmpty {
                    Card {
                        Text(Copy.zh ? "未有退休帳戶。新增 MPF／ORSO 或年金。" : "No retirement accounts yet. Add MPF / ORSO or an annuity.")
                            .font(.system(size: 13)).foregroundStyle(Ink.muted).padding(16)
                    }
                } else {
                    Card {
                        ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                            if i > 0 { Hairline() }
                            Button {
                                editing = RowPick(id: text(row["id"]))
                            } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    Image(systemName: typeIcon(text(row["type"])))
                                        .foregroundStyle(Ink.accent)
                                        .frame(width: 22)
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 6) {
                                            Text(text(row["name"]).isEmpty ? typeLabel(text(row["type"])) : text(row["name"]))
                                                .font(.system(size: 15, weight: .semibold))
                                                .foregroundStyle(Ink.foreground)
                                            Text(typeLabel(text(row["type"])))
                                                .font(.system(size: 10, weight: .semibold))
                                                .padding(.horizontal, 6).padding(.vertical, 2)
                                                .background(Ink.accentSoft)
                                                .foregroundStyle(Ink.accent)
                                                .clipShape(Capsule())
                                        }
                                        Text(accountLine(row))
                                            .font(.system(size: 12)).foregroundStyle(Ink.muted)
                                    }
                                    Spacer()
                                    Text(Copy.money(num(row["currentBalance"]), text(row["currency"]).isEmpty ? "HKD" : text(row["currency"])))
                                        .font(.system(size: 14, weight: .semibold)).monospacedDigit()
                                        .foregroundStyle(Ink.foreground)
                                }
                                .padding(.horizontal, 16).padding(.vertical, 12)
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                }

                Button {
                    creating = true
                } label: {
                    Text(Copy.zh ? "新增退休帳戶" : "Add retirement account")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(Ink.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(PressStyle())
                .padding(.horizontal, 16)

                Text(Copy.zh ? "津貼／年金收入" : "Allowances")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
                RecordBrowser(storeKey: "allowances")
            }
            .padding(.bottom, 24)
        }
        .background(Ink.background)
        .sheet(isPresented: $creating) {
            RetirementAccountEditor(rowId: nil)
        }
        .sheet(item: $editing) { pick in
            RetirementAccountEditor(rowId: pick.id)
        }
    }

    private func summarize() -> (balance: Double, monthly: Double) {
        var bal = 0.0
        var monthly = 0.0
        for row in rows {
            let ccy = text(row["currency"]).isEmpty ? "HKD" : text(row["currency"])
            bal += book.toHKD(num(row["currentBalance"]), ccy)
            let freq = text(row["contributionFrequency"], "monthly")
            let emp = num(row["employeeContributionAmount"]) + num(row["employerContributionAmount"]) + num(row["voluntaryContributionAmount"])
            switch freq {
            case "annual": monthly += emp / 12
            case "quarterly": monthly += emp / 3
            default: monthly += emp
            }
        }
        return (bal, monthly)
    }

    private func accountLine(_ row: [String: Any]) -> String {
        let age = Int(num(row["accessibleAge"]))
        let status = text(row["status"], "active")
        let statusLabel: String = {
            switch status {
            case "contribution_stopped": return Copy.zh ? "已停供" : "Contributions stopped"
            case "withdrawal_phase": return Copy.zh ? "提取期" : "Withdrawal"
            case "closed": return Copy.zh ? "已關閉" : "Closed"
            default: return Copy.zh ? "供款中" : "Active"
            }
        }()
        let ratePct = num(row["expectedAnnualReturnRate"])
        let rateStr = String(format: "%.1f%%", ratePct > 1 ? ratePct : ratePct * 100)
        return Copy.zh
            ? "\(statusLabel) · \(age) 歲可取 · 回報 \(rateStr)"
            : "\(statusLabel) · access \(age) · return \(rateStr)"
    }

    private func tile(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11)).foregroundStyle(Ink.muted)
            Text(value).font(.system(size: 14, weight: .semibold)).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Ink.background)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func typeLabel(_ type: String) -> String {
        switch type {
        case "MPF": return "MPF"
        case "ORSO": return "ORSO"
        case "TVC": return "TVC"
        case "QDAP": return "QDAP"
        case "PENSION": return Copy.zh ? "退休金" : "Pension"
        case "ANNUITY": return Copy.zh ? "年金" : "Annuity"
        default: return Copy.zh ? "其他鎖定" : "Other locked"
        }
    }

    private func typeIcon(_ type: String) -> String {
        switch type {
        case "ANNUITY", "QDAP", "PENSION": return "calendar.badge.clock"
        case "MPF", "ORSO", "TVC": return "building.columns.fill"
        default: return "lock.fill"
        }
    }

    private func text(_ value: Any?, _ fallback: String = "") -> String {
        if let s = value as? String { return s }
        if let n = value as? NSNumber { return n.stringValue }
        return fallback
    }
    private func num(_ value: Any?) -> Double {
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String { return Double(s) ?? 0 }
        return 0
    }
}

struct RetirementAccountEditor: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    var rowId: String?
    @State private var name = ""
    @State private var type = "MPF"
    @State private var balance = ""
    @State private var currency = "HKD"
    @State private var accessibleAge = "65"
    @State private var employee = ""
    @State private var employer = ""
    @State private var voluntary = ""
    @State private var frequency = "monthly"
    @State private var expectedReturn = "5"
    @State private var status = "active"
    @State private var includeInProjection = true
    @State private var scheduledMonthly = ""
    @State private var scheduledYears = "10"
    @State private var notes = ""

    private let types = ["MPF", "ORSO", "TVC", "QDAP", "PENSION", "ANNUITY", "OTHER_LOCKED_RETIREMENT"]
    private var isPayout: Bool { ["ANNUITY", "QDAP", "PENSION"].contains(type) }

    var body: some View {
        NavigationStack {
            Form {
                Section(Copy.zh ? "類型" : "Type") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(types, id: \.self) { t in
                                Button {
                                    type = t
                                    if name.isEmpty || types.contains(name) || ["MPF", "ORSO", "TVC", "QDAP", "Pension", "Annuity", "Locked retirement"].contains(name) {
                                        name = defaultName(t)
                                    }
                                } label: {
                                    Text(typeChip(t))
                                        .font(.system(size: 12, weight: .semibold))
                                        .padding(.horizontal, 12)
                                        .frame(height: 36)
                                        .background(type == t ? Ink.accent : Ink.elevated)
                                        .foregroundStyle(type == t ? Color.white : Ink.foreground)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                Section(Copy.zh ? "基本" : "Basics") {
                    TextField(Copy.zh ? "名稱" : "Name", text: $name)
                    if isPayout {
                        TextField(Copy.zh ? "每月年金／收入" : "Monthly payout", text: $scheduledMonthly).keyboardType(.decimalPad)
                        TextField(Copy.zh ? "年期" : "Years", text: $scheduledYears).keyboardType(.numberPad)
                        if type != "ANNUITY" {
                            TextField(Copy.zh ? "結餘（如有）" : "Balance (if any)", text: $balance).keyboardType(.decimalPad)
                        }
                    } else {
                        TextField(Copy.zh ? "結餘" : "Balance", text: $balance).keyboardType(.decimalPad)
                    }
                    TextField(Copy.zh ? "貨幣" : "Currency", text: $currency).textInputAutocapitalization(.characters)
                    TextField(Copy.zh ? "可取年齡" : "Access age", text: $accessibleAge).keyboardType(.numberPad)
                }
                if !isPayout || type != "ANNUITY" {
                    Section(Copy.zh ? "供款" : "Contributions") {
                        Picker(Copy.zh ? "頻率" : "Frequency", selection: $frequency) {
                            Text(Copy.zh ? "每月" : "Monthly").tag("monthly")
                            Text(Copy.zh ? "每季" : "Quarterly").tag("quarterly")
                            Text(Copy.zh ? "每年" : "Yearly").tag("annual")
                        }
                        TextField(Copy.zh ? "自己供款" : "Employee", text: $employee).keyboardType(.decimalPad)
                        TextField(Copy.zh ? "僱主供款" : "Employer", text: $employer).keyboardType(.decimalPad)
                        TextField(Copy.zh ? "自願供款" : "Voluntary", text: $voluntary).keyboardType(.decimalPad)
                        Toggle(Copy.zh ? "仍在供款" : "Still contributing", isOn: Binding(
                            get: { status == "active" },
                            set: { status = $0 ? "active" : "contribution_stopped" }
                        ))
                    }
                }
                Section(Copy.zh ? "回報同計劃" : "Return & plan") {
                    TextField(Copy.zh ? "預期年回報 %" : "Expected annual return %", text: $expectedReturn).keyboardType(.decimalPad)
                    Toggle(Copy.zh ? "計入退休推算" : "Include in retirement projection", isOn: $includeInProjection)
                    TextField(Copy.zh ? "備註" : "Notes", text: $notes)
                }
                if rowId != nil {
                    Section {
                        Button(role: .destructive) {
                            if let id = rowId { book.deleteRow("retirementAccounts", id) }
                            dismiss()
                        } label: {
                            Text(Copy.zh ? "刪除帳戶" : "Delete account")
                        }
                    }
                }
            }
            .navigationTitle(rowId == nil ? (Copy.zh ? "新退休帳戶" : "New account") : (Copy.zh ? "編輯退休帳戶" : "Edit account"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.zh ? "取消" : "Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(Copy.zh ? "儲存" : "Save", action: save) }
            }
            .onAppear(perform: load)
        }
    }

    private func typeChip(_ t: String) -> String {
        switch t {
        case "OTHER_LOCKED_RETIREMENT": return Copy.zh ? "其他" : "Other"
        case "PENSION": return Copy.zh ? "退休金" : "Pension"
        case "ANNUITY": return Copy.zh ? "年金" : "Annuity"
        default: return t
        }
    }

    private func defaultName(_ t: String) -> String {
        switch t {
        case "PENSION": return Copy.zh ? "退休金" : "Pension"
        case "ANNUITY": return Copy.zh ? "年金" : "Annuity"
        case "OTHER_LOCKED_RETIREMENT": return Copy.zh ? "鎖定退休" : "Locked retirement"
        default: return t
        }
    }

    private func load() {
        guard let id = rowId, let row = book.rawRows("retirementAccounts").first(where: { ($0["id"] as? String) == id }) else {
            name = defaultName(type)
            return
        }
        name = (row["name"] as? String) ?? ""
        type = (row["type"] as? String) ?? "MPF"
        balance = fmt(row["currentBalance"])
        currency = (row["currency"] as? String) ?? "HKD"
        accessibleAge = fmt(row["accessibleAge"])
        employee = fmt(row["employeeContributionAmount"])
        employer = fmt(row["employerContributionAmount"])
        voluntary = fmt(row["voluntaryContributionAmount"])
        frequency = (row["contributionFrequency"] as? String) ?? "monthly"
        let rate = (row["expectedAnnualReturnRate"] as? NSNumber)?.doubleValue ?? 0.05
        expectedReturn = String(format: "%g", rate > 1 ? rate : rate * 100)
        status = (row["status"] as? String) ?? "active"
        includeInProjection = (row["includeInRetirementProjection"] as? Bool) ?? true
        scheduledMonthly = fmt(row["scheduledMonthlyIncome"])
        if let y = row["scheduledIncomeYears"] as? NSNumber { scheduledYears = String(format: "%g", y.doubleValue) }
        notes = (row["notes"] as? String) ?? ""
    }

    private func fmt(_ value: Any?) -> String {
        if let n = value as? NSNumber { return n.doubleValue == 0 ? "" : String(format: "%g", n.doubleValue) }
        if let s = value as? String { return s }
        return ""
    }

    private func save() {
        let id = rowId ?? "ra-\(UUID().uuidString.prefix(8).lowercased())"
        let rateRaw = PadMath.resolve(expectedReturn)
        let rate = rateRaw > 1 ? rateRaw / 100 : rateRaw
        let today = TodayPage.dayKey(Date())
        var row: [String: Any] = [
            "id": id,
            "name": name.isEmpty ? defaultName(type) : name,
            "type": type,
            "currency": currency.isEmpty ? "HKD" : currency,
            "currentBalance": isPayout ? PadMath.resolve(balance) : PadMath.resolve(balance),
            "balanceAsOf": today,
            "status": isPayout && type == "ANNUITY" ? "withdrawal_phase" : status,
            "accessibleAge": PadMath.resolve(accessibleAge),
            "accessRule": isPayout ? "scheduled_income" : "age_based",
            "contributionFrequency": frequency,
            "employeeContributionAmount": PadMath.resolve(employee),
            "employerContributionAmount": PadMath.resolve(employer),
            "voluntaryContributionAmount": PadMath.resolve(voluntary),
            "employeeContributionGrowthRate": 0,
            "employerContributionGrowthRate": 0,
            "voluntaryContributionGrowthRate": 0,
            "expectedAnnualReturnRate": rate,
            "annualFeeRate": type == "MPF" ? 0.008 : 0,
            "annualContributionChargeRate": 0,
            "withdrawalStrategy": isPayout ? "scheduled_income" : "annual_drawdown",
            "includeInRetirementProjection": includeInProjection,
            "updatedAt": ISO8601DateFormatter().string(from: Date()),
        ]
        if isPayout {
            let monthly = PadMath.resolve(scheduledMonthly)
            let years = PadMath.resolve(scheduledYears)
            let start = PadMath.resolve(accessibleAge)
            row["scheduledMonthlyIncome"] = monthly
            row["scheduledAnnualIncome"] = monthly * 12
            row["scheduledIncomeYears"] = years
            row["scheduledIncomeStartAge"] = start
            row["scheduledIncomeEndAge"] = start + years
            if type == "ANNUITY" {
                row["currentBalance"] = 0
                row["contributionFrequency"] = "one_off"
            }
        }
        if !notes.isEmpty { row["notes"] = notes }
        if rowId == nil { row["createdAt"] = ISO8601DateFormatter().string(from: Date()) }
        book.saveRow("retirementAccounts", row)
        dismiss()
    }
}

// MARK: - Time deposits editor (定期存款 / time saving)

struct TimeDepositEditor: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    var rowId: String?
    @State private var bank = ""
    @State private var amount = ""
    @State private var currency = "HKD"
    @State private var rate = ""
    @State private var startDate = ""
    @State private var endDate = ""
    @State private var interest = ""
    @State private var accountId = ""
    @State private var proceeds = ""

    var body: some View {
        NavigationStack {
            Form {
                Section(Copy.zh ? "定期存款" : "Time deposit") {
                    TextField(Copy.zh ? "銀行" : "Bank", text: $bank)
                    TextField(Copy.zh ? "本金" : "Principal", text: $amount).keyboardType(.decimalPad)
                    TextField(Copy.zh ? "貨幣" : "Currency", text: $currency).textInputAutocapitalization(.characters)
                    TextField(Copy.zh ? "年利率 %" : "Annual rate %", text: $rate).keyboardType(.decimalPad)
                    TextField(Copy.zh ? "開始 yyyy-MM-dd" : "Start yyyy-MM-dd", text: $startDate)
                        .textInputAutocapitalization(.never)
                    TextField(Copy.zh ? "到期 yyyy-MM-dd" : "Maturity yyyy-MM-dd", text: $endDate)
                        .textInputAutocapitalization(.never)
                    TextField(Copy.zh ? "利息（可留空自動）" : "Interest (optional)", text: $interest).keyboardType(.decimalPad)
                }
                Section(Copy.zh ? "帳戶" : "Account") {
                    Picker(Copy.zh ? "連結帳戶" : "Linked account", selection: $accountId) {
                        Text(Copy.zh ? "冇指定" : "None").tag("")
                        ForEach(book.accounts.filter { $0.currency != "MILES" }) { acc in
                            Text(Copy.name(acc.name, acc.nameZh)).tag(acc.id)
                        }
                    }
                    TextField(Copy.zh ? "到期去向" : "Proceeds destination", text: $proceeds)
                }
                if rowId != nil {
                    Section {
                        Button(role: .destructive) {
                            if let id = rowId { book.deleteRow("deposits", id) }
                            dismiss()
                        } label: { Text(Copy.zh ? "刪除" : "Delete") }
                    }
                }
            }
            .navigationTitle(rowId == nil ? (Copy.zh ? "新定期" : "New deposit") : (Copy.zh ? "編輯定期" : "Edit deposit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.zh ? "取消" : "Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(Copy.zh ? "儲存" : "Save", action: save) }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard let id = rowId, let row = book.rawRows("deposits").first(where: { ($0["id"] as? String) == id }) else {
            startDate = TodayPage.dayKey(Date())
            return
        }
        bank = (row["bank"] as? String) ?? ""
        amount = fmt(row["amount"])
        currency = (row["currency"] as? String) ?? "HKD"
        let r = (row["rate"] as? NSNumber)?.doubleValue ?? 0
        rate = String(format: "%g", r > 1 ? r : r * 100)
        startDate = (row["startDate"] as? String) ?? ""
        endDate = (row["endDate"] as? String) ?? ""
        interest = fmt(row["interest"])
        accountId = (row["accountId"] as? String) ?? ""
        proceeds = (row["proceedsDestination"] as? String) ?? ""
    }

    private func fmt(_ value: Any?) -> String {
        if let n = value as? NSNumber { return n.doubleValue == 0 ? "" : String(format: "%g", n.doubleValue) }
        if let s = value as? String { return s }
        return ""
    }

    private func save() {
        let id = rowId ?? "td-\(UUID().uuidString.prefix(8).lowercased())"
        let rateRaw = PadMath.resolve(rate)
        let rateFrac = rateRaw > 1 ? rateRaw / 100 : rateRaw
        var row: [String: Any] = [
            "id": id,
            "bank": bank,
            "amount": PadMath.resolve(amount),
            "currency": currency.isEmpty ? "HKD" : currency,
            "rate": rateFrac,
            "startDate": startDate,
            "endDate": endDate,
            "interest": PadMath.resolve(interest),
            "accountId": accountId,
        ]
        if !proceeds.isEmpty { row["proceedsDestination"] = proceeds }
        book.saveRow("deposits", row)
        dismiss()
    }
}

/// Marathon / promo saving editor — port of web `PromoEditor` in reports-deposits.tsx.
struct MarathonPromoEditor: View {
    @EnvironmentObject private var book: Book
    @Environment(\.dismiss) private var dismiss
    var rowId: String?
    @State private var name = ""
    @State private var accountId = ""
    @State private var amount = ""
    @State private var currency = "HKD"
    @State private var access = "unknown"
    @State private var tiers: [MarathonTier] = []
    @State private var rateText: [String: String] = [:]

    private var priced: [MarathonTier] {
        tiers.map { t in
            let n = Double(rateText[t.id] ?? "") ?? t.rate
            return MarathonTier(id: t.id, from: t.from, to: t.to, rate: n.isFinite ? n : 0)
        }
    }

    private var estimate: MarathonInterestResult {
        MarathonCalc.marathonInterest(amount: PadMath.resolve(amount), tiers: priced)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(Copy.zh
                         ? "預設欄位係公開嘅 Marathon 檔期參考，可以改日期同利率。"
                         : "Seeded from published Marathon bands — every date and rate stays editable.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section(Copy.zh ? "優惠存款" : "Promo saving") {
                    TextField(Copy.zh ? "名稱" : "Name", text: $name)
                    Picker(Copy.zh ? "連結帳戶" : "Linked account", selection: $accountId) {
                        Text(Copy.zh ? "冇指定" : "None").tag("")
                        ForEach(book.accounts.filter { $0.currency != "MILES" && $0.type != "miles" }) { acc in
                            Text(Copy.name(acc.name, acc.nameZh)).tag(acc.id)
                        }
                    }
                    Picker(Copy.zh ? "貨幣" : "Currency", selection: $currency) {
                        Text("HKD").tag("HKD")
                        Text("USD").tag("USD")
                    }
                    .onChange(of: currency) { _, next in
                        guard rowId == nil else { return }
                        seedTiers(for: next)
                    }
                    TextField(Copy.zh ? "本金" : "Amount", text: $amount).keyboardType(.decimalPad)
                }
                Section(Copy.zh ? "利率檔期" : "Rate tiers") {
                    ForEach(Array(tiers.enumerated()), id: \.element.id) { index, tier in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("\(index + 1)").font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                Button(role: .destructive) {
                                    tiers.removeAll { $0.id == tier.id }
                                    rateText[tier.id] = nil
                                } label: {
                                    Image(systemName: "trash")
                                }
                            }
                            TextField(Copy.zh ? "開始 yyyy-MM-dd" : "Start yyyy-MM-dd", text: bindingFrom(tier.id))
                                .textInputAutocapitalization(.never)
                            TextField(Copy.zh ? "結束 yyyy-MM-dd" : "End yyyy-MM-dd", text: bindingTo(tier.id))
                                .textInputAutocapitalization(.never)
                            HStack {
                                TextField(Copy.zh ? "年利率 %" : "Rate %", text: bindingRate(tier.id))
                                    .keyboardType(.decimalPad)
                                Spacer()
                                let row = estimate.rows.first { $0.id == tier.id }
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(Copy.zh ? "\(row?.days ?? 0) 日" : "\(row?.days ?? 0) days")
                                        .font(.caption).foregroundStyle(.secondary)
                                    Text("+" + Copy.money(row?.interest ?? 0, currency))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(Ink.income)
                                        .monospacedDigit()
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    Button(Copy.zh ? "新增檔期" : "Add tier") { addTier() }
                }
                if estimate.overlap {
                    Section {
                        Text(Copy.zh ? "檔期日期有重疊，利息估算可能重複計算。" : "Tier dates overlap — interest may be double-counted.")
                            .font(.footnote)
                            .foregroundStyle(Ink.expense)
                    }
                }
                Section {
                    HStack {
                        Text(Copy.zh ? "估算利息" : "Estimated interest")
                        Spacer()
                        Text("+" + Copy.money(estimate.total, currency))
                            .fontWeight(.semibold)
                            .foregroundStyle(Ink.income)
                            .monospacedDigit()
                    }
                    Picker(Copy.zh ? "資金靈活度" : "Accessibility", selection: $access) {
                        Text(Copy.zh ? "未知" : "Unknown").tag("unknown")
                        Text(Copy.zh ? "可動用" : "Accessible").tag("accessible")
                        Text(Copy.zh ? "受限" : "Restricted").tag("restricted")
                    }
                }
                if rowId != nil {
                    Section {
                        Button(role: .destructive) {
                            if let id = rowId { book.deleteRow("promoSavings", id) }
                            dismiss()
                        } label: { Text(Copy.zh ? "刪除" : "Delete") }
                    }
                }
            }
            .navigationTitle(rowId == nil
                             ? (Copy.zh ? "新增 Marathon" : "Add Marathon")
                             : (Copy.zh ? "編輯優惠存款" : "Edit promo"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.zh ? "取消" : "Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(Copy.zh ? "儲存" : "Save", action: save) }
            }
            .onAppear(perform: load)
        }
    }

    private func bindingFrom(_ id: String) -> Binding<String> {
        Binding(
            get: { tiers.first { $0.id == id }?.from ?? "" },
            set: { v in if let i = tiers.firstIndex(where: { $0.id == id }) { tiers[i].from = v } }
        )
    }
    private func bindingTo(_ id: String) -> Binding<String> {
        Binding(
            get: { tiers.first { $0.id == id }?.to ?? "" },
            set: { v in if let i = tiers.firstIndex(where: { $0.id == id }) { tiers[i].to = v } }
        )
    }
    private func bindingRate(_ id: String) -> Binding<String> {
        Binding(
            get: { rateText[id] ?? "" },
            set: { rateText[id] = $0 }
        )
    }

    private func seedTiers(for ccy: String) {
        let seeded = MarathonCalc.scbMarathonTiers(currency: ccy)
        tiers = seeded
        rateText = Dictionary(uniqueKeysWithValues: seeded.map { ($0.id, String(format: "%g", $0.rate)) })
    }

    private func addTier() {
        let last = tiers.last
        let from = last.map { dayAfter($0.to) } ?? TodayPage.dayKey(Date())
        let id = "tier-\(UUID().uuidString.prefix(6).lowercased())"
        let rate = last.map { Double(rateText[$0.id] ?? "") ?? $0.rate } ?? 0
        tiers.append(MarathonTier(id: id, from: from, to: from, rate: rate))
        rateText[id] = String(format: "%g", rate)
    }

    private func dayAfter(_ iso: String) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withFullDate, .withDashSeparatorInDate]
        f.timeZone = TimeZone(secondsFromGMT: 0)
        guard let d = f.date(from: iso), let next = Calendar(identifier: .gregorian).date(byAdding: .day, value: 1, to: d) else {
            return iso
        }
        return f.string(from: next)
    }

    private func load() {
        if name.isEmpty {
            name = Copy.zh ? "渣打 Marathon" : "SCB Marathon"
        }
        guard let id = rowId, let row = book.rawRows("promoSavings").first(where: { ($0["id"] as? String) == id }) else {
            accountId = book.accounts.first { $0.currency != "MILES" && $0.type != "miles" && !$0.hidden }?.id ?? ""
            seedTiers(for: currency)
            return
        }
        name = Copy.name((row["name"] as? String) ?? "", (row["nameZh"] as? String) ?? "")
        if name.isEmpty { name = Copy.zh ? "渣打 Marathon" : "SCB Marathon" }
        accountId = (row["accountId"] as? String) ?? ""
        currency = ((row["currency"] as? String) ?? "HKD").uppercased() == "USD" ? "USD" : "HKD"
        amount = {
            let n = (row["residualHkd"] as? NSNumber)?.doubleValue ?? 0
            return n == 0 ? "" : String(format: "%g", n)
        }()
        access = (row["accessibility"] as? String) ?? "unknown"
        let schedule = row["rateSchedule"] as? [[String: Any]] ?? []
        if schedule.isEmpty {
            seedTiers(for: currency)
        } else {
            tiers = schedule.enumerated().map { i, step in
                MarathonTier(
                    id: "tier-\(i + 1)",
                    from: (step["from"] as? String) ?? "",
                    to: (step["to"] as? String) ?? "",
                    rate: (step["rate"] as? NSNumber)?.doubleValue ?? 0
                )
            }
            rateText = Dictionary(uniqueKeysWithValues: tiers.map { ($0.id, String(format: "%g", $0.rate)) })
        }
    }

    private func save() {
        let residual = PadMath.resolve(amount)
        let usable = priced.filter { MarathonCalc.inclusiveDays($0.from, $0.to) > 0 && $0.rate > 0 }
        guard residual > 0, !usable.isEmpty else { return }
        let ends = priced.map(\.to).filter { !$0.isEmpty }.sorted()
        let id = rowId ?? "promo-\(UUID().uuidString.prefix(8).lowercased())"
        let label = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (Copy.zh ? "渣打 Marathon" : "SCB Marathon")
            : name.trimmingCharacters(in: .whitespacesAndNewlines)
        var row: [String: Any] = [
            "id": id,
            "accountId": accountId,
            "residualHkd": residual,
            "currency": currency,
            "rateSchedule": priced.map { ["from": $0.from, "to": $0.to, "rate": $0.rate] as [String: Any] },
            "arrangementEnd": ends.last ?? "",
            "accessibility": access,
            "distinctFromTd": true,
            "name": label,
            "nameZh": label,
        ]
        book.saveRow("promoSavings", row)
        dismiss()
    }
}
