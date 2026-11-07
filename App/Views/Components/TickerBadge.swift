import SwiftUI

/// A company's logo on a rounded tile, like the App Store's icons: white for most logos, the app's navy for logos that
/// are themselves white. Until the logo arrives, or if a ticker has none, a colorful monogram stands in, and the same
/// ticker always gets the same color.
struct TickerBadge: View {
  var symbol: String
  var size: CGFloat = 44
  @State private var logo: StockLogo?

  private var hue: Double {
    var hash: UInt64 = 5381
    for scalar in symbol.unicodeScalars { hash = (hash &* 33) &+ UInt64(scalar.value) }
    return Double(hash % 360) / 360
  }

  var body: some View {
    ZStack {
      if let logo {
        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
          .fill(logo.isLight ? Brand.nightMiddle : .white)
        Image(platformImage: logo.image)
          .resizable()
          .scaledToFit()
          // Logos drawn on their own square background fill the tile; the rest get a little room.
          .padding(logo.hasBackground ? 0 : size * 0.16)
          .clipShape(.rect(cornerRadius: size * 0.28, style: .continuous))
          .transition(.opacity)
      } else {
        Text(symbol.prefix(symbol.count > 4 ? 1 : 2))
          .font(.system(size: size * 0.36, weight: .heavy, design: .rounded))
          .foregroundStyle(.white)
          .dipwiseScale(0.5)
          .frame(width: size, height: size)
          .background(Color(hue: hue, saturation: 0.62, brightness: 0.72), in: .rect(cornerRadius: size * 0.28, style: .continuous))
      }
    }
    .frame(width: size, height: size)
    .overlay {
      RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
        .strokeBorder(.black.opacity(logo == nil ? 0 : 0.08), lineWidth: 0.5)
    }
    .accessibilityHidden(true)
    .task(id: symbol) {
      let loaded = await StockLogoStore.shared.logo(for: symbol)
      withAnimation(.smooth(duration: 0.2)) { logo = loaded }
    }
  }
}

/// A downloaded logo and whether it's mostly white, so it can sit on a dark tile instead.
struct StockLogo: Equatable {
  var image: PlatformImage
  var isLight: Bool
  /// True when the image comes with its own opaque background.
  var hasBackground: Bool
}

/// Fetches company logos once and keeps them in memory and on disk, so lists scroll without reloading.
actor StockLogoStore {
  static let shared = StockLogoStore()

  /// Your Brandfetch client ID, free at developers.brandfetch.com: its Logo API allows logos in a paid app, up to a
  /// million requests a month. Nil shows the colorful monograms instead. Brandfetch asks apps not to store its logos,
  /// so they're kept in memory only.
  static let brandfetchClientID: String? = nil

  private var memory: [String: StockLogo] = [:]
  private var missing: Set<String> = []

  func logo(for symbol: String) async -> StockLogo? {
    let key = symbol.uppercased()
    if let cached = memory[key] { return cached }
    if missing.contains(key) || !MarketData.isSupported(key) { return nil }
    var data: Data?
    if let client = Self.brandfetchClientID {
      // Brandfetch knows companies by their home ticker, so SAP.DE asks for SAP.
      let ticker = MarketData.exchangeSuffix(of: key).map { _ in String(key[..<(key.lastIndex(of: ".") ?? key.endIndex)]) } ?? key
      if let url = URL(string: "https://cdn.brandfetch.io/ticker/\(ticker)/w/256/h/256/fallback/404/type/icon.png?c=\(client)") {
        var request = URLRequest(url: url)
        request.setValue("https://dipwise.app", forHTTPHeaderField: "Referer")
        if let (fetched, response) = try? await URLSession.shared.data(for: request),
           (response as? HTTPURLResponse)?.statusCode == 200, fetched.count > 200, PlatformImage(data: fetched) != nil {
          data = fetched
        }
      }
    }
    #if DEBUG
    // Development and screenshots only: these logo services aren't licensed for the App Store.
    if data == nil {
      let file = LogoFile.url(for: key)
      data = try? Data(contentsOf: file)
      let sources = ["https://assets.parqet.com/logos/symbol/\(key)?format=png&size=256",
                     "https://financialmodelingprep.com/image-stock/\(key).png"]
      for source in sources where data == nil {
        guard let url = URL(string: source),
              let (fetched, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200, fetched.count > 200, PlatformImage(data: fetched) != nil else { continue }
        data = fetched
        try? fetched.write(to: file)
      }
    }
    #endif
    guard let data, let image = PlatformImage(data: data) else {
      missing.insert(key)
      return nil
    }
    let opaque = image.cgImage.map(LogoFile.hasOpaqueCorners) ?? false
    let logo = StockLogo(image: image, isLight: !opaque && (image.cgImage.map(LogoFile.isMostlyLight) ?? false), hasBackground: opaque)
    memory[key] = logo
    return logo
  }
}
