import SwiftUI

/// Builds a heavy screen only once it's on screen. The first frame is the screen's own layout without its text and
/// charts, so a push or a tab switch slides at full speed; the real content then fades in over it, in the same places,
/// the way Apple's own apps fill in after a transition. Each screen pays this once.
struct SmoothLoad<Content: View, Placeholder: View>: View {
  var delay: Duration
  /// Whether the outline gets the usual screen margins; off for a screen with a column of its own, whose outline sets it.
  var wrapsPlaceholder = true
  /// False while the screen's own data is still on its way; the outline shows until it arrives.
  var isDataReady: Bool
  var content: () -> Content
  var placeholder: () -> Placeholder
  @State private var isReady: Bool
  /// Data that never arrives (offline, an unknown ticker) doesn't keep the outline up forever.
  @State private var stopsWaiting = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  /// Only when needed: the first time this kind of screen opens in a session (when its charts are built from
  /// scratch), or while its data is loading. After that it opens straight to its content.
  init(delay: Duration = .milliseconds(280), isDataReady: Bool = true, wrapsPlaceholder: Bool = true, placeholder: Placeholder,
       @ViewBuilder content: @escaping () -> Content) {
    self.delay = delay
    self.wrapsPlaceholder = wrapsPlaceholder
    self.isDataReady = isDataReady
    self.content = content
    self.placeholder = { placeholder }
    #if os(macOS)
    // A Mac shows a screen at once, the way Finder and Mail do: no outline first, and no fade.
    _isReady = State(initialValue: true)
    #else
    _isReady = State(initialValue: SmoothLoadMemory.opened.contains(String(describing: Placeholder.self)))
    #endif
  }

  var body: some View {
    // The canvas goes behind, not inside: a child that ignores the safe area would stretch the whole stack under the
    // screen's curved corners and the Duo's controls, and the content with it.
    ZStack(alignment: .top) {
      if isReady && (isDataReady || stopsWaiting) && !SmoothLoadMemory.holdsOutline {
        content()
          .transition(.opacity)
      } else {
        ScrollView {
          if wrapsPlaceholder {
            placeholder()
              .padding(.horizontal, 20)
              .padding(.bottom, 32)
              .dipwiseContentWidth()
          } else {
            placeholder()
          }
        }
        .scrollDisabled(true)
        .shimmering()
        .transition(.opacity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading")
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .background { Rectangle().fill(Palette.canvas).ignoresSafeArea() }
    .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: isDataReady)
    .task {
      if !isReady {
        try? await Task.sleep(for: delay)
        SmoothLoadMemory.opened.insert(String(describing: Placeholder.self))
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { isReady = true }
      }
      if !isDataReady {
        try? await Task.sleep(for: .seconds(4))
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { stopsWaiting = true }
      }
    }
  }
}

/// The kinds of screens already opened this session, which no longer need their outline.
@MainActor
enum SmoothLoadMemory {
  static var opened: Set<String> = []
  /// Development only: `-holdSkeleton` keeps every outline up, to lay it over the loaded screen and check they match.
  static var holdsOutline: Bool {
    #if DEBUG
    ProcessInfo.processInfo.arguments.contains("-holdSkeleton")
    #else
    false
    #endif
  }
}

// MARK: - The pieces every placeholder is built from

/// A bar where a line of text will be.
struct SkeletonLine: View {
  var width: CGFloat? = nil
  var height: CGFloat = 14
  var onNavy = false

  var body: some View {
    Capsule()
      .fill(onNavy ? AnyShapeStyle(.white.opacity(0.14)) : AnyShapeStyle(.quaternary))
      .frame(width: width, height: height)
      .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
  }
}

/// A section title and its subtitle, the size SectionHeader draws them.
struct SkeletonHeader: View {
  var titleWidth: CGFloat = 150
  var subtitleWidth: CGFloat? = 220

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      SkeletonLine(width: titleWidth, height: 22)
      if let subtitleWidth { SkeletonLine(width: subtitleWidth, height: 12) }
    }
    .padding(.vertical, 2)
  }
}

