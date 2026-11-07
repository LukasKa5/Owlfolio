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
  private static func country(of symbol: String) -> String {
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
