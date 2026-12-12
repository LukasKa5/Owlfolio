import Foundation
import FoundationModels
import Vision

/// Reads positions from a screenshot of a broker's portfolio, all on the device: Vision reads the text, row by row as it
/// appears on screen, and Apple Intelligence picks out each holding's ticker or name, shares and average price. Without
/// Apple Intelligence a simpler reader looks for rows with a ticker and a number of shares. Either way people check
/// every position before it's added, and names are matched to tickers in the review step.
enum ScreenshotImport {
  enum ImportError: LocalizedError {
    case noText
    case noPositions

    var errorDescription: String? {
      switch self {
      case .noText: String(localized: "Couldn't read any text in this image. Try a sharper screenshot of your positions.")
      case .noPositions: String(localized: "Couldn't find positions in this screenshot. Make sure it shows each stock with its number of shares.")
      }
    }
  }

  /// The positions in an image, ready for the review step.
  static func positions(in imageData: Data) async throws -> [ImportedPosition] {
    let rows = try await textRows(in: imageData)
    guard !rows.isEmpty else { throw ImportError.noText }
    return try await positions(fromRows: rows)
  }

  /// The positions in rows of text already read, from a screenshot or a PDF statement.
  static func positions(fromRows rows: [String]) async throws -> [ImportedPosition] {
    var found: [ImportedPosition] = []
    if case .available = SystemLanguageModel.default.availability {
      found = (try? await modelPositions(from: rows)) ?? []
    }
    if found.isEmpty { found = heuristicPositions(from: rows) }
    guard !found.isEmpty else { throw ImportError.noPositions }
    return found
  }

  // MARK: Reading the text

  /// The image's text as screen rows, top to bottom, each row's pieces left to right and joined with " | ", so a
  /// stock's name, shares and price stay together the way the broker's app lays them out.
  static func textRows(in imageData: Data) async throws -> [String] {
    var request = RecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = false
    let observations = try await request.perform(on: imageData)
    let pieces: [(text: String, box: CGRect)] = observations.compactMap { observation in
      guard let text = observation.topCandidates(1).first?.string.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
      return (text, observation.boundingBox.cgRect)
    }
    // Vision measures from the bottom left, so the highest midY is the top of the screen.
    var rows: [[(text: String, box: CGRect)]] = []
    for piece in pieces.sorted(by: { $0.box.midY > $1.box.midY }) {
      if let last = rows.last?.first, abs(last.box.midY - piece.box.midY) < max(last.box.height, piece.box.height) * 0.6 {
        rows[rows.count - 1].append(piece)
      } else {
        rows.append([piece])
      }
    }
    return rows.map { $0.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: " | ") }
  }

  // MARK: Apple Intelligence

  @Generable
  struct Holdings {
    @Guide(description: "Every stock, ETF or fund position shown, in the order shown. Leave out cash, totals and headings.")
    var positions: [Holding]
  }

  @Generable
  struct Holding {
    @Guide(description: "The ticker symbol if one is shown, like AAPL or VWCE. Otherwise an empty string.")
    var ticker: String
    @Guide(description: "The company or fund name as shown.")
    var name: String
    @Guide(description: "How many shares or units are held. 0 if not shown.")
    var shares: Double
    @Guide(description: "The average price paid per share. 0 if not shown. Never the current price or the total value.")
    var averagePrice: Double
  }

  private static func modelPositions(from rows: [String]) async throws -> [ImportedPosition] {
    let session = LanguageModelSession(instructions: """
      You read text recognized from a screenshot of a brokerage app's portfolio and list the positions it shows. \
      Each line is one row of the screen, with its pieces separated by |. One position often spans two lines, such as \
      the ticker and shares on one and the name and average price on the next: combine them into one position, and \
      use the ticker when one is shown. Numbers may use a comma as the decimal separator. Only report what the text \
      says; never guess numbers.
      """)
    // The on-device model's context is small: a portfolio screen fits easily, anything longer is cut.
    let text = String(rows.joined(separator: "\n").prefix(3000))
    let response = try await session.respond(to: "Screenshot text:\n\(text)", generating: Holdings.self)
    return response.content.positions.compactMap { holding in
      let ticker = holding.ticker.trimmingCharacters(in: .whitespaces).uppercased()
      let name = holding.name.trimmingCharacters(in: .whitespaces)
      guard holding.shares > 0, !(ticker.isEmpty && name.isEmpty) else { return nil }
      return ImportedPosition(rawSymbol: ticker.isEmpty ? name : ticker, name: name, shares: holding.shares,
                              averageCost: max(0, holding.averagePrice))
    }
  }

  // MARK: Without Apple Intelligence

  /// Rows that start with something that looks like a ticker and have a number of shares, the way most broker apps
  /// list them. The average price can be on the same row or the line under it, beside the name.
  static func heuristicPositions(from rows: [String]) -> [ImportedPosition] {
    let averageWords = ["avg", "ø", "average", "kaufkurs", "einstand", "cost", "prix moyen", "medio"]
    func words(_ row: String) -> [String] { row.components(separatedBy: " | ").flatMap { $0.components(separatedBy: " ") } }
    func amounts(_ row: String) -> [Double] {
      words(row).compactMap { piece in
        // Percentages and signed changes are moves, not holdings.
        guard !piece.contains("%"), !piece.hasPrefix("+"), !piece.hasPrefix("-") else { return nil }
        return number(piece)
      }
    }
    func mentionsAverage(_ row: String) -> Bool { averageWords.contains { row.lowercased().contains($0) } }

    var found: [ImportedPosition] = []
    for (index, row) in rows.enumerated() {
      guard let ticker = words(row).first, isTicker(ticker) else { continue }
      let numbers = amounts(row)
      guard let shares = numbers.first, shares > 0 else { continue }
      var average = mentionsAverage(row) && numbers.count > 1 ? numbers[1] : 0
      var name = ""
      if rows.indices.contains(index + 1), let next = words(rows[index + 1]).first, !isTicker(next) {
        let below = rows[index + 1]
        if average == 0, mentionsAverage(below) { average = amounts(below).first ?? 0 }
        name = below.components(separatedBy: " | ").first { !$0.contains(where: \.isNumber) } ?? ""
      }
      found.append(ImportedPosition(rawSymbol: ticker, name: name, shares: shares, averageCost: average))
    }
    return found
  }

  private static func isTicker(_ text: String) -> Bool {
    text.wholeMatch(of: /[A-Z][A-Z0-9]{0,5}([.\-][A-Z]{1,3})?/) != nil
      && !["USD", "EUR", "GBP", "CHF", "ETF", "AVG", "P&L", "ISIN", "TOTAL"].contains(text)
  }

  /// A number written either way, "1,234.56" or "1.234,56", with any currency sign around it.
  static func number(_ raw: String) -> Double? {
    var text = raw.filter { $0.isNumber || $0 == "." || $0 == "," }
    guard text.contains(where: \.isNumber) else { return nil }
    if let comma = text.lastIndex(of: ","), let dot = text.lastIndex(of: ".") {
      // Whichever comes last is the decimal separator.
      text = comma > dot ? text.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
                         : text.replacingOccurrences(of: ",", with: "")
    } else if text.contains(",") {
      // "1,5" is a decimal; "1,500" is thousands.
      let parts = text.split(separator: ",")
      text = parts.count == 2 && parts[1].count == 3 ? text.replacingOccurrences(of: ",", with: "") : text.replacingOccurrences(of: ",", with: ".")
    }
    return Double(text)
  }
}
