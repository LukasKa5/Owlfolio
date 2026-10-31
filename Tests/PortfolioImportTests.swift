import Testing
@testable import Dipwise

@Suite("Portfolio import")
struct PortfolioImportTests {
  @Test("A plain positions file")
  func positions() throws {
    let found = try PortfolioImport.parse("Symbol,Shares,Average cost\nAAPL,10,150.50\nMSFT,2.5,300\n")
    #expect(found.map(\.rawSymbol) == ["AAPL", "MSFT"])
    #expect(found[0].shares == 10)
    #expect(found[0].averageCost == 150.5)
    #expect(found[1].shares == 2.5)
  }

  @Test("A title above the real header is skipped")
  func titleAboveHeader() throws {
    let found = try PortfolioImport.parse("My broker export\n\nSymbol,Quantity\nNVDA,3\n")
    #expect(found.first?.rawSymbol == "NVDA")
    #expect(found.first?.shares == 3)
  }

  @Test("A byte-order mark doesn't hide the first column")
  func byteOrderMark() throws {
    let found = try PortfolioImport.parse("\u{FEFF}Symbol,Shares\nAAPL,1\n")
    #expect(found.first?.rawSymbol == "AAPL")
  }

  @Test("An empty file says so")
  func empty() {
    #expect(throws: PortfolioImport.ImportError.self) { try PortfolioImport.parse("") }
  }

  @Test("A file with no usable columns says so")
  func noColumns() {
    #expect(throws: PortfolioImport.ImportError.self) { try PortfolioImport.parse("Name,City\nAnna,Paris\n") }
  }
}
