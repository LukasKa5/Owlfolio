import Foundation
import PDFKit

/// Reads positions from a broker's PDF statement (a Depotauszug from Trade Republic, Scalable Capital, ING, comdirect
/// and the like), all on the device. PDFKit reads the text of a digital statement; a scanned one is read page by page
/// like a screenshot. Each position is found by its ISIN, the one thing every European statement prints, with the
/// number of shares beside it ("12 Stk.", "Stück 12", "12 shares") and, when shown, the average buy price. The ISIN
/// is then matched to its ticker in the review step, and people check every position before it's added.
enum StatementImport {
  enum ImportError: LocalizedError {
    case unreadable
    case noPositions

    var errorDescription: String? {
      switch self {
      case .unreadable: String(localized: "Couldn't open this PDF.")
      case .noPositions: String(localized: "Couldn't find positions in this PDF. Use your broker's portfolio statement (Depotauszug), not a single trade confirmation.")
      }
    }
  }

  static func positions(in data: Data) async throws -> [ImportedPosition] {
    guard let document = PDFDocument(data: data) else { throw ImportError.unreadable }
    var rows = textRows(of: document)
    // A scanned statement has no text of its own: read its first pages like screenshots.
    if rows.joined().count < 40 {
      rows = []
      for index in 0..<min(document.pageCount, 6) {
        guard let page = document.page(at: index), let image = render(page) else { continue }
        rows += (try? await ScreenshotImport.textRows(in: image)) ?? []
      }
    }
    var found = isinPositions(from: rows)
    if found.isEmpty { found = (try? await ScreenshotImport.positions(fromRows: rows)) ?? [] }
    guard !found.isEmpty else { throw ImportError.noPositions }
    return found
  }

