# MoneyTracker（我的錢途）

iPhone / iPhone Duo 原生殼。畫面係而家嘅 HK Life Money 網頁（https://girigurubilly.github.io/MoneyTracker/），帳留喺呢個 App 入面，唔係 Safari。網頁程式喺 [MoneyTracker](https://github.com/Girigurubilly/MoneyTracker)。

英文介面個名係 **MoneyTracker**。繁體中文介面個名係 **我的錢途**。

摺埋係外屏，打開係 7.6 吋內屏。個 App 會跟住個窗變大，網頁本身已經有 Duo 嘅闊屏版。

外接螢幕鎖直向。手機本身仍然可以轉。


## 喺 Xcode 開

1. 解壓，雙擊 `MyMoneyTracker.xcodeproj`。
2. 左邊揀 target **MyMoneyTracker** → **Signing & Capabilities** → 揀你嘅 Team。
3. 上面目的地揀你部 iPhone，或者 iPhone Duo（要 Xcode 有 iOS 27）。冇 Duo 模擬器都可以裝上真機。
4. 按 Run。

第一次要有網絡。開過一次之後，冇訊號都會用部機入面嗰份。

帳本係裝喺 App 度，同 Safari 嘅「加到主畫面」係分開兩份。