/// A card of a given height, the shape of cardStyle.
struct SkeletonCard: View {
  var height: CGFloat
  var cornerRadius: CGFloat = 24

  var body: some View {
    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
      .fill(Palette.card)
      .frame(height: height)
  }
}

/// A row inside a card: a logo tile, two lines, and a value on the right.
struct SkeletonRow: View {
  var body: some View {
    HStack(spacing: 14) {
      RoundedRectangle(cornerRadius: 11, style: .continuous).fill(.quaternary).frame(width: 40, height: 40)
      VStack(alignment: .leading, spacing: 8) {
        SkeletonLine(width: 70, height: 13)
        SkeletonLine(width: 120, height: 10)
      }
      Spacer()
      SkeletonLine(width: 60, height: 14)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
  }
}

/// The navy hero with a title, a big number, a change line, a chart's grid and the period pills.
struct SkeletonHero: View {
  var chartHeight: CGFloat = 230
  var showsPills = true
  var showsTiles = false

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(alignment: .leading, spacing: 10) {
        SkeletonLine(width: 110, height: 12, onNavy: true)
        SkeletonLine(width: 200, height: 34, onNavy: true)
        SkeletonLine(width: 130, height: 12, onNavy: true)
      }
      VStack(spacing: chartHeight / 4) {
        ForEach(0..<4, id: \.self) { _ in Rectangle().fill(.white.opacity(0.06)).frame(height: 1) }
      }
      .frame(height: chartHeight)
      if showsPills {
        Capsule().fill(.white.opacity(0.08)).frame(height: 50)
      }
      if showsTiles {
        HStack(spacing: 10) {
          ForEach(0..<3, id: \.self) { _ in
            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white.opacity(0.07)).frame(height: 84)
          }
        }
      }
    }
    .padding(20)
    .background(Brand.nightMiddle, in: .rect(cornerRadius: 28, style: .continuous))
  }
}

/// Text in the exact font of what will replace it, drawn as a placeholder bar: so an outline is always the height of the
/// real screen, on every device and at every text size, instead of bars guessed in points.
struct SkeletonText: View {
  var sample: String
  var font: Font

  init(_ sample: String, _ font: Font) {
    self.sample = sample
    self.font = font
  }

  var body: some View {
    Text(verbatim: sample)
      .font(font)
      .lineLimit(1)
      .redacted(reason: .placeholder)
  }
}

/// A navy chart's empty grid, the height of the chart that replaces it.
private struct SkeletonChartGrid: View {
  var height: CGFloat

  var body: some View {
    VStack(spacing: 0) {
      ForEach(0..<4, id: \.self) { index in
        if index > 0 { Spacer(minLength: 0) }
        Rectangle().fill(.white.opacity(0.06)).frame(height: 1)
      }
    }
    .frame(height: height)
  }
}

// MARK: - One placeholder per heavy screen, built from the screen's own pieces

