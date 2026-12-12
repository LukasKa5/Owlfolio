import SwiftUI

/// Builds a heavy screen only once it's on screen. The first frame is the screen's own layout without its text and
/// charts, so a push or a tab switch slides at full speed; the real content then fades in over it, in the same places,
/// the way Apple's own apps fill in after a transition. Each screen pays this once.
struct SmoothLoad<Content: View, Placeholder: View>: View {
  var delay: Duration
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
  init(delay: Duration = .milliseconds(280), isDataReady: Bool = true, placeholder: Placeholder,
       @ViewBuilder content: @escaping () -> Content) {
    self.delay = delay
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
      if isReady && (isDataReady || stopsWaiting) {
        content()
          .transition(.opacity)
      } else {
        ScrollView {
          placeholder()
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
            .dipwiseContentWidth()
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

// MARK: - One placeholder per heavy screen, laid out like the screen itself

struct StockDetailSkeleton: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 28) {
      SkeletonHero()
        .padding(.top, 8)
      VStack(alignment: .leading, spacing: 14) {
        SkeletonHeader(titleWidth: 120, subtitleWidth: 230)
        SkeletonCard(height: 200)
      }
      VStack(alignment: .leading, spacing: 14) {
        SkeletonHeader(titleWidth: 110, subtitleWidth: 180)
        SkeletonCard(height: 160)
      }
    }
  }
}

/// Home's outline while prices load: the navy portfolio card with its chart and tiles, then two sections.
struct HomeSkeleton: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 32) {
      SkeletonHero(chartHeight: 230, showsTiles: true)
      VStack(alignment: .leading, spacing: 14) {
        SkeletonHeader(titleWidth: 140, subtitleWidth: 220)
        SkeletonCard(height: 170)
        SkeletonCard(height: 170)
      }
    }
  }
}

struct PortfolioSkeleton: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 28) {
      LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
        ForEach(0..<4, id: \.self) { _ in SkeletonCard(height: 92, cornerRadius: 20) }
      }
      .padding(.top, 8)
      VStack(alignment: .leading, spacing: 14) {
        SkeletonHeader(titleWidth: 150, subtitleWidth: 230)
        SkeletonHero(chartHeight: 200)
      }
      VStack(alignment: .leading, spacing: 14) {
        SkeletonHeader(titleWidth: 200, subtitleWidth: nil)
        SkeletonHero(chartHeight: 96, showsPills: false)
      }
    }
  }
}

struct MatchupSkeleton: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 28) {
      VStack(alignment: .leading, spacing: 16) {
        SkeletonLine(width: 150, height: 14, onNavy: true)
        SkeletonLine(width: 240, height: 30, onNavy: true)
        SkeletonLine(width: 190, height: 16, onNavy: true)
        HStack(spacing: 10) {
          RoundedRectangle(cornerRadius: 14).fill(.white.opacity(0.08)).frame(height: 64)
          RoundedRectangle(cornerRadius: 14).fill(.white.opacity(0.08)).frame(height: 64)
        }
        Color.clear.frame(height: 210)
        Capsule().fill(.white.opacity(0.08)).frame(height: 50)
      }
      .padding(18)
      .background(Brand.nightMiddle, in: .rect(cornerRadius: 28, style: .continuous))
      VStack(alignment: .leading, spacing: 14) {
        SkeletonHeader(titleWidth: 140, subtitleWidth: 240)
        SkeletonCard(height: 260)
      }
    }
    .padding(.top, 8)
  }
}

struct InsightsSkeleton: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 24) {
      HStack(spacing: 18) {
        Circle().stroke(.white.opacity(0.12), lineWidth: 10).frame(width: 92, height: 92)
        VStack(alignment: .leading, spacing: 10) {
          SkeletonLine(width: 130, height: 22, onNavy: true)
          SkeletonLine(height: 12, onNavy: true)
          SkeletonLine(width: 140, height: 12, onNavy: true)
        }
      }
      .padding(20)
      .background(Brand.nightMiddle, in: .rect(cornerRadius: 28, style: .continuous))
      ForEach(0..<3, id: \.self) { _ in
        VStack(alignment: .leading, spacing: 14) {
          SkeletonHeader()
          SkeletonCard(height: 140)
        }
      }
    }
    .padding(.top, 20)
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

struct FlockDetailSkeleton: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 20) {
      HStack(spacing: 14) {
        RoundedRectangle(cornerRadius: 15, style: .continuous).fill(.quaternary).frame(width: 54, height: 54)
        VStack(alignment: .leading, spacing: 10) {
          SkeletonLine(width: 90, height: 20)
          SkeletonLine(width: 160, height: 12)
        }
      }
      .padding(.top, 8)
      SkeletonCard(height: 180)
      VStack(spacing: 0) {
        ForEach(0..<3, id: \.self) { _ in SkeletonRow() }
      }
      .background(Palette.card, in: .rect(cornerRadius: 24, style: .continuous))
      SkeletonCard(height: 160)
    }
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
