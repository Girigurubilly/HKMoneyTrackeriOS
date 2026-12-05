# Calc tests (Xcode)

`CalcLogicTests.sample.swift` is ready to drop into an Xcode unit-test target with `@testable import MyMoneyTracker`.

This Linux box has no Swift toolchain / iOS SDK, so tests were not executed here. On a Mac:

1. File → New → Target → Unit Testing Bundle (host MyMoneyTracker).
2. Add `CalcLogicTests.sample.swift` (rename to `.swift`) to that target.
3. Product → Test.