/// Home's portfolio card, piece for piece: the greeting, the total, today's change, the chart, Dippy's line, the
/// period picker and the three figures, in HeroCard's own fonts and spacing.
struct HomeHeroSkeleton: View {
  @ScaledMetric(relativeTo: .largeTitle) private var valueSize = 40.0
  private static let stats = [
    HeroStat(value: "+000,00 €", label: "Today", systemImage: "sun.max.fill", tint: .white),
    HeroStat(value: "+00,0 %", label: "Total return", systemImage: "chart.line.uptrend.xyaxis", tint: .white),
    HeroStat(value: "000,00 €", label: "Dividends / yr", systemImage: "leaf.fill", tint: .white),
  ]

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(alignment: .leading, spacing: 6) {
        SkeletonText("Good morning, Alex", .subheadline.weight(.semibold))
        SkeletonText("00 000,00 €", .system(size: valueSize, weight: .bold, design: .rounded))
        SkeletonText("+0,0 % today", .subheadline.weight(.semibold))
      }
      SkeletonChartGrid(height: 190)
      Label("AMZN is just 2,3 % from your buy zone. Dippy has his eyes on it.", systemImage: "scope")
        .font(.footnote.weight(.semibold))
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
      PeriodPicker(period: .constant(.preset(.day)), presets: [.day, .week, .month, .threeMonths, .year, .fiveYears], earliest: .now)
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 10) {
          ForEach(Self.stats) { HeroStatTile(stat: $0) }
        }
        .fixedSize(horizontal: false, vertical: true)
        VStack(spacing: 0) {
          ForEach(Self.stats) { HeroStatRow(stat: $0) }
        }
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 16))
      }
    }
    .redacted(reason: .placeholder)
    .allowsHitTesting(false)
    .padding(20)
    .heroCardStyle()
  }
}

/// A stock's price card, piece for piece: where it trades, the price, the change, how fresh it is, the chart and the
/// period picker.
struct StockHeroSkeleton: View {
  @ScaledMetric(relativeTo: .largeTitle) private var priceSize = 40.0

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(alignment: .leading, spacing: 4) {
        SkeletonText("NasdaqGS · USD", .subheadline.weight(.semibold))
        SkeletonText("000,00 €", .system(size: priceSize, weight: .bold, design: .rounded))
        SkeletonText("+0,0 % today", .subheadline.weight(.semibold))
        SkeletonText("Updates every 15 minutes", .caption.weight(.semibold))
          .padding(.top, 2)
      }
      SkeletonChartGrid(height: 230)
      PeriodPicker(period: .constant(.preset(.day)), presets: [.day, .week, .month, .threeMonths, .year, .fiveYears], earliest: .now)
    }
    .redacted(reason: .placeholder)
    .allowsHitTesting(false)
    .padding(20)
    .heroCardStyle()
  }
}

/// A section title in SectionHeader's own fonts.
private struct SkeletonSectionHeader: View {
  var title: String
  var subtitle: String?

  var body: some View {
    SectionHeader(title: LocalizedStringKey(title), subtitle: subtitle.map { LocalizedStringKey($0) }) { EmptyView() }
      .redacted(reason: .placeholder)
  }
}

struct StockDetailSkeleton: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 28) {
      StockHeroSkeleton()
        .padding(.top, 8)
      VStack(alignment: .leading, spacing: 14) {
        SkeletonSectionHeader(title: "Your Plan", subtitle: "Everything Dippy watches on NVDA")
        SkeletonCard(height: 200)
      }
      VStack(alignment: .leading, spacing: 14) {
        SkeletonSectionHeader(title: "Your odds", subtitle: "How likely each zone is reached")
        SkeletonCard(height: 160)
      }
    }
  }
}

/// Home's outline while prices load: the portfolio card exactly as it will be, then a section.
struct HomeSkeleton: View {
  var body: some View {
    WideColumns(spacing: 32) {
      HomeHeroSkeleton()
    } trailing: {
      VStack(alignment: .leading, spacing: 14) {
        SkeletonSectionHeader(title: "Your Plans", subtitle: "Closest to triggering first")
        SkeletonCard(height: 120)
        SkeletonCard(height: 120)
      }
    }
  }
}

/// The Portfolio's outline: the same tiles, in the same grid and number, then Follow Live and the positions list.
struct PortfolioSkeleton: View {
  /// How many tiles the overview will show: four, plus realized gain and money-weighted return when there are sells
  /// and dated transactions.
  var tiles = 4
  var showsFollowLive = true
  var positions = 4

