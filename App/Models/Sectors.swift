import Foundation

/// Which part of the economy each position is in, by the eleven standard (GICS) sectors. Worked out on the device:
/// stocks from a built-in table of the most-held companies, ETFs opened up by their holdings when known, otherwise by
/// the index they track. Nothing to fetch, nothing to type in.
enum Sector: String, CaseIterable {
  case technology, communication, consumerDiscretionary, consumerStaples, healthCare, financials, industrials, energy,
       materials, utilities, realEstate

  var name: String {
    switch self {
    case .technology: String(localized: "Technology")
    case .communication: String(localized: "Communication")
    case .consumerDiscretionary: String(localized: "Consumer")
    case .consumerStaples: String(localized: "Staples")
    case .healthCare: String(localized: "Health Care")
    case .financials: String(localized: "Financials")
    case .industrials: String(localized: "Industrials")
    case .energy: String(localized: "Energy")
    case .materials: String(localized: "Materials")
    case .utilities: String(localized: "Utilities")
    case .realEstate: String(localized: "Real Estate")
    }
  }

  /// The sector of a stock, by its ticker without the exchange suffix.
  static func of(_ symbol: String) -> Sector? {
    let base = symbol.uppercased().components(separatedBy: ".").first ?? symbol.uppercased()
    if let known = table[base] { return known }
    // Anything else from its profile on the quote server, once it has arrived.
    return Sector(vendorName: StockProfiles.profile(for: symbol)?.sector)
  }

  /// Where an ETF's money is: its holdings when known, else what its name says it tracks. Weights add up to 1, with
  /// anything unknown left out and the rest spread over what is known.
  static func weights(ofFund symbol: String, name: String, holdings: ETFHoldings?) -> [Sector: Double]? {
    if let holdings, !holdings.holdings.isEmpty {
      var weights: [Sector: Double] = [:]
      for company in holdings.holdings where company.weight > 0 {
        if let ticker = CompanyLookup.symbol(for: company.name), let sector = of(ticker) {
          weights[sector, default: 0] += company.weight
        }
      }
      let known = weights.values.reduce(0, +)
      // Only trust the holdings when most of the fund could be placed.
      let listed = holdings.holdings.reduce(0) { $0 + $1.weight }
      if known > 0, listed > 0, known / listed > 0.5 { return weights.mapValues { $0 / known } }
    }
    return inferred(name: name, symbol: symbol)
  }

  /// A fund read by its name: sector funds are that sector; broad indexes have their usual weights.
  private static func inferred(name: String, symbol: String) -> [Sector: Double]? {
    let text = " " + (name + " " + symbol).uppercased() + " "
    let base = symbol.uppercased().components(separatedBy: ".").first ?? symbol.uppercased()
    if let single = sectorFunds[base] { return [single: 1] }
    let words: [(String, Sector)] = [
      ("SEMICONDUCTOR", .technology), ("TECHNOLOGY", .technology), (" TECH", .technology), ("HEALTH", .healthCare),
      ("BIOTECH", .healthCare), ("FINANCIAL", .financials), ("BANK", .financials), ("ENERGY", .energy), (" OIL", .energy),
      ("UTILIT", .utilities), ("REAL ESTATE", .realEstate), ("REIT", .realEstate), ("INDUSTRIAL", .industrials),
      ("DEFENSE", .industrials), ("MATERIALS", .materials), ("GOLD MINER", .materials), ("CONSUMER STAPLES", .consumerStaples),
      ("CONSUMER DISCRETIONARY", .consumerDiscretionary), ("COMMUNICATION", .communication),
    ]
    for (word, sector) in words where text.contains(word) { return [sector: 1] }
    if text.contains("NASDAQ") || ["QQQ", "QQQM", "EQQQ", "CNDX", "SXRV"].contains(base) { return nasdaq100 }
    let broad = ["S&P", "WORLD", "ACWI", "TOTAL", "MSCI", "FTSE", "STOXX", "DAX", "INDEX", "500", "VANGUARD", "ISHARES CORE"]
    if broad.contains(where: text.contains) || ["VOO", "SPY", "IVV", "VTI", "VT", "VWCE", "IWDA", "VWRL", "SPLG", "SXR8", "CSPX"].contains(base) {
      return sp500
    }
    return nil
  }

  private static let sp500: [Sector: Double] = [
    .technology: 0.33, .financials: 0.13, .healthCare: 0.09, .consumerDiscretionary: 0.10, .communication: 0.10,
    .industrials: 0.08, .consumerStaples: 0.05, .energy: 0.03, .utilities: 0.025, .realEstate: 0.02, .materials: 0.02,
  ]

  private static let nasdaq100: [Sector: Double] = [
    .technology: 0.52, .communication: 0.16, .consumerDiscretionary: 0.13, .healthCare: 0.05, .consumerStaples: 0.05,
    .industrials: 0.05, .utilities: 0.015, .materials: 0.01, .energy: 0.005,
  ]

