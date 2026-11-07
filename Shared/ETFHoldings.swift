import Foundation

/// What an ETF holds: its biggest companies and the countries its money is in, from US fund filings. European ETFs
/// are read through the US ETF that tracks the same index (`basedOn`).
struct ETFHoldings: Codable, Hashable {
  struct Company: Codable, Hashable {
    var name: String
    var isin: String?
    var weight: Double
  }

  struct Country: Codable, Hashable {
    var code: String
    var weight: Double
  }

  var symbol: String
  var basedOn: String?
  var asOf: String?
  var holdings: [Company]
  var countries: [Country]
}

extension QuoteService {
  /// The holdings of an ETF, from the proxy. Until it's set, builds that may use development data get a small sample
  /// for the best-known index ETFs, so the screen can be tried.
  func holdings(for symbol: String) async -> ETFHoldings? {
    if let proxy = MarketData.proxyURL {
      var components = URLComponents(url: proxy.appending(path: "etf"), resolvingAgainstBaseURL: false)!
      components.queryItems = [URLQueryItem(name: "symbol", value: symbol)]
      guard let (data, response) = try? await URLSession.shared.data(from: components.url!),
            (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
      return try? JSONDecoder().decode(ETFHoldings.self, from: data)
    }
    guard MarketData.allowsDevelopmentSource else { return nil }
    return ETFHoldings.sample(for: symbol)
  }
}

extension ETFHoldings {
  /// Approximate holdings for development only, never shown in App Store builds.
  static func sample(for symbol: String) -> ETFHoldings? {
    let usLarge: [Company] = [("Apple Inc", 0.07), ("NVIDIA Corp", 0.07), ("Microsoft Corp", 0.065), ("Amazon.com Inc", 0.039),
                              ("Meta Platforms Inc", 0.028), ("Broadcom Inc", 0.024), ("Alphabet Inc Class A", 0.021),
                              ("Tesla Inc", 0.018), ("Berkshire Hathaway Inc", 0.016), ("JPMorgan Chase & Co", 0.014)]
      .map { Company(name: $0.0, isin: nil, weight: $0.1) }
    let world: [Company] = usLarge.map { Company(name: $0.name, isin: nil, weight: $0.weight * 0.68) }
      + [Company(name: "Taiwan Semiconductor Manufacturing", isin: nil, weight: 0.011), Company(name: "ASML Holding NV", isin: nil, weight: 0.006),
         Company(name: "Nestle SA", isin: nil, weight: 0.004), Company(name: "SAP SE", isin: nil, weight: 0.004)]
    let us = [Country(code: "US", weight: 0.99)]
    let worldCountries = [("US", 0.64), ("JP", 0.055), ("GB", 0.034), ("CN", 0.03), ("CA", 0.028), ("FR", 0.024), ("TW", 0.022),
                          ("DE", 0.021), ("CH", 0.02), ("IN", 0.02)].map { Country(code: $0.0, weight: $0.1) }
    switch symbol.uppercased() {
    case "VOO", "IVV", "SPY", "SXR8.DE", "CSPX.L", "VUSA.DE", "VUAA.DE":
      return ETFHoldings(symbol: symbol, basedOn: symbol.contains(".") ? "IVV" : nil, asOf: nil, holdings: usLarge, countries: us)
    case "QQQ", "EQQQ.DE", "CNDX.L", "SXRV.DE":
      let tech = usLarge.prefix(8).map { Company(name: $0.name, isin: nil, weight: $0.weight * 1.6) }
      return ETFHoldings(symbol: symbol, basedOn: symbol.contains(".") ? "QQQ" : nil, asOf: nil, holdings: tech, countries: us)
    case "VT", "URTH", "ACWI", "EUNL.DE", "IWDA.AS", "VWCE.DE", "VWRL.AS", "SWDA.L":
      return ETFHoldings(symbol: symbol, basedOn: symbol.contains(".") ? (symbol.hasPrefix("VW") ? "VT" : "URTH") : nil, asOf: nil,
                         holdings: world, countries: worldCountries)
    default:
      return nil
    }
  }
}