  /// Every line of text in the statement as it's laid out on the page, top to bottom. Read by the page's visual lines
  /// rather than its text stream, which runs a statement's columns together into one long line.
  static func textRows(of document: PDFDocument) -> [String] {
    (0..<document.pageCount).flatMap { index -> [String] in
      guard let page = document.page(at: index) else { return [] }
      let lines = page.selection(for: page.bounds(for: .mediaBox))?.selectionsByLine() ?? []
      let rows = lines.compactMap { $0.string?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
      if !rows.isEmpty { return rows }
      return (page.string ?? "").components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
  }

  /// A page as a PNG, sharp enough for text recognition.
  private static func render(_ page: PDFPage) -> Data? {
    let size = page.bounds(for: .mediaBox).size
    let scale = 2.5
    #if os(macOS)
    let image = page.thumbnail(of: CGSize(width: size.width * scale, height: size.height * scale), for: .mediaBox)
    guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
    return bitmap.representation(using: .png, properties: [:])
    #else
    return page.thumbnail(of: CGSize(width: size.width * scale, height: size.height * scale), for: .mediaBox).pngData()
    #endif
  }

  // MARK: Finding positions by ISIN

  /// Words a share count is printed with. "12 Stk." puts the number first; "Stück 12" or "Nominale 12" after.
  private static let countAfter = ["stk", "stück", "stueck", "nominale", "anzahl", "menge", "quantity", "qty"]
  private static let countBefore = ["stk", "stück", "stueck", "shares", "units", "anteile", "pcs"]
  private static let averageWords = ["kaufkurs", "einstand", "ø", "durchschnitt", "avg", "average", "buy-in", "purchase price"]

  /// Each ISIN in the statement once, with the shares and average price printed nearest to it: on its own line first,
  /// then the lines just above and below.
  static func isinPositions(from rows: [String]) -> [ImportedPosition] {
    var found: [ImportedPosition] = []
    var seen = Set<String>()
    for (index, row) in rows.enumerated() {
      let matches = row.matches(of: /\b[A-Z]{2}[A-Z0-9]{9}[0-9]\b/)
      for (m, match) in matches.enumerated() {
        let isin = String(match.output)
        guard PortfolioImport.isISIN(isin), !seen.contains(isin) else { continue }
        // When a PDF runs several positions into one line, each ISIN gets only its own part of it: from the end of
        // the ISIN before it up to the next ISIN's share count, so one position's numbers never go to another.
        let start = m > 0 ? matches[m - 1].range.upperBound : row.startIndex
        let end = m + 1 < matches.count ? matches[m + 1].range.lowerBound : row.endIndex
        let own = matches.count > 1 ? String(row[start..<end]) : row
        let nearby = matches.count > 1 ? [own] : nearest(rows, around: index)
        guard let shares = nearby.lazy.compactMap(Self.shares(in:)).first, shares > 0 else { continue }
        seen.insert(isin)
        found.append(ImportedPosition(rawSymbol: isin, name: name(for: own, isin: isin, nearby: nearby),
                                      shares: shares, averageCost: nearby.lazy.compactMap(Self.average(in:)).first ?? 0))
      }
    }
    return found
  }

  /// The row itself, then up to three rows above it, then up to three below, never past a row with another ISIN:
  /// that row belongs to the next position. Above comes first because statements print the count and name before
  /// the ISIN more often than after.
  private static func nearest(_ rows: [String], around index: Int) -> [String] {
    func hasISIN(_ row: String) -> Bool { row.contains(/\b[A-Z]{2}[A-Z0-9]{9}[0-9]\b/) }
    var result = [rows[index]]
    for i in stride(from: index - 1, through: max(0, index - 3), by: -1) {
      if hasISIN(rows[i]) { break }
      result.append(rows[i])
    }
    if index + 1 < rows.count {
      for i in (index + 1)...min(rows.count - 1, index + 3) {
        if hasISIN(rows[i]) { break }
        result.append(rows[i])
      }
    }
    return result
  }

  /// A plain number token like "12", "12,5" or "1.234,50", never part of a code or an ISIN.
  private static func plainNumber(_ token: Substring?) -> Double? {
    guard let token, token.wholeMatch(of: /\d[\d.,]*/) != nil else { return nil }
    return ScreenshotImport.number(String(token))
  }

  private static func shares(in line: String) -> Double? {
    let tokens = line.lowercased().split(separator: " ")
    for (i, token) in tokens.enumerated() {
      let word = token.trimmingCharacters(in: .punctuationCharacters)
      if countBefore.contains(word), i > 0, let value = plainNumber(tokens[i - 1]) { return value }
      if countAfter.contains(word), i + 1 < tokens.count, let value = plainNumber(tokens[i + 1]) { return value }
    }
    return nil
  }

  private static func average(in line: String) -> Double? {
    let lower = line.lowercased()
    guard let word = averageWords.first(where: { lower.contains($0) }), let range = lower.range(of: word) else { return nil }
    return lower[range.upperBound...].split(separator: " ").lazy.compactMap { plainNumber($0) }.first
  }

  /// The security's name: what's printed before the ISIN on its line, otherwise the line with the share count
  /// ("12,5 Stk. NVIDIA Corp." is NVIDIA Corp.), otherwise a line of words just above. Counts, prices and an "ISIN:"
  /// label are left out. The review step shows the name found for the ISIN anyway.
  private static func name(for row: String, isin: String, nearby: [String]) -> String {
    func cleaned(_ text: String) -> String {
      var text = text.replacingOccurrences(of: #"(?i)\bisin:?"#, with: "", options: .regularExpression)
      text = text.replacingOccurrences(of: #"(?i)^\s*(stück|nominale)?\s*[\d.,]+\s*(stk\.?|stück)?\s*"#, with: "", options: .regularExpression)
      text = text.replacingOccurrences(of: #"(\s+[\d.,]+(\s*(eur|usd|%))?)+\s*$"#, with: "", options: [.regularExpression, .caseInsensitive])
      return text.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }
    let before = cleaned(row.components(separatedBy: isin).first ?? "")
    if before.count > 2, before.contains(where: \.isLetter) { return before }
    if let counted = nearby.dropFirst().first(where: { shares(in: $0) != nil }) {
      let name = cleaned(counted)
      if name.count > 2 { return name }
    }
    return nearby.dropFirst().map(cleaned).first { $0.count > 2 && !$0.contains(where: \.isNumber) } ?? ""
  }
}
