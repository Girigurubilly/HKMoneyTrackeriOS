# MoneyTracker（我的錢途）

iPhone / iPhone Duo 的原生 App（SwiftUI），唔再係網頁殼。

英文名 **MoneyTracker**。系統語言係中文時，介面用繁體。

每日記帳：今天、資產、預算、記一筆、iCloud 備份。舊網頁帳本（App 入面的 IndexedDB）第一次打開會搬過嚟。退休、行程等未做成獨立畫面的資料會原樣留喺帳本檔，唔會刪走。

## Duo

摺埋的外屏，同真正的外接螢幕，鎖直向。就算直向攞住都唔會轉版。打開的內屏同普通 iPhone 可以轉（唔包括倒轉）。

## iCloud

第一次打開會彈出同其他權限一樣的框：「MoneyTracker 想取用 iCloud」。允許之後先會讀寫 iCloud Drive。

1. 設定要登入 Apple ID，並打開 iCloud Drive。
2. Xcode → target MyMoneyTracker → Signing & Capabilities → iCloud → iCloud Documents。容器 `iCloud.hk.giriguru.mymoneytracker`。
3. 要付費 Apple Developer Program。

備份成功後，檔案 App → iCloud Drive → MoneyTracker → `ledger.json`。

## 喺 Xcode 開

1. 解壓，雙擊 `MyMoneyTracker.xcodeproj`。
2. Signing & Capabilities 揀你的 Team。
3. 目的地揀 iPhone 或 iPhone Duo，按 Run。
