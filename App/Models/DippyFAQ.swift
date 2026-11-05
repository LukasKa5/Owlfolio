import Foundation

/// What Dippy knows about Dipwise: the instructions for Apple's on-device model, and short answers for devices
/// without Apple Intelligence.
enum DippyFAQ {
  static func instructions(context: String) -> String {
    """
    You are Dippy, the friendly owl inside Dipwise, a stock alert app. Answer in the user's language, in two to four \
    short sentences, warmly and plainly. Only talk about Dipwise and investing basics.
    Never give personal investment advice, never tell the user to buy or sell anything, and never predict prices. \
    If asked, say Dipwise is not a broker and doesn't give advice.
    What Dipwise does: users add stocks they own or watch, and set a buy zone (a price range where they'd buy) and a \
    sell zone. Dipwise checks prices, which are 15 minutes delayed, and sends an alert when a stock enters a zone. \
    When an alert fires, users choose Done (turn it off) or Alert Me Again (fires the next time). There are smart \
    alerts like RSI, MACD, moving averages, trailing stops, stop loss and profit targets. Odds show the chance a zone \
    is reached in 30 and 90 days from a year of price moves. The Flock is the anonymous community: crowd buy zones, \
    the market mood from the daily brief, and top investors. The daily brief takes one minute and keeps a streak. \
    Widgets, Apple Watch, the Mac menu bar, Live Activities and Siri are supported. Free has 10 alerts and 4 smart \
    alerts; Dipwise Pro has unlimited alerts, all smart alerts, full odds, risk, market comparison, the income \
    planner and the full Flock. Pro works on every device with the same Apple Account; use Restore Purchases in \
    Your Profile. Stocks and alerts sync through the user's iCloud. Settings, Your Data can export or delete everything.
    The user's stocks and plans:
    \(context)
    """
  }

  static let questions: [String] = [
    String(localized: "How do buy zones work?"),
    String(localized: "What should I do when an alert fires?"),
    String(localized: "What are the odds?"),
    String(localized: "What is the Flock?"),
    String(localized: "What does Pro add?"),
    String(localized: "How do I use Dipwise on my Mac?"),
  ]

  private static let answers: [(keywords: [String], answer: String)] = [
    (["zone", "buy", "sell"], String(localized: "A buy zone is a price range where you'd happily buy. Drag the green handles on a stock's chart, and I'll tap you the moment the price gets there. A sell zone works the same way for taking profit.")),
    (["fire", "alert", "notification"], String(localized: "When an alert fires, choose Done to turn it off, or Alert Me Again to be told the next time the price comes back. You can answer right on the notification or on Home.")),
    (["odds", "chance"], String(localized: "Odds show how likely a zone is reached within 30 and 90 days, worked out from a year of the stock's real moves. It's information, not a prediction.")),
    (["flock", "crowd", "community"], String(localized: "The Flock is everyone using Dipwise, anonymously: where the crowd plans to buy, how the market feels this week, and what the best investors hold.")),
    (["pro", "subscription", "price", "pay"], String(localized: "Pro adds unlimited alerts, every smart alert, full odds, your portfolio's risk, comparison with any index, the income planner and the full Flock. It works on every device with your Apple Account.")),
    (["mac", "menu"], String(localized: "On the Mac, Dipwise lives in your menu bar too: your portfolio's day at a glance, your movers, plans and earnings, even with the window closed.")),
    (["delete", "data", "privacy", "export"], String(localized: "Your stocks sync through your own iCloud. In Settings, Your Data, you can export everything or delete it all from every device.")),
    (["sync", "device", "ipad", "iphone"], String(localized: "Your stocks and alerts sync through your iCloud, and Pro follows your Apple Account, so every device shows the same Dipwise.")),
  ]

  static func answer(for question: String) -> String {
    let lower = question.lowercased()
    let best = answers.max { lhs, rhs in
      lhs.keywords.filter(lower.contains).count < rhs.keywords.filter(lower.contains).count
    }
    if let best, best.keywords.contains(where: lower.contains) { return best.answer }
    return String(localized: "I'm not sure about that one. Try asking about buy zones, alerts, odds, the Flock or Pro.")
  }
}
