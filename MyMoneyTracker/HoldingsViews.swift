import SwiftUI
import UniformTypeIdentifiers

struct HoldingsPageView: View {
    @EnvironmentObject private var book: Book
    @State private var editing: HoldingRow? = nil
    @State private var creating = false
    @State private var symbol = ""
    @State private var name = ""
    @State private var market = "hk"
    @State private var qty = ""
    @State private var price = ""
    @State private var cost = ""
    @State private var currency = "HKD"
    @State private var importingCSV = false
    @State private var importMessage = ""
    @State private var refreshingQuotes = false
    @State private var quoteMessage = ""

    private var rows: [HoldingRow] { HoldingsCalc.parse(book.rawRows("holdings")) }

    var body: some View {
        let _ = book.localeTick
        let mv = HoldingsCalc.totalMarketValue(rows) { book.toHKD($0, $1) }
        let gain = HoldingsCalc.totalGain(rows) { book.toHKD($0, $1) }
        VStack(alignment: .leading, spacing: 12) {
            Card {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Copy.marketValue).font(.system(size: 12)).foregroundStyle(Ink.muted)
                        Text(Copy.money(mv, "HKD")).font(.system(size: 24, weight: .bold, design: .rounded)).monospacedDigit()
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(Copy.unrealized).font(.system(size: 12)).foregroundStyle(Ink.muted)
                        Text((gain >= 0 ? "+" : "−") + Copy.money(abs(gain), "HKD"))
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(gain >= 0 ? Ink.income : Ink.expense)
                            .monospacedDigit()
                    }
                }
                .padding(16)
            }
            HStack(spacing: 12) {
                Button { importingCSV = true } label: {
                    Label(Copy.zh ? "匯入 CSV" : "Import CSV", systemImage: "square.and.arrow.down")
                }
                .foregroundStyle(Ink.accent)
                Button {
                    Task { await refreshQuotes() }
                } label: {
                    if refreshingQuotes {
                        ProgressView().controlSize(.small)
                    } else {
                        Label(Copy.zh ? "更新報價" : "Refresh quotes", systemImage: "arrow.clockwise")
                    }
                }
                .foregroundStyle(Ink.accent)
                .disabled(refreshingQuotes || rows.isEmpty)
                Spacer()
                Button { creating = true } label: {
                    Label(Copy.zh ? "新增" : "Add", systemImage: "plus")
                }
                .foregroundStyle(Ink.accent)
            }
            .padding(.horizontal, 16)
            if !importMessage.isEmpty {
                Text(importMessage).font(.system(size: 12)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
            }
            if !quoteMessage.isEmpty {
                Text(quoteMessage).font(.system(size: 12)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
            }
            if rows.isEmpty {
                Card {
                    Text(Copy.noHoldings).foregroundStyle(Ink.muted).padding(16)
                }
            } else {
                Card {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        if index > 0 { Hairline() }
                        Button { editing = row } label: {
                            HStack(alignment: .top, spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.title).font(.system(size: 16, weight: .semibold)).foregroundStyle(Ink.foreground)
                                    Text("\(row.symbol) · \(row.market.uppercased()) · \(Copy.qty) \(format(row.quantity))")
                                        .font(.system(size: 12)).foregroundStyle(Ink.muted)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(Copy.money(book.toHKD(row.marketValue, row.currency), "HKD"))
                                        .font(.system(size: 15, weight: .semibold)).monospacedDigit().foregroundStyle(Ink.foreground)
                                    if let pct = row.gainPct {
                                        Text(String(format: "%@%.1f%%", row.gain >= 0 ? "+" : "−", abs(pct) * 100))
                                            .font(.system(size: 12))
                                            .foregroundStyle(row.gain >= 0 ? Ink.income : Ink.expense)
                                    } else {
                                        Text(Copy.lastPrice + " " + Copy.money(row.lastPrice, row.currency))
                                            .font(.system(size: 12)).foregroundStyle(Ink.muted)
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: 64)
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
        }
        .sheet(isPresented: $creating) { editor(nil) }
        .sheet(item: $editing) { row in editor(row) }
        .fileImporter(isPresented: $importingCSV, allowedContentTypes: [.commaSeparatedText, .plainText, .data, .text], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                do {
                    let text = try String(contentsOf: url, encoding: .utf8)
                    let parsed = HoldingsCalc.parseHoldingsFile(text)
                    guard !parsed.rows.isEmpty else {
                        importMessage = Copy.zh ? "檔案冇持倉列（支援 AAStocks / IBKR CSV）。" : "No holdings rows found (AAStocks / IBKR CSV)."
                        return
                    }
                    var existing = book.rawRows("holdings")
                    for row in parsed.rows {
                        let id = UUID().uuidString
                        existing.append([
                            "id": id,
                            "symbol": row.symbol,
                            "name": row.name,
                            "market": row.market,
                            "source": row.source,
                            "quantity": row.quantity,
                            "currency": row.currency,
                            "lastPrice": row.lastPrice,
                            "avgCost": row.avgCost,
                        ] as [String: Any])
                    }
                    book.replaceRawRows("holdings", existing)
                    importMessage = Copy.zh
                        ? "已匯入 \(parsed.rows.count) 筆（\(parsed.source)）。唔會連 GitHub 攞報價。"
                        : "Imported \(parsed.rows.count) rows (\(parsed.source)). No quote fetch from GitHub."
                } catch {
                    importMessage = Copy.zh ? "讀唔到檔案。" : "Could not read that file."
                }
            case .failure:
                importMessage = Copy.zh ? "取消匯入。" : "Import cancelled."
            }
        }
    }

    private func editor(_ existing: HoldingRow?) -> some View {
        NavigationStack {
            Form {
                Section {
                    TextField(Copy.zh ? "代號" : "Symbol", text: $symbol)
                    TextField(Copy.zh ? "名稱" : "Name", text: $name)
                    Picker(Copy.zh ? "市場" : "Market", selection: $market) {
                        Text("HK").tag("hk")
                        Text("US").tag("us")
                    }
                    .pickerStyle(.segmented)
                    TextField(Copy.qty, text: $qty).keyboardType(.decimalPad)
                    TextField(Copy.lastPrice, text: $price).keyboardType(.decimalPad)
                    TextField(Copy.zh ? "平均成本" : "Avg cost", text: $cost).keyboardType(.decimalPad)
                    TextField(Copy.zh ? "貨幣" : "Currency", text: $currency)
                }
            }
            .navigationTitle(existing == nil ? (Copy.zh ? "新增持倉" : "Add holding") : (Copy.zh ? "編輯持倉" : "Edit holding"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.zh ? "取消" : "Cancel") { creating = false; editing = nil }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.zh ? "儲存" : "Save") { save(existing) }
                }
                if existing != nil {
                    ToolbarItem(placement: .bottomBar) {
                        Button(role: .destructive) { delete(existing!) } label: { Text(Copy.zh ? "刪除" : "Delete") }
                    }
                }
            }
            .onAppear {
                if let e = existing {
                    symbol = e.symbol; name = e.name; market = e.market
                    qty = e.quantity == 0 ? "" : String(format: "%g", e.quantity)
                    price = e.lastPrice == 0 ? "" : String(format: "%g", e.lastPrice)
                    cost = e.avgCost == 0 ? "" : String(format: "%g", e.avgCost)
                    currency = e.currency
                } else {
                    symbol = ""; name = ""; market = "hk"; qty = ""; price = ""; cost = ""; currency = "HKD"
                }
            }
        }
    }

    private func save(_ existing: HoldingRow?) {
        var rows = book.rawRows("holdings")
        let sym = HoldingsCalc.normalizeSymbol(market: market, raw: symbol)
        let id = existing?.id ?? "h-\(Int(Date().timeIntervalSince1970 * 1000))"
        let payload: [String: Any] = [
            "id": id,
            "symbol": sym,
            "name": name.isEmpty ? sym : name,
            "market": market,
            "source": "manual",
            "quantity": PadMath.resolve(qty),
            "currency": currency.isEmpty ? "HKD" : currency,
            "lastPrice": PadMath.resolve(price),
            "avgCost": PadMath.resolve(cost),
            "lastPriceAt": TodayPage.dayKey(Date()),
            "accountId": existing?.accountId ?? "",
        ]
        if let idx = rows.firstIndex(where: { ($0["id"] as? String) == id }) {
            rows[idx] = payload
        } else {
            rows.append(payload)
        }
        book.replaceRawRows("holdings", rows)
        creating = false
        editing = nil
    }

    private func delete(_ row: HoldingRow) {
        let rows = book.rawRows("holdings").filter { ($0["id"] as? String) != row.id }
        book.replaceRawRows("holdings", rows)
        editing = nil
    }

    @MainActor
    private func refreshQuotes() async {
        refreshingQuotes = true
        quoteMessage = ""
        defer { refreshingQuotes = false }
        let current = HoldingsCalc.parse(book.rawRows("holdings"))
        guard !current.isEmpty else { return }
        let hits = await QuoteFetch.fetchHoldingQuotes(rows: current.map { (market: $0.market, symbol: $0.symbol) })
        var raw = book.rawRows("holdings")
        var updated = 0
        let stamp = TodayPage.dayKey(Date())
        for i in raw.indices {
            let market = (raw[i]["market"] as? String) ?? "hk"
            let symbol = (raw[i]["symbol"] as? String) ?? ""
            let key = QuoteFetch.quoteKey(market: market, symbol: symbol)
            guard var hit = hits[key] else { continue }
            if hit.pence { hit.price /= 100; if let p = hit.prevClose { hit.prevClose = p / 100 } }
            raw[i]["lastPrice"] = hit.price
            raw[i]["lastPriceAt"] = stamp
            if let name = hit.name, !name.isEmpty, ((raw[i]["name"] as? String) ?? "").isEmpty {
                raw[i]["name"] = name
            }
            updated += 1
        }
        if updated > 0 {
            book.replaceRawRows("holdings", raw)
        }
        quoteMessage = Copy.zh
            ? "已更新 \(updated)/\(current.count) 筆（騰訊／東財／Yahoo；唔經 GitHub）。"
            : "Updated \(updated)/\(current.count) (Tencent / Eastmoney / Yahoo; not via GitHub)."
    }

    private func format(_ n: Double) -> String {
        if n == n.rounded() { return String(Int(n)) }
        return String(format: "%g", n)
    }
}

