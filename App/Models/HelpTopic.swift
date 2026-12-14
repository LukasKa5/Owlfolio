import Foundation

/// Plain-language explanations behind the "?" buttons.
enum HelpTopic: Identifiable, Hashable {
  case zones
  case crowdZone
  case medianAverage
  case odds
  case conviction
  case planHealth
  case signals
  case trackRecord
  case streak
  case buyingPower
  case dividends
  case yieldOnCost
  case moneyWeighted
  case allocation
  case risk
  case radar
  case dipBacktest
  case flock
  case category(AlertCategory)
  case alert(AlertKind)

  var id: String {
    switch self {
    case .category(let category): "category-\(category.rawValue)"
    case .alert(let kind): "alert-\(kind.rawValue)"
    default: String(describing: self)
    }
  }

  var title: String {
    switch self {
    case .zones: String(localized: "Buy and sell zones")
    case .crowdZone: String(localized: "The crowd zone")
    case .medianAverage: String(localized: "Median vs. average")
    case .odds: String(localized: "Alert odds")
    case .conviction: String(localized: "Crowd conviction")
    case .planHealth: String(localized: "Plan health")
    case .signals: String(localized: "Signals right now")
    case .trackRecord: String(localized: "Track record")
    case .streak: String(localized: "Streaks and XP")
    case .buyingPower: String(localized: "Buying power")
    case .dividends: String(localized: "Dividend income")
    case .yieldOnCost: String(localized: "Yield on cost")
    case .moneyWeighted: String(localized: "Money-weighted return")
    case .allocation: String(localized: "Allocation")
    case .risk: String(localized: "Portfolio risk")
    case .radar: String(localized: "Crowd Picks")
    case .dipBacktest: String(localized: "If you'd bought every dip")
    case .flock: String(localized: "The flock")
    case .category(let category): category.title
    case .alert(let kind): kind.title
    }
  }

  var systemImage: String {
    switch self {
    case .zones: "arrow.up.and.down"
    case .crowdZone, .conviction, .radar, .flock: "person.3.fill"
    case .dipBacktest: "arrow.down.to.line"
    case .medianAverage: "equal.circle"
    case .odds: "dice.fill"
    case .planHealth: "heart.text.square.fill"
    case .risk: "waveform.path.ecg"
    case .signals: "dot.radiowaves.left.and.right"
    case .trackRecord: "checkmark.seal.fill"
    case .streak: "flame.fill"
    case .buyingPower: "banknote.fill"
    case .dividends, .yieldOnCost: "leaf.fill"
    case .moneyWeighted: "clock.arrow.circlepath"
    case .allocation: "chart.pie.fill"
    case .category: "sparkles"
    case .alert(let kind): kind.systemImage
    }
  }

