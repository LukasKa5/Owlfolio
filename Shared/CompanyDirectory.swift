import Foundation

/// The everyday name of a well-known ticker, for the places that only get a ticker (crowd lists, trending, widgets),
/// so nobody has to know that PLTR is Palantir. Names from a quote win; this is the fallback.
enum CompanyDirectory {
  static func name(for symbol: String) -> String? {
    names[symbol.uppercased()]
  }

  static let names: [String: String] = [
    "AAPL": "Apple", "MSFT": "Microsoft", "NVDA": "NVIDIA", "AMZN": "Amazon", "GOOGL": "Alphabet", "GOOG": "Alphabet",
    "META": "Meta", "TSLA": "Tesla", "AVGO": "Broadcom", "BRK.B": "Berkshire Hathaway", "JPM": "JPMorgan Chase",
    "LLY": "Eli Lilly", "V": "Visa", "MA": "Mastercard", "UNH": "UnitedHealth", "XOM": "Exxon Mobil", "NFLX": "Netflix",
    "COST": "Costco", "WMT": "Walmart", "PG": "Procter & Gamble", "JNJ": "Johnson & Johnson", "HD": "Home Depot",
    "ORCL": "Oracle", "ABBV": "AbbVie", "BAC": "Bank of America", "CRM": "Salesforce", "KO": "Coca-Cola", "CVX": "Chevron",
    "AMD": "AMD", "MRK": "Merck", "CSCO": "Cisco", "WFC": "Wells Fargo", "PEP": "PepsiCo", "ACN": "Accenture",
    "TMO": "Thermo Fisher", "LIN": "Linde", "MCD": "McDonald's", "ADBE": "Adobe", "IBM": "IBM", "ABT": "Abbott",
    "PLTR": "Palantir", "GE": "GE Aerospace", "PM": "Philip Morris", "ISRG": "Intuitive Surgical", "CAT": "Caterpillar",
    "QCOM": "Qualcomm", "TXN": "Texas Instruments", "NOW": "ServiceNow", "GS": "Goldman Sachs", "VZ": "Verizon",
    "DIS": "Disney", "INTU": "Intuit", "AXP": "American Express", "AMGN": "Amgen", "BKNG": "Booking", "MS": "Morgan Stanley",
    "UBER": "Uber", "PFE": "Pfizer", "T": "AT&T", "LOW": "Lowe's", "AMAT": "Applied Materials", "UNP": "Union Pacific",
    "HON": "Honeywell", "BLK": "BlackRock", "NKE": "Nike", "SBUX": "Starbucks", "LMT": "Lockheed Martin", "MU": "Micron",
    "INTC": "Intel", "SHOP": "Shopify", "SNOW": "Snowflake", "COIN": "Coinbase", "HOOD": "Robinhood", "SQ": "Block",
    "XYZ": "Block", "PYPL": "PayPal", "ABNB": "Airbnb", "SPOT": "Spotify", "RBLX": "Roblox", "ARM": "Arm", "SMCI": "Supermicro",
    "MSTR": "Strategy", "RIVN": "Rivian", "LCID": "Lucid", "F": "Ford", "GM": "General Motors", "BA": "Boeing", "DELL": "Dell",
    "ASML": "ASML", "TSM": "TSMC", "SAP": "SAP", "NVO": "Novo Nordisk", "BABA": "Alibaba", "SONY": "Sony", "TM": "Toyota",
    "CRWD": "CrowdStrike", "PANW": "Palo Alto Networks", "NET": "Cloudflare", "DDOG": "Datadog", "ZS": "Zscaler",
    "MRNA": "Moderna", "SOFI": "SoFi", "AFRM": "Affirm", "DKNG": "DraftKings", "TTD": "The Trade Desk",
    "VOO": "Vanguard S&P 500", "SPY": "SPDR S&P 500", "IVV": "iShares Core S&P 500", "QQQ": "Invesco QQQ",
    "VTI": "Vanguard Total Stock Market", "VT": "Vanguard Total World", "SCHD": "Schwab Dividend", "VUG": "Vanguard Growth",
    "SAP.DE": "SAP", "SIE.DE": "Siemens", "ALV.DE": "Allianz", "DTE.DE": "Deutsche Telekom", "RHM.DE": "Rheinmetall",
    "VOW3.DE": "Volkswagen", "BMW.DE": "BMW", "MBG.DE": "Mercedes-Benz", "BAS.DE": "BASF", "BAYN.DE": "Bayer",
    "IFX.DE": "Infineon", "ADS.DE": "Adidas", "MUV2.DE": "Munich Re", "DBK.DE": "Deutsche Bank", "AIR.PA": "Airbus",
    "MC.PA": "LVMH", "OR.PA": "L'Oréal", "ASML.AS": "ASML", "NESN.SW": "Nestlé", "ROG.SW": "Roche", "NOVN.SW": "Novartis",
    "VWCE.DE": "Vanguard FTSE All-World", "EUNL.DE": "iShares Core MSCI World", "SXR8.DE": "iShares Core S&P 500",
    "EQQQ.DE": "Invesco Nasdaq-100", "IWDA.AS": "iShares Core MSCI World", "VUSA.DE": "Vanguard S&P 500",
  ]
}
