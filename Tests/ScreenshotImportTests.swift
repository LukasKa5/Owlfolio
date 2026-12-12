import Foundation
import Testing
@testable import Dipwise

@Suite("Screenshot import")
struct ScreenshotImportTests {
  @Test("Numbers written either way")
  func numbers() {
    #expect(ScreenshotImport.number("1.234,56 €") == 1234.56)
    #expect(ScreenshotImport.number("$1,234.56") == 1234.56)
    #expect(ScreenshotImport.number("40,5") == 40.5)
    #expect(ScreenshotImport.number("1,500") == 1500)
    #expect(ScreenshotImport.number("Stk.") == nil)
  }

  @Test("Rows with a ticker and shares, without Apple Intelligence")
  func heuristic() {
    let found = ScreenshotImport.heuristicPositions(from: [
      "Portfolio",
      "Total 24.512,30 € | +3,2 %",
      "AAPL | 12 Stk. | +12,4 %",
      "Apple Inc. | Ø 182,40 €",
      "MSFT | 5 Stk. | Ø 310,00 € | +8,1 %",
    ])
    #expect(found.map(\.rawSymbol) == ["AAPL", "MSFT"])
    #expect(found.first?.shares == 12)
    #expect(found.last?.averageCost == 310)
  }

  @Test("Reads a broker screenshot on the device")
  func screenshot() async throws {
    let bundle = try #require(Bundle.allBundles.first { $0.bundlePath.hasSuffix(".xctest") })
    let url = try #require(bundle.url(forResource: "broker-screenshot", withExtension: "png"))
    let rows = try await ScreenshotImport.textRows(in: Data(contentsOf: url))
    let found = ScreenshotImport.heuristicPositions(from: rows)
    #expect(found.map(\.rawSymbol) == ["AAPL", "MSFT", "VWCE"], "rows: \(rows)")
    #expect(found.map(\.shares) == [12, 5, 40.5], "rows: \(rows)")
  }
}
