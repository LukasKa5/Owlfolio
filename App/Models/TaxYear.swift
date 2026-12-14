import Foundation

/// One calendar year of investment income the way the German tax office sees it, worked out from the person's own
/// transactions and dividends: gains on shares and on funds kept apart (share losses only offset share gains), equity
/// ETFs counted at 70% (the 30% partial exemption), the saver's allowance (€1,000, or €2,000 filed jointly) used so far,
/// and the tax likely due on the rest at 25% plus solidarity surcharge. An estimate to plan with, not tax advice.
struct TaxYear {
  var year: Int
  /// Realized gains and losses on single stocks, in the base currency.
  var shareGains: Double
  /// Realized gains and losses on ETFs and funds, before the partial exemption.
  var fundGains: Double
  /// Dividends received this year, before tax.
  var dividends: Double
  var allowance: Double

  static let taxRate = 0.26375
  static let fundExemption = 0.30

  /// What counts toward the allowance: share losses can't go below zero against other income, funds count at 70%.
  var taxable: Double {
    max(0, shareGains) + fundGains * (1 - Self.fundExemption) + dividends
  }
  var allowanceUsed: Double { min(max(0, taxable), allowance) }
  var allowanceLeft: Double { max(0, allowance - allowanceUsed) }
  /// Share losses that can't be used this year and carry forward to offset future share gains.
  var shareLossCarried: Double { min(0, shareGains) }
  var estimatedTax: Double { max(0, taxable - allowance) * Self.taxRate }

  /// Sells and dividends in `year`, converted to the base currency. Positions without transactions have no sells, so
  /// they add only their dividends.
  static func make(year: Int, holdings: [Holding], quotes: [String: Quote], allowance: Double,
                   convert: (Double, String) -> Double?) -> TaxYear {
    var shares = 0.0
    var funds = 0.0
    var dividends = 0.0
    let calendar = Calendar.current
    for holding in holdings {
      let quote = quotes[holding.symbol]
      let currency = quote?.currency ?? "USD"
      let isFund = quote?.assetType.uppercased() == "ETF" || quote?.assetType.uppercased() == "MUTUALFUND"
      let purchases = holding.purchases
      if let gain = Holding.Ledger(purchases).realizedByYear[year], let converted = convert(gain, currency) {
        if isFund { funds += converted } else { shares += converted }
      }
      guard let quote else { continue }
      for payment in quote.dividends where calendar.component(.year, from: payment.date) == year && payment.date <= .now {
        let owned = purchases.isEmpty ? holding.shares : Holding.Ledger.shares(in: purchases, through: payment.date)
        if owned > 0, let converted = convert(payment.amount * owned, currency) { dividends += converted }
      }
    }
    return TaxYear(year: year, shareGains: shares, fundGains: funds, dividends: dividends, allowance: allowance)
  }

  /// Years with any realized gain or loss, newest first, for the history under the current year.
  static func years(in holdings: [Holding]) -> [Int] {
    Set(holdings.flatMap { Holding.Ledger($0.purchases).realizedByYear.keys }).sorted(by: >)
  }
}