  var body: some View {
    VStack(alignment: .leading, spacing: 28) {
      TileGrid {
        ForEach(0..<tiles, id: \.self) { _ in
          StatTile(title: "Total value", value: "00 000,00 €", systemImage: "circle.fill", tint: .secondary, detail: "0 positions")
        }
      }
      .padding(.top, 8)
      if showsFollowLive {
        FollowLiveCard(subtitle: "Your portfolio on the Lock Screen and in the Dynamic Island", isOn: .constant(false))
      }
      VStack(alignment: .leading, spacing: 14) {
        SkeletonSectionHeader(title: "Positions")
        VStack(spacing: 0) {
          ForEach(0..<positions, id: \.self) { index in
            PositionRowSkeleton()
            if index < positions - 1 { Divider().padding(.leading, 66) }
          }
        }
        .cardStyle()
      }
    }
    .redacted(reason: .placeholder)
    .allowsHitTesting(false)
  }
}

/// One position row in PositionRow's own fonts: logo, ticker and today's move; value and total; the weight bar.
private struct PositionRowSkeleton: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .top, spacing: 12) {
        RoundedRectangle(cornerRadius: 11, style: .continuous).fill(.quaternary).frame(width: 40, height: 40)
        VStack(alignment: .leading, spacing: 3) {
          SkeletonText("AAPL", .headline)
          SkeletonText("+0,1 %", .caption.weight(.semibold))
        }
        Spacer(minLength: 8)
        VStack(alignment: .trailing, spacing: 3) {
          SkeletonText("00 000,00 €", .headline)
          SkeletonText("+0 000,00 € · +00,0 %", .caption.weight(.semibold))
        }
      }
      HStack(spacing: 10) {
        Capsule().fill(.quaternary).frame(height: 4)
        SkeletonText("00 × 000,00 € · 00 %", .caption)
      }
      .padding(.leading, 52)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
  }
}

/// You vs the Market, in its own readable column and padding: the benchmark menu, the verdict, the two figures, the
/// chart and the period picker; then the growth tiles.
struct MatchupSkeleton: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 28) {
      VStack(alignment: .leading, spacing: 16) {
        SkeletonText("vs S&P 500 (SPY)", .subheadline.weight(.semibold))
        VStack(alignment: .leading, spacing: 4) {
          SkeletonText("Behind S&P 500", .title.bold())
          SkeletonText("by 0,0 points over 12 months", .headline)
        }
        HStack(spacing: 10) {
          ForEach(0..<2, id: \.self) { _ in
            VStack(alignment: .leading, spacing: 4) {
              SkeletonText("S&P 500", .subheadline.weight(.semibold))
              SkeletonText("+0,0 %", .title3.bold())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(.white.opacity(0.08), in: .rect(cornerRadius: 14, style: .continuous))
          }
        }
        SkeletonChartGrid(height: 210)
        PeriodPicker(period: .constant(.preset(.year)), presets: [.week, .month, .threeMonths, .year, .fiveYears], earliest: .now)
      }
      .padding(18)
      .heroCardStyle()
      VStack(alignment: .leading, spacing: 14) {
        SkeletonSectionHeader(title: "If You'd Put In 10 000,00 €", subtitle: "Over 12 months, in your mix or in S&P 500")
        HStack(spacing: 12) {
          ForEach(0..<2, id: \.self) { _ in
            VStack(alignment: .leading, spacing: 6) {
              SkeletonText("Your mix", .subheadline.weight(.semibold))
              SkeletonText("00 000,00 €", .title2.bold())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .cardStyle()
          }
        }
      }
    }
    .redacted(reason: .placeholder)
    .allowsHitTesting(false)
    .padding(20)
    .dipwiseReadableColumn()
    .frame(maxWidth: .infinity)
  }
}

