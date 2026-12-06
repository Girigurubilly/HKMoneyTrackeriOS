# MoneyTracker（我的錢途）

> **Temporary:** iCloud Drive sync is off (`LedgerStore.iCloudEnabled = false`). Ledger is local Application Support only. **JSON document-picker export remains the backup path** until a later sync decision (do not expect Drive sync in this PR). Re-enable iCloud only by flipping that flag and restoring entitlements when Billy asks.


iPhone / iPhone Duo 的 SwiftUI App，畫面唔再用網頁。

顏色、字、白卡、五欄鍵盤、圓環同報表入口跟而家 HK Life Money。英文名 MoneyTracker。系統語言係中文，或者按「繁 / EN」，就用繁體。

今天、資產、預算、記一筆可以改帳本。報表同「更多」入面的定期、持倉、定期存款、旅程、退休帳戶會顯示已儲存的資料。

摺埋的外屏同真正外接螢幕鎖直向。內屏鍵盤放右邊。（iCloud 暫時關閉，唔會再問允許。）

## 喺 Xcode 開

1. 解壓，雙擊 `MyMoneyTracker.xcodeproj`。
2. Signing 揀你的 Team。**暫時唔使**開 iCloud Documents（`LedgerStore.iCloudEnabled = false`）。
3. 目的地揀 iPhone 或 iPhone Duo，按 Run。


## 網頁帳本 → App（唔開網頁）

Safari／主畫面 PWA 同呢個 App **唔共用** IndexedDB。請喺網頁「更多 → 匯入／備份」匯出 JSON，再開 App **更多 → 匯入網頁 JSON 備份**。帳本暫時只存本機；匯入／匯出 JSON 仍然係備份方式。

Shortcuts 可以用：

`https://girigurubilly.github.io/MoneyTracker/?add=expense&amount=AMOUNT&merchant=MERCHANT&card=CARD`

或 `mymoneytracker://add?add=expense&amount=…`（確認後先入帳）。唔會用 WKWebView 載入 GitHub。


## 外觀、使用模式、保安

更多 → 外觀：主題、字級、標準／長輩／兒童模式。  
更多 → 保安：Face ID／裝置密碼鎖定 App（原生 LocalAuthentication，唔開網頁）。  
持倉同價格報表用 SwiftUI，唔再係純 RecordBrowser。


## 記一筆／一次性／固定收支

輸入畫面跟網頁 Composer：先揀分類（費用／收入／轉帳／批量輸入），再係帳戶＋分類路徑＋金額、日期時間＋已付、底部 keypad。一次性同固定收支唔再用通用 RecordEdit。

## Gap close (close-high-gaps)
Native SwiftUI trip detail/hub, deeper cash flow & year-compare, yearly cell editor, retirement setup + year path. No WKWebView; Apple Pay / Octopus still out of scope.

### Polish (later tip)
TripPlanner native estimate/proposal/link handoff; projected-year uses YearlyProjectionCalc; deposits summary/promos/briefing; living mortgage stress + 12-mo path; holdings CSV import; recent-payee chips; mortgage splitWithId mates. AASA draft under `/workspace/moneytracker-aasa-notes` (not published).
