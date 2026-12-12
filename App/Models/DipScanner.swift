import Foundation

/// The Dip Scanner: which of the stocks and ETFs people follow most just got cheaper, three ways. Worked out from the
/// same prices as Today's Market, so it costs nothing extra to load.
enum DipScanner {
  enum Filter: String, CaseIterable, Identifiable {
    /// Furthest below the 52-week high, from 10% down.
    case fromHigh
    /// Within 5% of the 52-week low: as cheap as it's been all year.
    case nearLow
    /// RSI under 30: sold hard and fast.
    case oversold

    var id: Self { self }

    var title: String {
      switch self {
      case .fromHigh: String(localized: "From High")
      case .nearLow: String(localized: "Near Low")
      case .oversold: String(localized: "Oversold")
      }
    }

    var subtitle: String {
      switch self {
      case .fromHigh: String(localized: "10% or more below their 52-week high")
      case .nearLow: String(localized: "Within 5% of their lowest price this year")
      case .oversold: String(localized: "RSI under 30: sold hard and fast")
      }
    }
  }

  struct Dip: Identifiable {
    var quote: Quote
    var today: Double
    var fromHigh: Double
    var rsi: Double?
    var aboveLow: Double = 0
    var id: String { quote.symbol }

    /// The short reason it's on the list, in the scanner's chip.
    func label(for filter: Filter) -> String {
      let percent = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(1)).sign(strategy: .always())
      switch filter {
      // Just the number, always one size: what it measures is said once, above the list.
      case .nearLow: return aboveLow.formatted(percent)
      case .fromHigh: return fromHigh.formatted(percent)
      case .oversold: return String(localized: "RSI \(Int((rsi ?? 0).rounded()))")
      }
    }
  }

  static func dips(in quotes: [Quote], filter: Filter) -> [Dip] {
    let all = quotes.filter { $0.price > 0 }.map { quote in
      Dip(quote: quote, today: quote.change, fromHigh: quote.high52 > 0 ? quote.price / quote.high52 - 1 : 0, rsi: quote.rsi(),
          aboveLow: quote.low52 > 0 ? quote.price / quote.low52 - 1 : 1)
    }
    switch filter {
    case .nearLow: return all.filter { $0.aboveLow <= 0.05 }.sorted { $0.aboveLow < $1.aboveLow }
    case .fromHigh: return all.filter { $0.fromHigh <= -0.10 }.sorted { $0.fromHigh < $1.fromHigh }
    case .oversold: return all.filter { ($0.rsi ?? 100) < 30 }.sorted { ($0.rsi ?? 0) < ($1.rsi ?? 0) }
    }
  }
}