  private static let sectorFunds: [String: Sector] = [
    "XLK": .technology, "VGT": .technology, "SMH": .technology, "SOXX": .technology, "IYW": .technology, "FTEC": .technology,
    "XLV": .healthCare, "VHT": .healthCare, "IBB": .healthCare, "XBI": .healthCare,
    "XLF": .financials, "VFH": .financials, "KBE": .financials, "KRE": .financials,
    "XLE": .energy, "VDE": .energy, "XOP": .energy,
    "XLY": .consumerDiscretionary, "VCR": .consumerDiscretionary,
    "XLP": .consumerStaples, "VDC": .consumerStaples,
    "XLI": .industrials, "VIS": .industrials, "ITA": .industrials,
    "XLB": .materials, "VAW": .materials, "GDX": .materials,
    "XLU": .utilities, "VPU": .utilities,
    "XLRE": .realEstate, "VNQ": .realEstate,
    "XLC": .communication, "VOX": .communication,
  ]

  private static let table: [String: Sector] = {
    let lists: [(Sector, String)] = [
      (.technology, "AAPL MSFT NVDA AVGO ORCL CRM ADBE AMD CSCO ACN IBM INTU TXN QCOM NOW AMAT MU LRCX ADI KLAC PANW SNPS CDNS ANET CRWD FTNT MRVL INTC ADSK WDAY ROP NXPI MCHP ON MPWR TEL APH DELL HPQ HPE SMCI PLTR SHOP SNOW NET DDOG ZS MDB TEAM ASML SAP TSM SONY IFX STM ARM HUBS TTD OKTA U PATH IONQ FSLR ENPH GLW KEYS IT CDW FICO TER TYL ZBRA ANSS AKAM GDDY APP MSTR COIN SQ XYZ DOCU TWLO PINS ADYEN CAP"),
      (.communication, "GOOGL GOOG META NFLX DIS TMUS VZ T CMCSA CHTR EA TTWO WBD SPOT RBLX SNAP PARA FOXA LYV ROKU BIDU NTES TCEHY OMC IPG MTCH"),
      (.consumerDiscretionary, "AMZN TSLA HD MCD NKE LOW SBUX BKNG TJX ABNB CMG ORLY AZO MAR HLT GM F RCL LULU YUM ROST DHI LEN EBAY ETSY DPZ UBER DASH CPNG MELI BABA PDD JD NIO RIVN LCID TM HMC RACE MBG BMW VOW3 P911 ADS PUM MC RMS KER CFR ITX DECK CCL NCLH EXPE BBY ULTA TPR RL"),
      (.consumerStaples, "WMT PG COST KO PEP PM MO MDLZ CL KMB GIS KHC STZ TGT KR SYY HSY KDP MNST EL CLX CHD TSN HRL CAG MKC KVUE NESN ULVR OR BN HEN3 BEI ABI DGE BATS"),
      (.healthCare, "LLY UNH JNJ ABBV MRK TMO ABT DHR PFE AMGN ISRG BMY GILD VRTX REGN MDT SYK ELV CVS CI ZTS BSX BDX HCA MCK COR HUM IDXX IQV EW A RMD BIIB MRNA DXCM ALGN NVO NOVN ROG AZN GSK SNY BAYN MRK BNTX HIMS TEVA"),
      (.financials, "BRK-B BRK JPM V MA BAC WFC GS MS SCHW AXP C BLK SPGI CB MMC PGR CME ICE AON USB PNC TFC COF MET AIG PRU TRV AFL ALL BK STT FIS PYPL HOOD SOFI KKR BX APO ALV MUV2 DBK CBK HSBA BARC LLOY BNP GLE INGA UBSG CS ISP UCG ALL ACN AMP RJF NDAQ MCO MSCI TROW SYF DFS ALLY"),
      (.industrials, "GE CAT RTX HON UNP BA LMT DE UPS ADP ETN ITW GD NOC WM EMR CSX NSC FDX PH TT CTAS PCAR CARR OTIS JCI ROK FAST CMI GWW AME PAYX VRSK URI LHX TDG HWM AXON ODFL DAL UAL LUV AAL SIE AIR SAF RHM DHL MTX VWS ABBN SU CPRT RSG XYL EFX"),
      (.energy, "XOM CVX COP EOG SLB OXY PSX MPC VLO WMB KMI OKE HAL DVN BKR HES FANG CTRA SHEL BP TTE ENI EQNR CVE SU CNQ ENB TRP"),
      (.materials, "LIN SHW APD ECL FCX NEM DOW DD NUE MLM VMC PPG CTVA ALB IFF CF MOS STLD BAS BHP RIO VALE GLEN HEI SIKA AKZA"),
      (.utilities, "NEE SO DUK CEG SRE AEP D EXC XEL PCG ED PEG WEC EIX VST NRG ETR AWK DTE RWE EOAN IBE ENEL ORSTED"),
      (.realEstate, "PLD AMT EQIX WELL SPG PSA O CCI DLR VICI CBRE EXR AVB EQR IRM VTR SBAC INVH ARE MAA VNA"),
    ]
    var table: [String: Sector] = [:]
    for (sector, symbols) in lists {
      for symbol in symbols.split(separator: " ") where table[String(symbol)] == nil { table[String(symbol)] = sector }
    }
    return table
  }()
}
