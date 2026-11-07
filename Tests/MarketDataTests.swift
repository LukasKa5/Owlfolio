import Foundation
import Testing
@testable import Dipwise

@Suite("Market coverage on the Marketstack plan")
struct MarketDataTests {
  @Test("US listings have a 1D chart, other exchanges don't")
  func intradayIsUSOnly() {
    #expect(MarketData.hasIntradayChart("NVDA"))
    #expect(MarketData.hasIntradayChart("BRK-B"))
    #expect(!MarketData.hasIntradayChart("SAP.DE"))
    #expect(!MarketData.hasIntradayChart("VOD.L"))
    #expect(!MarketData.hasIntradayChart("NESN.SW"))
  }

  @Test("Exchange suffixes are read from the end of the symbol")
  func suffixes() {
    #expect(MarketData.exchangeSuffix(of: "EUNL.DE") == "DE")
    #expect(MarketData.exchangeSuffix(of: "7203.T") == "T")
    #expect(MarketData.exchangeSuffix(of: "AAPL") == nil)
  }

  @Test("Crypto and index levels aren't on the plan")
  func unsupported() {
    #expect(!MarketData.isSupported("BTC-USD"))
    #expect(!MarketData.isSupported("^GSPC"))
    #expect(!MarketData.isSupported("EURUSD=X"))
    #expect(MarketData.isSupported("VWCE.DE"))
  }

  @Test("Indexes saved by older versions follow their ETFs")
  func indexETFs() {
    #expect(MarketData.trackingETF(for: "^GSPC") == "SPY")
    #expect(MarketData.trackingETF(for: "^IXIC") == "QQQ")
    #expect(MarketData.trackingETF(for: "^DJI") == "DIA")
    #expect(MarketData.trackingETF(for: "VT") == "VT")
    #expect(Benchmark.symbol == "SPY")
  }

  @Test("A saved index or crypto benchmark moves to a supported one")
  func benchmarkMigration() {
    let defaults = UserDefaults.standard
    defaults.set("^GSPC", forKey: BenchmarkChoice.symbolKey)
    BenchmarkChoice.migrateToSupportedSymbol()
    #expect(defaults.string(forKey: BenchmarkChoice.symbolKey) == "SPY")
    defaults.set("BTC-USD", forKey: BenchmarkChoice.symbolKey)
    BenchmarkChoice.migrateToSupportedSymbol()
    #expect(defaults.string(forKey: BenchmarkChoice.symbolKey) == "SPY")
    defaults.set("VT", forKey: BenchmarkChoice.symbolKey)
    BenchmarkChoice.migrateToSupportedSymbol()
    #expect(defaults.string(forKey: BenchmarkChoice.symbolKey) == "VT")
    defaults.removeObject(forKey: BenchmarkChoice.symbolKey)
  }
}
