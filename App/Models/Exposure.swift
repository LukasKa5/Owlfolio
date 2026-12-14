import Foundation

/// What a portfolio really owns once its ETFs are opened up: the companies and countries behind every position,
/// weighted by how much of the money is in each. "Apple is 9% of your money: 4% directly, 5% through your ETFs."
struct Exposure {
  struct Company: Identifiable, Hashable {
    var name: String
    var direct: Double
    var throughFunds: Double
    var total: Double { direct + throughFunds }
    var id: String { name }
  }

  struct Country: Identifiable, Hashable {
    var code: String
    var weight: Double
    var id: String { code }
    var name: String { Locale.current.localizedString(forRegionCode: code) ?? code }
  }

  var companies: [Company]
  var countries: [Country]
  /// ETFs read through a US twin, like "EUNL.DE" → "URTH".
  var twins: [(symbol: String, basedOn: String)]
  /// The share of the money the look-through could open up.
  var coverage: Double

  static func make(positions: [(symbol: String, name: String, weight: Double, isETF: Bool)], holdings: [String: ETFHoldings]) -> Exposure? {
    var companies: [String: Company] = [:]
    var countries: [String: Double] = [:]
    var twins: [(String, String)] = []
    var covered = 0.0
    for position in positions where position.weight > 0 {
      if position.isETF, let fund = holdings[position.symbol] {
        covered += position.weight
        if let twin = fund.basedOn { twins.append((position.symbol, twin)) }
        for company in fund.holdings {
          let key = normalized(company.name)
          var entry = companies[key] ?? Company(name: display(company.name), direct: 0, throughFunds: 0)
          entry.throughFunds += position.weight * company.weight
          companies[key] = entry
        }
        for country in fund.countries { countries[country.code, default: 0] += position.weight * country.weight }
      } else if !position.isETF {
        covered += position.weight
        let key = normalized(position.name)
        var entry = companies[key] ?? Company(name: display(position.name), direct: 0, throughFunds: 0)
        entry.direct += position.weight
        companies[key] = entry
        countries[country(of: position.symbol), default: 0] += position.weight
      }
    }
    guard holdings.values.contains(where: { !$0.holdings.isEmpty }) else { return nil }
    return Exposure(
      companies: companies.values.sorted { $0.total > $1.total },
      countries: countries.map { Country(code: $0.key, weight: $0.value) }.sorted { $0.weight > $1.weight },
      twins: twins,
      coverage: covered
    )
  }

  /// The portfolio by country, as shares of the money: stocks count for the country they trade in, and ETFs whose
  /// holdings are known are spread across their countries. ETFs not yet opened up count as "" (shown as Other).
  static func countryShares(positions: [(symbol: String, weight: Double, isETF: Bool)], holdings: [String: ETFHoldings]) -> [(code: String, share: Double)] {
    var shares: [String: Double] = [:]
    for position in positions where position.weight > 0 && position.weight.isFinite {
      if position.isETF {
        let countries = holdings[position.symbol]?.countries.filter { $0.weight > 0 } ?? []
        let known = countries.reduce(0) { $0 + $1.weight }
        if known > 0 {
          // Filings rarely add up to exactly 100%; spread the whole position over what they list.
          for country in countries { shares[country.code, default: 0] += position.weight * country.weight / known }
        } else {
          shares["", default: 0] += position.weight
        }
      } else {
        shares[country(of: position.symbol), default: 0] += position.weight
      }
    }
    return shares.map { ($0.key, $0.value) }.sorted { $0.share > $1.share }
  }

