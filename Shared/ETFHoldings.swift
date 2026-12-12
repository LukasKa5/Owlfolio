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
    // Development only: the S&P 500's 70 biggest companies with their usual weights, so the comparison and the
    // contents list behave like the real thing (the server returns every holding, thousands for a world fund).
    let usLarge: [Company] = [
                              ("Apple Inc", 0.07),
                              ("NVIDIA Corp", 0.07),
                              ("Microsoft Corp", 0.065),
                              ("Amazon.com Inc", 0.039),
                              ("Meta Platforms Inc", 0.028),
                              ("Broadcom Inc", 0.024),
                              ("Alphabet Inc Class A", 0.021),
                              ("Tesla Inc", 0.018),
                              ("Berkshire Hathaway Inc", 0.016),
                              ("Alphabet Inc Class C", 0.017),
                              ("JPMorgan Chase & Co", 0.014),
                              ("Eli Lilly and Co", 0.013),
                              ("Visa Inc", 0.011),
                              ("Exxon Mobil Corp", 0.009),
                              ("UnitedHealth Group Inc", 0.009),
                              ("Mastercard Inc", 0.009),
                              ("Netflix Inc", 0.008),
                              ("Costco Wholesale Corp", 0.008),
                              ("Walmart Inc", 0.008),
                              ("Procter & Gamble Co", 0.007),
                              ("Johnson & Johnson", 0.007),
                              ("Home Depot Inc", 0.007),
                              ("Oracle Corp", 0.007),
                              ("AbbVie Inc", 0.006),
                              ("Bank of America Corp", 0.006),
                              ("Salesforce Inc", 0.005),
                              ("Coca-Cola Co", 0.005),
                              ("Chevron Corp", 0.005),
                              ("Advanced Micro Devices Inc", 0.005),
                              ("Merck & Co Inc", 0.005),
                              ("Cisco Systems Inc", 0.005),
                              ("Wells Fargo & Co", 0.005),
                              ("PepsiCo Inc", 0.004),
                              ("Accenture PLC", 0.004),
                              ("Thermo Fisher Scientific Inc", 0.004),
                              ("Linde PLC", 0.004),
                              ("McDonald's Corp", 0.004),
                              ("Adobe Inc", 0.004),
                              ("International Business Machines Corp", 0.004),
                              ("Abbott Laboratories", 0.004),
                              ("Palantir Technologies Inc", 0.004),
                              ("General Electric Co", 0.004),
                              ("Philip Morris International Inc", 0.004),
                              ("Intuitive Surgical Inc", 0.004),
                              ("Caterpillar Inc", 0.003),
                              ("Qualcomm Inc", 0.003),
                              ("Texas Instruments Inc", 0.003),
                              ("ServiceNow Inc", 0.003),
                              ("Goldman Sachs Group Inc", 0.003),
                              ("Verizon Communications Inc", 0.003),
                              ("Walt Disney Co", 0.003),
                              ("Intuit Inc", 0.003),
                              ("American Express Co", 0.003),
                              ("Amgen Inc", 0.003),
                              ("Booking Holdings Inc", 0.003),
                              ("Morgan Stanley", 0.003),
                              ("Uber Technologies Inc", 0.003),
                              ("S&P Global Inc", 0.003),
                              ("Pfizer Inc", 0.003),
                              ("AT&T Inc", 0.003),
                              ("Lowe's Companies Inc", 0.002),
                              ("Applied Materials Inc", 0.002),
                              ("Union Pacific Corp", 0.002),
                              ("Honeywell International Inc", 0.002),
                              ("BlackRock Inc", 0.002),
                              ("Nike Inc", 0.002),
                              ("Starbucks Corp", 0.002),
                              ("Lockheed Martin Corp", 0.002),
                              ("Micron Technology Inc", 0.002),
                              ("Intel Corp", 0.002)
    ].map { Company(name: $0.0, isin: nil, weight: $0.1) }
    let world: [Company] = usLarge.map { Company(name: $0.name, isin: nil, weight: $0.weight * 0.68) }
      + [("Taiwan Semiconductor Manufacturing", 0.011), ("ASML Holding NV", 0.006), ("Nestle SA", 0.004), ("SAP SE", 0.004),
         ("Novo Nordisk A/S", 0.004), ("Toyota Motor Corp", 0.004), ("Samsung Electronics Co Ltd", 0.004), ("Tencent Holdings Ltd", 0.004),
         ("Roche Holding AG", 0.003), ("AstraZeneca PLC", 0.003), ("Shell PLC", 0.003), ("Novartis AG", 0.003), ("LVMH", 0.003),
         ("HSBC Holdings PLC", 0.003), ("Sony Group Corp", 0.003), ("Siemens AG", 0.002), ("Royal Bank of Canada", 0.002),
         ("Alibaba Group Holding Ltd", 0.002), ("Commonwealth Bank of Australia", 0.002), ("Unilever PLC", 0.002),
         ("Mitsubishi UFJ Financial Group", 0.002), ("Allianz SE", 0.002), ("Schneider Electric SE", 0.002), ("Reliance Industries Ltd", 0.002),
         ("Shopify Inc", 0.002), ("TotalEnergies SE", 0.002), ("Hitachi Ltd", 0.002), ("Deutsche Telekom AG", 0.002), ("Airbus SE", 0.002),
         ("Infosys Ltd", 0.001)].map { Company(name: $0.0, isin: nil, weight: $0.1) }
    let us = [Country(code: "US", weight: 0.99)]
    let worldCountries = [("US", 0.64), ("JP", 0.055), ("GB", 0.034), ("CN", 0.03), ("CA", 0.028), ("FR", 0.024), ("TW", 0.022),
                          ("DE", 0.021), ("CH", 0.02), ("IN", 0.02)].map { Country(code: $0.0, weight: $0.1) }
    switch symbol.uppercased() {
    case "VOO", "IVV", "SPY", "SXR8.DE", "CSPX.L", "VUSA.DE", "VUAA.DE":
      return ETFHoldings(symbol: symbol, basedOn: symbol.contains(".") ? "IVV" : nil, asOf: nil, holdings: usLarge, countries: us)
    case "QQQ", "EQQQ.DE", "CNDX.L", "SXRV.DE":
      // The Nasdaq-100's holdings with their usual weights: tech heavy, and many names the S&P 500's top 70 don't have.
      let nasdaq100: [Company] = [
        ("NVIDIA Corp", 0.093),
        ("Microsoft Corp", 0.084),
        ("Apple Inc", 0.077),
        ("Amazon.com Inc", 0.055),
        ("Broadcom Inc", 0.05),
        ("Meta Platforms Inc", 0.036),
        ("Alphabet Inc Class A", 0.03),
        ("Alphabet Inc Class C", 0.028),
        ("Tesla Inc", 0.027),
        ("Netflix Inc", 0.026),
        ("Costco Wholesale Corp", 0.024),
        ("Palantir Technologies Inc", 0.021),
        ("T-Mobile US Inc", 0.017),
        ("Cisco Systems Inc", 0.016),
        ("Advanced Micro Devices Inc", 0.016),
        ("Linde PLC", 0.013),
        ("PepsiCo Inc", 0.012),
        ("Intuit Inc", 0.012),
        ("Intuitive Surgical Inc", 0.012),
        ("Adobe Inc", 0.011),
        ("Texas Instruments Inc", 0.011),
        ("QUALCOMM Inc", 0.011),
        ("Booking Holdings Inc", 0.011),
        ("Amgen Inc", 0.01),
        ("Applied Materials Inc", 0.01),
        ("Honeywell International Inc", 0.009),
        ("AppLovin Corp", 0.009),
        ("PDD Holdings Inc", 0.009),
        ("Micron Technology Inc", 0.009),
        ("Lam Research Corp", 0.009),
        ("Automatic Data Processing Inc", 0.008),
        ("Gilead Sciences Inc", 0.008),
        ("Palo Alto Networks Inc", 0.008),
        ("KLA Corp", 0.008),
        ("Comcast Corp", 0.008),
        ("Starbucks Corp", 0.007),
        ("Vertex Pharmaceuticals Inc", 0.007),
        ("Analog Devices Inc", 0.007),
        ("MercadoLibre Inc", 0.007),
        ("CrowdStrike Holdings Inc", 0.007),
        ("Intel Corp", 0.006),
        ("MicroStrategy Inc", 0.006),
        ("Constellation Energy Corp", 0.006),
        ("Cintas Corp", 0.006),
        ("O'Reilly Automotive Inc", 0.006),
        ("DoorDash Inc", 0.006),
        ("Synopsys Inc", 0.005),
        ("Mondelez International Inc", 0.005),
        ("Cadence Design Systems Inc", 0.005),
        ("Airbnb Inc", 0.005),
        ("Marriott International Inc", 0.005),
        ("Fortinet Inc", 0.005),
        ("Regeneron Pharmaceuticals Inc", 0.005),
        ("ASML Holding NV", 0.005),
        ("PayPal Holdings Inc", 0.005),
        ("Autodesk Inc", 0.004),
        ("Workday Inc", 0.004),
        ("CSX Corp", 0.004),
        ("Axon Enterprise Inc", 0.004),
        ("Roper Technologies Inc", 0.004),
        ("Monster Beverage Corp", 0.004),
        ("Charter Communications Inc", 0.004),
        ("NXP Semiconductors NV", 0.004),
        ("PACCAR Inc", 0.004),
        ("American Electric Power Co Inc", 0.004),
        ("Fastenal Co", 0.004),
        ("Paychex Inc", 0.004),
        ("Ross Stores Inc", 0.003),
        ("Keurig Dr Pepper Inc", 0.003),
        ("Take-Two Interactive Software Inc", 0.003),
        ("Copart Inc", 0.003),
        ("Electronic Arts Inc", 0.003),
        ("Baker Hughes Co", 0.003),
        ("Verisk Analytics Inc", 0.003),
        ("Xcel Energy Inc", 0.003),
        ("Diamondback Energy Inc", 0.003),
        ("Cognizant Technology Solutions Corp", 0.003),
        ("Exelon Corp", 0.003),
        ("Old Dominion Freight Line Inc", 0.003),
        ("Coca-Cola Europacific Partners PLC", 0.003),
        ("Kraft Heinz Co", 0.003),
        ("AstraZeneca PLC", 0.003),
        ("GE HealthCare Technologies Inc", 0.002),
        ("Microchip Technology Inc", 0.002),
        ("IDEXX Laboratories Inc", 0.002),
        ("Atlassian Corp", 0.002),
        ("lululemon athletica Inc", 0.002),
        ("Zscaler Inc", 0.002),
        ("Datadog Inc", 0.002),
        ("CoStar Group Inc", 0.002),
        ("ANSYS Inc", 0.002),
        ("The Trade Desk Inc", 0.002),
        ("Warner Bros Discovery Inc", 0.002),
        ("GlobalFoundries Inc", 0.002),
        ("ON Semiconductor Corp", 0.002),
        ("CDW Corp", 0.002),
        ("Biogen Inc", 0.002),
        ("DexCom Inc", 0.002),
        ("MongoDB Inc", 0.001),
        ("Arm Holdings PLC", 0.001)
      ].map { Company(name: $0.0, isin: nil, weight: $0.1) }
      return ETFHoldings(symbol: symbol, basedOn: symbol.contains(".") ? "QQQ" : nil, asOf: nil, holdings: nasdaq100, countries: us)
    case "VT", "URTH", "ACWI", "EUNL.DE", "IWDA.AS", "VWCE.DE", "VWRL.AS", "SWDA.L":
      return ETFHoldings(symbol: symbol, basedOn: symbol.contains(".") ? (symbol.hasPrefix("VW") ? "VT" : "URTH") : nil, asOf: nil,
                         holdings: world, countries: worldCountries)
    default:
      return nil
    }
  }
}