  var body: String {
    switch self {
    case .dipBacktest:
      String(localized: "Dippy replays the past year with one habit: each time the stock closes your dip size below its high, buy the same amount. The dots are those buys, the dashed line their average price. Then the same money is compared with buying every month and with buying it all a year ago. It's the past, not a promise.")
    case .zones:
      String(localized: "A buy zone (green) is the price range where you'd happily buy more. A sell zone (red) is where you'd take profit. Zones work better than single prices because nobody catches the exact bottom or top. Each stock has one buy zone and one sell zone, and you can add smart alerts on top.")
    case .crowdZone:
      String(localized: "The orange crowd zone is where most Owlfolio investors placed their own alerts on this stock. It's the middle half of everyone's targets, so it ignores extreme guesses. Prices often react around levels many people are watching.")
    case .medianAverage:
      String(localized: "The median is the middle target: half of investors chose a higher price, half a lower one. The average adds every target and divides by the count, so a few extreme guesses can pull it up or down. When the two are close, the crowd agrees. When they're far apart, a few investors have very different views.")
    case .odds:
      String(localized: "Odds estimate how likely an alert is to fire within 30 or 90 days. Dippy looks at how much this stock has moved day to day over the past year and asks: how often would a move this big happen? They're estimates from past behavior, not predictions.")
    case .conviction:
      String(localized: "Crowd conviction is a 0–100 score combining three things: how many alerts are buy-side, whether interest is growing this week, and how many alerts sit close to today's price. High means the crowd is eager to buy; low means it's leaning toward selling.")
    case .risk:
      String(localized: "Volatility is how much your portfolio swings in a typical year. Biggest fall is the deepest drop from a high over the past year. Beta compares your swings with the market's: 1.0 moves with it, 1.5 moves half again as much. The crash estimate multiplies a 20% market drop by your beta. All of it is based on your current positions over the past year, not a prediction.")
    case .planHealth:
      String(localized: "Plan health checks whether each of your stocks has a buy zone, a sell zone, and some protection like a stop loss or trailing stop. A score near 100 means you know what you'll do in any market.")
    case .signals:
      String(localized: "Signals are what the technical indicators say about your stocks today, even if you haven't set an alert. For example, an RSI below 30 often means a stock has been sold heavily. Tap a signal to turn it into an alert.")
    case .trackRecord:
      String(localized: "When an alert fires, Dippy remembers the price. Later, it compares that price with today's, so you can see whether your buy alerts led to gains and whether your sell alerts saved you from drops.")
    case .streak:
      String(localized: "Do the one-minute Daily Brief once a day to keep your streak alive, weekends included. Miss a day and it starts again from 0. Achievements earn outfits for Dippy.")
    case .buyingPower:
      String(localized: "Buying power compares the cash you keep ready with the budgets on your buy zones. If your zones need more than you have, you'll know before the dip arrives.")
    case .dividends:
      String(localized: "Expected income is based on what each stock paid over the last twelve months, times your shares. Yield on cost compares that income with what you originally paid.")
    case .yieldOnCost:
      String(localized: "Yield on cost is a year of dividends divided by what you paid for your shares, not by what they're worth today. Buy a stock that pays $3 a year at $100 and your yield on cost is 3%. If the price doubles and the dividend grows to $4, the stock's yield is only 2%, but you earn 4% on your money.")
    case .moneyWeighted:
      String(localized: "Money-weighted return is how your own money did, with your timing counted: when you added money, how much, and when you sold. Money that went in just before a rise counts for more than money that sat in a fall. It's the rate a savings account would have needed to pay to end up where you are, per year once your first transaction is a year old. Only stocks with dated transactions are included. Banks and brokers also call it IRR, XIRR or IZF.")
    case .allocation:
      String(localized: "Allocation shows how your money is spread across stocks, asset types, and countries, with your ETFs opened up country by country. If one position is a large share of the total, a bad day for it is a bad day for you.")
    case .flock:
      String(localized: "The flock is every Owlfolio investor. When someone sets an alert, its price level is shared anonymously (never names, holdings, or notes). Dippy combines thousands of them to show where the crowd plans to buy (green) and sell (red), how strong its conviction is, and how past dip-buys worked out. Vote each week to add your view.")
    case .radar:
      String(localized: "Crowd Picks lists popular stocks that are trading inside, or just above, the range where most Owlfolio investors plan to buy.")
    case .category(let category):
      switch category {
      case .zones: String(localized: "Your buy and sell plan for a stock.")
      case .moves: String(localized: "Alerts for unusual price moves: sharp drops, big daily swings, opening gaps, and fresh 52-week highs or lows.")
      case .trend: String(localized: "Alerts based on moving averages, which smooth out daily noise to show the bigger trend. Crossovers often mark a change in direction.")
      case .momentum: String(localized: "Alerts based on momentum indicators like RSI, MACD, and Bollinger Bands, which help spot when a move may be overdone.")
      case .position: String(localized: "Alerts based on what you paid: protect yourself with a stop loss, lock in gains with a profit target, or know when you're back to even.")
      case .income: String(localized: "Alerts about dividends, so you know when a payout is coming.")
      case .crowd: String(localized: "Alerts built on what other Owlfolio investors do: when a stock reaches the crowd's buy zone, when the flock starts buying it, or when a top investor adds it.")
      }
    case .alert(let kind):
      kind.explanation + "\n\n" + kind.howItWorks
    }
  }

  /// The alerts a category covers, each explained in the help sheet.
  var alertKinds: [AlertKind] {
    guard case .category(let category) = self, category != .zones else { return [] }
    return AlertKind.allCases.filter { $0.category == category }
  }

  var example: String? {
    switch self {
    case .zones: String(localized: "NVDA is $182. Buy zone $165–175, sell zone $210–225.")
    case .dipBacktest: String(localized: "A 10% dip size, after a high of $100: buy at $90. If it slides to $81, buy again. If it first climbs to $110, the next buy waits for $99.")
    case .medianAverage: String(localized: "Targets $90, $95, $96, $98, $150: median $96, average $106.")
    case .moneyWeighted: String(localized: "You buy $1,000 of a stock, it rises 50%, then you add $10,000 just before it falls 10%. The stock is up 35%, but you've lost money: the money-weighted return is negative.")
    case .risk: String(localized: "A beta of 1.4 means that on a day the S&P 500 falls 2%, your portfolio has tended to fall about 2.8%.")
    case .odds: String(localized: "A stock that often moves 3% a day is far more likely to drop 10% within a month than one that moves 1%.")
    case .alert(.rsiOversold): String(localized: "RSI ranges from 0 to 100. Below 30 is usually called oversold.")
    case .alert(.goldenCross): String(localized: "When the 50-day average rises above the 200-day, many investors see a new uptrend.")
    case .alert(.trailingStop): String(localized: "Set 8% while a stock is $100. It rises to $150, so the stop moves up to $138.")
    case .alert(.bollingerLow): String(localized: "Price usually stays inside its bands. A touch of the lower band often comes before a bounce.")
    default: nil
    }
  }
}
