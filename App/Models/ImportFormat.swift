import Foundation

/// The file Owlfolio reads best, shown on the import screen, and a prompt anyone can give an AI assistant to make it.
enum ImportFormat {
  static let example = """
  Symbol,Name,Shares,Average Cost,Date Bought
  AAPL,Apple,12,182.40,2023-05-12
  NVDA,NVIDIA,30,118.25,2024-02-08
  VOO,Vanguard S&P 500 ETF,8,465.10,2022-11-03
  SAP.DE,SAP,5,174.80,
  """

  static var aiPrompt: String {
    String(localized: """
    Turn my stock positions into a CSV file for the Owlfolio app. Use exactly these five columns, with this header row:
    Symbol,Name,Shares,Average Cost,Date Bought

    Rules:
    - One row per stock or ETF I own. If the same one appears more than once, combine it into one row: add up the \
    shares and use the share-weighted average cost.
    - Symbol: the exchange ticker, in capitals (AAPL, NVDA, VOO). For stocks outside the US, add the Yahoo Finance \
    suffix: .DE for Xetra, .L for London, .PA for Paris, .AS for Amsterdam, .SW for Switzerland, .TO for Toronto.
    - Name: the company or fund name. If it contains a comma, put it in double quotes.
    - Shares: the number of shares, using a dot for decimals (12.5). No thousands separators.
    - Average Cost: the average price I paid per share, in the stock's own currency, as a plain number with a dot for \
    decimals (182.40). No currency symbols.
    - Date Bought: the date I first bought it, as YYYY-MM-DD. If you don't know it, leave it empty.
    - Leave out cash, options and anything I've sold completely.

    Reply with only the CSV, nothing before or after it, so I can save it as a .csv file.

    My positions:
    """)
  }
}
