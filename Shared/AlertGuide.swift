import Foundation

/// The long explanation behind each alert's "?": how Dipwise checks it, when it fires, and how it tends to behave
/// in calm, rising and falling markets.
extension AlertKind {
  var howItWorks: String {
    switch self {
    case .buyZone: String(localized: "Owlfolio checks the price every few minutes while the market is open. The moment it trades inside your range, you're alerted once, with your plan. In a falling market a zone can be reached quickly and the price may keep falling, so set the range where you'd still be happy to own more.")
    case .sellZone: String(localized: "Fires once when the price trades inside your range. In strong rallies prices can run straight through a zone, so many people set a trailing stop as well to keep following the move.")
    case .priceBelow: String(localized: "Fires once when the price falls to your price or below. Simple and precise, best for a single level you've decided on in advance.")
    case .priceAbove: String(localized: "Fires once when the price rises to your price or above. Useful for a target you've set before emotions take over.")
    case .dropFromHigh: String(localized: "Compares today's price with the highest close of the last 52 weeks. In calm markets a 10–20% drop from the high is rare for big companies; in a sell-off many stocks reach it together, which is when patient buyers often step in.")
    case .weeklyDrop: String(localized: "Measures the move over the last five trading days. Short, sharp drops are often driven by news or panic and can partly reverse, but in a real downtrend they repeat.")
    case .losingStreak: String(localized: "Counts down-days in a row at the close. Streaks of five or more are unusual and often end with a bounce, but in a bear market they get longer.")
    case .beatsMarket: String(localized: "Compares the stock's return with the S&P 500 over the same weeks. Leaders in a rising market often keep leading; in a falling market, falling less than the index also counts.")
    case .lagsMarket: String(localized: "Fires when the stock trails the S&P 500 by your margin. Lagging while the market rises is often a sign of a company-specific problem worth a look.")
    case .yieldAbove: String(localized: "Divides the last 12 months of dividends by today's price. When the price falls, the yield rises, so this alert often fires in sell-offs, when income stocks are cheapest.")
    case .dailyMove: String(localized: "Compares today's price with yesterday's close. Big daily moves cluster: when the market is nervous you'll see more of them, so a wider threshold keeps it quiet.")
    case .gapMove: String(localized: "Compares the opening price with the previous close. Gaps usually follow earnings or news overnight; some fill during the day, others start a new trend.")
    case .newLow: String(localized: "Fires when the price is the lowest of the past year. New lows often come in groups during sell-offs; they're a moment to check whether your reason for owning still holds.")
    case .newHigh: String(localized: "Fires when the price is the highest of the past year. In bull markets strong stocks set new highs again and again, which is usually a good sign, not a sell signal.")
    case .reboundFromLow: String(localized: "Measures how far the price has climbed off its 52-week low. A bounce of 10% or more often means sellers are running out, but bear-market rallies can fade.")
    case .bollingerLow: String(localized: "Bollinger Bands draw a normal range two standard deviations around the 20-day average. Touching the lower band means an unusually weak day or week; in calm markets the price often returns to the middle, in panics it can ride the band down.")
    case .bollingerHigh: String(localized: "The upper band marks an unusually strong stretch. In steady uptrends prices can ride the upper band for weeks, so it's a moment to review, not necessarily to sell.")
    case .belowAverage: String(localized: "Compares the price with its average close over your chosen days, 200 by default. Falling below the 200-day average is watched by many investors as a sign the trend has turned.")
    case .aboveAverage: String(localized: "Fires when the price climbs back above its average, often the first sign a downtrend is ending.")
    case .goldenCross: String(localized: "Fires on the day the 50-day average moves above the 200-day average. It's slow by design, so it confirms a recovery rather than calling the exact bottom.")
    case .deathCross: String(localized: "Fires when the 50-day average falls below the 200-day. Also slow, so by the time it fires much of the drop may have happened.")
    case .rsiOversold: String(localized: "RSI scores the last 14 days of gains against losses from 0 to 100. Below 30 means selling has been unusually heavy. In calm markets that often precedes a bounce; in crashes RSI can stay low for weeks.")
    case .rsiOverbought: String(localized: "RSI above 70 means buying has been unusually strong. Strong stocks can stay overbought in a bull market, so treat it as a check-in, not a sell order.")
    case .macdBullish: String(localized: "MACD compares a fast and a slow average of the price. When the fast line crosses above the signal line, momentum is turning up. It works best in trending markets and gives false signals in choppy ones.")
    case .macdBearish: String(localized: "Fires when MACD crosses below its signal line, momentum turning down. In sideways markets it can flip back and forth.")
    case .volumeSpike: String(localized: "Compares today's trading volume with the 20-day average. Twice the usual volume means big investors are active, often around news, earnings or index changes.")
    case .trailingStop: String(localized: "Remembers the highest price since you set it and fires if the price falls your percentage below that peak. It moves up with the stock but never down, so it protects gains in a rally and gets you out early in a reversal.")
    case .stopLoss: String(localized: "Compares the price with your average cost. It fires once when the loss reaches your limit. In volatile markets a stop that's too tight can fire on normal swings.")
    case .profitTarget: String(localized: "Fires once when the price is your percentage above your average cost. A plan made in advance keeps greed out of the decision.")
    case .breakEven: String(localized: "Fires when a stock you're down on climbs back to your average cost, a common moment to decide whether to keep holding.")
    case .averageDown: String(localized: "Fires when the price is your percentage below your average cost, so buying more would lower your average. Only worth it if your reason for owning still holds.")
    case .dividendSoon: String(localized: "Uses the stock's past dividend dates to estimate the next one and tells you about a week ahead, so you can be a shareholder before the cut-off.")
    case .crowdBuyZone: String(localized: "Uses the anonymous buy zones of everyone in the Flock and fires when the price enters the range where most of them want to buy. In fearful markets more stocks reach the crowd's zones.")
    case .crowdBuying: String(localized: "Looks at members who changed positions this week and fires when most of them added rather than trimmed. Crowds can be right early and wrong late, so use it as context.")
    case .topInvestorBuys: String(localized: "Fires when one of the Flock's 50 best performers over the last 12 months adds the stock. Their past results don't guarantee future ones.")
    }
  }
}
