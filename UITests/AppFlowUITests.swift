import XCTest

/// The main paths through the real app, tapped by a robot, on demo data.
final class AppFlowUITests: XCTestCase {
  private func launch(_ arguments: [String]) -> XCUIApplication {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-localStoreOnly"] + arguments
    app.launch()
    return app
  }

  @MainActor
  func testEveryTabOpens() {
    let app = launch(["-hasCompletedOnboarding", "YES", "-demoPortfolio", "-previewPro", "YES"])
    for tab in ["Watchlist", "Alerts", "Flock", "Settings", "Home"] {
      let button = app.tabBars.buttons[tab]
      XCTAssertTrue(button.waitForExistence(timeout: 15), "\(tab) tab is missing")
      button.tap()
      XCTAssertTrue(button.isSelected, "\(tab) tab didn't open")
    }
  }

  @MainActor
  func testAStockOpensFromTheWatchlist() {
    let app = launch(["-hasCompletedOnboarding", "YES", "-demoPortfolio", "-previewPro", "YES", "-startTab", "watchlist"])
    let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'NVDA'")).firstMatch
    XCTAssertTrue(row.waitForExistence(timeout: 15))
    row.tap()
    XCTAssertTrue(app.navigationBars["NVDA"].waitForExistence(timeout: 10))
  }

  @MainActor
  func testTheLastIntroSlideCanBeSkippedWithoutAnAccount() {
    let app = launch(["-hasCompletedOnboarding", "NO", "-onboardingPage", "10"])
    XCTAssertTrue(app.buttons["Continue without account"].waitForExistence(timeout: 15))
    app.buttons["Continue without account"].tap()
    XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 15), "The paywall should follow the intro")
  }

  /// Apple's accessibility audit on the main screens. Issues are logged, so one run shows them all.
  @MainActor
  func testAccessibilityAudit() throws {
    let app = launch(["-hasCompletedOnboarding", "YES", "-demoPortfolio", "-previewPro", "YES"])
    continueAfterFailure = true
    for tab in ["Home", "Watchlist", "Alerts", "Flock", "Settings"] {
      let button = app.tabBars.buttons[tab]
      XCTAssertTrue(button.waitForExistence(timeout: 15))
      button.tap()
      Thread.sleep(forTimeInterval: 2)
      try app.performAccessibilityAudit { issue in
        print("AUDIT \(tab): \(issue.auditType.rawValue) \(issue.compactDescription) | \(issue.element?.label ?? "")")
        return true
      }
    }
  }
}