struct PricesReportView: View {
    @EnvironmentObject private var book: Book
    @State private var refreshing = false
    @State private var message = ""
    private var rows: [HoldingRow] { HoldingsCalc.parse(book.rawRows("holdings")) }
    var body: some View {
        let _ = book.localeTick
        VStack(alignment: .leading, spacing: 12) {
            Text(Copy.zh ? "按持倉顯示最近價格。可一鍵向騰訊／東財／Yahoo 更新（唔會向 GitHub／Pages 拉價）。" : "Latest holdings prices. Refresh pulls Tencent / Eastmoney / Yahoo directly — not GitHub or Pages.")
                .font(.system(size: 13)).foregroundStyle(Ink.muted).padding(.horizontal, 16)
            HStack {
                Button {
                    Task { await refresh() }
                } label: {
                    if refreshing { ProgressView().controlSize(.small) }
                    else { Label(Copy.zh ? "更新報價" : "Refresh quotes", systemImage: "arrow.clockwise") }
                }
                .foregroundStyle(Ink.accent)
                .disabled(refreshing || rows.isEmpty)
                Spacer()
            }
            .padding(.horizontal, 16)
            if !message.isEmpty {
                Text(message).font(.system(size: 12)).foregroundStyle(Ink.muted).padding(.horizontal, 20)
            }
            if rows.isEmpty {
                Card { Text(Copy.noHoldings).foregroundStyle(Ink.muted).padding(16) }
            } else {
                Card {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        if index > 0 { Hairline() }
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.symbol).font(.system(size: 16, weight: .semibold))
                                Text(row.title).font(.system(size: 12)).foregroundStyle(Ink.muted).lineLimit(1)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(Copy.money(row.lastPrice, row.currency)).fontWeight(.semibold).monospacedDigit()
                                Text(row.lastPriceAt.isEmpty ? "—" : row.lastPriceAt).font(.system(size: 11)).foregroundStyle(Ink.muted)
                            }
                        }
                        .padding(.horizontal, 16).frame(minHeight: 56)
                    }
                }
            }
        }
    }

    @MainActor
    private func refresh() async {
        refreshing = true
        message = ""
        defer { refreshing = false }
        let current = HoldingsCalc.parse(book.rawRows("holdings"))
        let hits = await QuoteFetch.fetchHoldingQuotes(rows: current.map { (market: $0.market, symbol: $0.symbol) })
        var raw = book.rawRows("holdings")
        var updated = 0
        let stamp = TodayPage.dayKey(Date())
        for i in raw.indices {
            let market = (raw[i]["market"] as? String) ?? "hk"
            let symbol = (raw[i]["symbol"] as? String) ?? ""
            guard var hit = hits[QuoteFetch.quoteKey(market: market, symbol: symbol)] else { continue }
            if hit.pence { hit.price /= 100 }
            raw[i]["lastPrice"] = hit.price
            raw[i]["lastPriceAt"] = stamp
            if let name = hit.name, !name.isEmpty { raw[i]["name"] = name }
            updated += 1
        }
        if updated > 0 { book.replaceRawRows("holdings", raw) }
        message = Copy.zh
            ? "已更新 \(updated)/\(current.count) 筆。"
            : "Updated \(updated)/\(current.count)."
    }
}
