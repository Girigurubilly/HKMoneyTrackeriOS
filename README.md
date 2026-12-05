# MoneyTracker（我的錢途）

iPhone / iPhone Duo 原生殼。畫面係而家嘅 HK Life Money（https://girigurubilly.github.io/MoneyTracker/），報表同「更多」全部仲喺度。帳留喺呢個 App，唔係 Safari。

英文介面個名係 **MoneyTracker**。繁體中文介面個名係 **我的錢途**。

摺埋係外屏，打開係內屏。外屏同真正外接螢幕鎖直向，直向攞住都唔會轉版。手機同內屏仍然可以轉。

## iCloud

第一次打開會彈出「MoneyTracker 想取用 iCloud」，同其他系統權限一樣。未允許之前唔會讀寫 iCloud。

1. 設定 → 你的名字 → iCloud → 打開 iCloud Drive。
2. Xcode → target MyMoneyTracker → Signing & Capabilities → iCloud → 勾 iCloud Documents。容器 `iCloud.hk.giriguru.mymoneytracker`。
3. 要付費 Apple Developer Program。
4. 重新 Run。

## 喺 Xcode 開

1. 解壓，雙擊 `MyMoneyTracker.xcodeproj`。
2. Signing 揀你嘅 Team。
3. 目的地揀 iPhone 或 iPhone Duo，按 Run。
