import XCTest

/// Drives the real app through each scene of the App Store preview video, for Scripts/record_preview.sh to film. It
/// only runs when that script asks for it. The script films between the "go" and "stop" files in /tmp/cap.
/// DIPWISE_VIDEO_LANGUAGE=de films the German app.
final class AppPreviewTour: XCTestCase {
  private var isGerman: Bool { ProcessInfo.processInfo.environment["DIPWISE_VIDEO_LANGUAGE"] == "de" }

  private func label(_ english: String, _ german: String) -> String { isGerman ? german : english }

  private func film(_ name: String, _ arguments: [String], settle: TimeInterval = 7, _ scene: (XCUIApplication) -> Void) throws {
    try XCTSkipUnless(ProcessInfo.processInfo.environment["DIPWISE_VIDEO"] != nil)
    let app = XCUIApplication()
    app.launchArguments = ["-hasCompletedOnboarding", "YES", "-demoPortfolio", "-previewPro", "YES", "-shareWithFlock", "YES",
                           "-AppleLanguages", isGerman ? "(de)" : "(en)", "-AppleLocale", isGerman ? "de_DE" : "en_US", "-marketingDate", "2026-10-13"] + arguments
    app.launch()
    Thread.sleep(forTimeInterval: settle)
    FileManager.default.createFile(atPath: "/tmp/cap/go-\(name)", contents: nil)
    Thread.sleep(forTimeInterval: 1.5)
    scene(app)
    FileManager.default.createFile(atPath: "/tmp/cap/stop-\(name)", contents: nil)
    Thread.sleep(forTimeInterval: 1)
  }

  private func point(_ app: XCUIApplication, _ x: Double, _ y: Double) -> XCUICoordinate {
    app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
  }

  private func drag(_ app: XCUIApplication, from: (Double, Double), to: (Double, Double), speed: XCUIGestureVelocity = 300) {
    point(app, from.0, from.1).press(forDuration: 0.15, thenDragTo: point(app, to.0, to.1), withVelocity: speed, thenHoldForDuration: 0.2)
  }

  @MainActor func testHome() throws {
    try film("home", ["-startTab", "home"]) { app in
      drag(app, from: (0.5, 0.8), to: (0.5, 0.45), speed: 220)
      Thread.sleep(forTimeInterval: 0.6)
    }
  }

  @MainActor func testZone() throws {
    try film("zone", ["-openStock", "NVDA", "-show", "plan"]) { app in
      drag(app, from: (0.79, 0.749), to: (0.79, 0.80), speed: 60)
      drag(app, from: (0.79, 0.715), to: (0.79, 0.665), speed: 60)
      Thread.sleep(forTimeInterval: 0.5)
    }
  }

  @MainActor func testSmart() throws {
    try film("smart", ["-openStock", "NVDA", "-show", "plan", "-scrollToSmart"]) { app in
      for name in [label("Dip from high", "Rückgang vom Hoch"), label("Golden cross", "Goldenes Kreuz"), label("Oversold (RSI)", "Überverkauft (RSI)")] {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch.tap()
        Thread.sleep(forTimeInterval: 0.6)
      }
    }
  }

  @MainActor func testOdds() throws {
    try film("odds", ["-openStock", "NVDA", "-scrollToOdds"]) { app in
      Thread.sleep(forTimeInterval: 1)
      app.buttons[label("Sell zone", "Verkaufszone")].firstMatch.tap()
      Thread.sleep(forTimeInterval: 1.2)
      app.buttons[label("Buy zone", "Kaufzone")].firstMatch.tap()
      Thread.sleep(forTimeInterval: 0.8)
    }
  }

  @MainActor func testAlert() throws {
    try film("alert", ["-marketingScene", "lock"], settle: 0.3) { _ in
      Thread.sleep(forTimeInterval: 4)
    }
  }

  @MainActor func testFlock() throws {
    try film("flock", ["-startTab", "flock"]) { app in
      drag(app, from: (0.5, 0.75), to: (0.5, 0.35), speed: 220)
      Thread.sleep(forTimeInterval: 1)
    }
  }

  @MainActor func testWidgets() throws {
    try film("widgets", ["-marketingScene", "home-widgets"]) { _ in
      Thread.sleep(forTimeInterval: 2)
    }
  }
}