  /// Where a fund's money is when its filing isn't available: read from the index it tracks, as its name says, so a
  /// portfolio by country shows real countries instead of "Other". Rough, standard index weights.
  static func inferredCountries(name: String, symbol: String) -> [ETFHoldings.Country] {
    let text = (name + " " + symbol).uppercased()
    func list(_ pairs: [(String, Double)]) -> [ETFHoldings.Country] { pairs.map { ETFHoldings.Country(code: $0.0, weight: $0.1) } }
    let world = list([("US", 0.70), ("JP", 0.055), ("GB", 0.036), ("CA", 0.03), ("FR", 0.027), ("CH", 0.024), ("DE", 0.022), ("AU", 0.018), ("NL", 0.012), ("DK", 0.008)])
    let allWorld = list([("US", 0.62), ("JP", 0.05), ("CN", 0.03), ("GB", 0.032), ("CA", 0.027), ("FR", 0.024), ("TW", 0.02), ("IN", 0.02), ("CH", 0.021), ("DE", 0.02)])
    let europe = list([("GB", 0.23), ("FR", 0.17), ("CH", 0.15), ("DE", 0.14), ("NL", 0.08), ("DK", 0.05), ("ES", 0.045), ("IT", 0.045), ("SE", 0.05)])
    let emerging = list([("CN", 0.27), ("IN", 0.19), ("TW", 0.19), ("KR", 0.10), ("BR", 0.045), ("SA", 0.04), ("ZA", 0.03), ("MX", 0.02)])
    if text.contains("ALL-WORLD") || text.contains("ALL WORLD") || text.contains("ACWI") || text.contains("TOTAL WORLD") { return allWorld }
    if text.contains("EMERGING") || text.contains(" EM ") || text.contains("EIMI") { return emerging }
    if text.contains("WORLD") || text.contains("MSCI W") { return world }
    if text.contains("EURO") || text.contains("STOXX") || text.contains("EUROPE") { return europe }
    if text.contains("DAX") || text.contains("GERMANY") { return list([("DE", 1)]) }
    if text.contains("S&P") || text.contains("NASDAQ") || text.contains("US ") || text.contains("DOW") || text.contains("TOTAL STOCK") { return list([("US", 1)]) }
    if text.contains("JAPAN") || text.contains("NIKKEI") || text.contains("TOPIX") { return list([("JP", 1)]) }
    if text.contains("CHINA") { return list([("CN", 1)]) }
    if text.contains("INDIA") { return list([("IN", 1)]) }
    // Nothing to go on: where it's listed, which beats "Other".
    return list([(country(of: symbol), 1)])
  }

  /// "APPLE INC" and "Apple Inc." are the same company.
  static func normalized(_ name: String) -> String {
    var words = name.uppercased()
      .replacingOccurrences(of: "[^A-Z0-9 ]", with: " ", options: .regularExpression)
      .split(separator: " ").map(String.init)
    let suffixes: Set<String> = ["INC", "CORP", "CORPORATION", "CO", "LTD", "PLC", "SE", "AG", "NV", "SA", "THE", "CLASS", "A", "B", "C", "COM", "HOLDING", "HOLDINGS", "GROUP"]
    while let last = words.last, suffixes.contains(last), words.count > 1 { words.removeLast() }
    return words.joined(separator: " ")
  }

  /// Fund filings write names in capitals; people don't.
  private static func display(_ name: String) -> String {
    name == name.uppercased() ? name.capitalized : name
  }

  /// Where a directly held stock trades, as the country it counts for.
  static func country(of symbol: String) -> String {
    // Where the company is based, from its profile, when known: a US listing of a Taiwanese company counts for Taiwan.
    if let code = StockProfiles.profile(for: symbol)?.country, code.count == 2 {
      return code.uppercased()
    }
    return listingCountry(of: symbol)
  }

  /// The country of the exchange a stock trades on.
  static func listingCountry(of symbol: String) -> String {
    switch MarketData.exchangeSuffix(of: symbol) {
    case nil: "US"
    case "DE", "F": "DE"
    case "L", "IR": "GB"
    case "AS": "NL"
    case "PA": "FR"
    case "BR": "BE"
    case "MI": "IT"
    case "MC": "ES"
    case "SW": "CH"
    case "VI": "AT"
    case "ST": "SE"
    case "CO": "DK"
    case "HE": "FI"
    case "OL": "NO"
    case "LS": "PT"
    case "T": "JP"
    case "HK": "HK"
    case "KS": "KR"
    case "AX": "AU"
    case "TO", "V": "CA"
    case "SI": "SG"
    case "NS", "BO": "IN"
    case "SA": "BR"
    case "MX": "MX"
    case let other?: other
    }
  }
}