/// Insights in its own column and padding: the plan-health card in its own fonts, then the sections.
struct InsightsSkeleton: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 24) {
      HStack(spacing: 18) {
        Circle().stroke(.white.opacity(0.12), lineWidth: 10).frame(width: 92, height: 92)
        VStack(alignment: .leading, spacing: 6) {
          HStack(spacing: 2) {
            SkeletonText("Plan health", .title2.bold())
            Color.clear.frame(width: 28, height: 28)
          }
          Text("Every stock needs a buy zone, a sell zone, and protection.")
            .font(.subheadline)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .padding(20)
      .heroCardStyle()
      VStack(alignment: .leading, spacing: 14) {
        SkeletonSectionHeader(title: "Signals right now", subtitle: "What the indicators say about your stocks today")
        SkeletonCard(height: 240)
      }
      VStack(alignment: .leading, spacing: 14) {
        SkeletonSectionHeader(title: "Your alert toolkit", subtitle: "Active alerts by type")
        VStack(spacing: 10) {
          ForEach(0..<2, id: \.self) { _ in
            HStack(spacing: 10) {
              ForEach(0..<3, id: \.self) { _ in SkeletonCard(height: 70, cornerRadius: 16) }
            }
          }
        }
      }
    }
    .redacted(reason: .placeholder)
    .allowsHitTesting(false)
    .padding(20)
    .dipwiseReadableColumn()
    .frame(maxWidth: .infinity)
  }
}

struct InvestorSkeleton: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 20) {
      HStack(spacing: 16) {
        Circle().fill(.quaternary).frame(width: 72, height: 72)
        VStack(alignment: .leading, spacing: 10) {
          SkeletonLine(width: 120, height: 22)
          SkeletonLine(width: 150, height: 14)
        }
      }
      .padding(.top, 8)
      HStack(spacing: 10) {
        ForEach(0..<3, id: \.self) { _ in SkeletonCard(height: 70, cornerRadius: 16) }
      }
      SkeletonCard(height: 300)
    }
  }
}

/// The crowd report's outline: the stock's row in its own fonts, then its first three cards, titled like the real ones.
struct FlockDetailSkeleton: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 20) {
      HStack(spacing: 14) {
        RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.quaternary).frame(width: 50, height: 50)
        VStack(alignment: .leading, spacing: 2) {
          SkeletonText("NVIDIA Corporation", .headline)
          SkeletonText("000,00 € +0,0 %", .subheadline.weight(.semibold))
        }
      }
      .padding(.top, 8)
      card(title: "Who Owns It", height: 194)
      card(title: "When It Dips", height: 184)
      VStack(alignment: .leading, spacing: 14) {
        SkeletonText("Top Investors Holding It", .headline)
        ForEach(0..<4, id: \.self) { _ in
          HStack(spacing: 12) {
            Circle().fill(.quaternary).frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 2) {
              SkeletonText("Owl 0000", .headline)
              SkeletonText("0 % of their portfolio", .caption)
            }
            Spacer()
          }
        }
      }
      .padding(18)
      .frame(maxWidth: .infinity, alignment: .leading)
      .cardStyle()
    }
    .redacted(reason: .placeholder)
  }

  private func card(title: String, height: CGFloat) -> some View {
    SkeletonText(title, .headline)
      .padding(18)
      .frame(maxWidth: .infinity, minHeight: height, alignment: .topLeading)
      .cardStyle()
  }
}

// MARK: - Shimmer

extension View {
  /// A soft light sweeping across, so a placeholder reads as "loading", not "empty".
  func shimmering() -> some View { modifier(Shimmer()) }
}

private struct Shimmer: ViewModifier {
  @State private var phase: CGFloat = -1
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func body(content: Content) -> some View {
    content
      .overlay {
        if !reduceMotion {
          GeometryReader { geometry in
            LinearGradient(colors: [.clear, .white.opacity(0.10), .clear], startPoint: .leading, endPoint: .trailing)
              .frame(width: geometry.size.width * 0.5)
              .offset(x: phase * geometry.size.width * 1.5)
          }
          .allowsHitTesting(false)
          .blendMode(.plusLighter)
        }
      }
      .onAppear {
        guard !reduceMotion else { return }
        withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) { phase = 1 }
      }
  }
}
