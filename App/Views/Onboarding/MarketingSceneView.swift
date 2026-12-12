#if DEBUG
import SwiftUI

/// Development only: shows the intro's Home Screen or lock screen full size, so App Store screenshots
/// can be captured from the same views. Launch with `-marketingScene home-widgets` or `-marketingScene lock`, or
/// `-marketingScene watch` to render the Apple Watch pages and Dippy at high resolution.
struct MarketingSceneView: View {
  var scene: String

  @State private var model = OnboardingModel()
  @State private var isReady = false

  static var requestedScene: String? {
    let arguments = ProcessInfo.processInfo.arguments
    guard let index = arguments.firstIndex(of: "-marketingScene"), arguments.indices.contains(index + 1) else { return nil }
    return arguments[index + 1]
  }

  /// Dippy in several poses on pure green, so the screenshot compositor can cut him out.
  private var owls: some View {
    let poses: [(blink: Double, look: CGSize, rightEye: Double)] = [
      (0, .zero, 0),
      (0, CGSize(width: -1, height: 0), 0),
      (0, CGSize(width: 0.3, height: -0.9), 0),
      (1, .zero, 1),
      (1, .zero, 0),
      (0, CGSize(width: 1, height: 0.2), 0),
    ]
    return ZStack {
      Color(red: 0, green: 1, blue: 0)
      LazyVGrid(columns: [GridItem(.fixed(200)), GridItem(.fixed(200))], spacing: 40) {
        ForEach(poses.indices, id: \.self) { index in
          let pose = poses[index]
          OwlMark(blink: pose.blink, lookOffset: pose.look, rightEyeOpen: pose.rightEye)
            .frame(width: 170, height: 196)
            .frame(width: 200, height: 250)
        }
      }
    }
  }

  var body: some View {
    Group {
      if scene == "owls" {
        owls
      } else if scene == "crowd" {
        NavigationStack { FlockDetailView(symbol: "NVDA").dipwiseHomeScreens() }
      } else if scene == "live-activity" {
        #if os(iOS)
        VStack {
          PortfolioActivityView(state: .init(value: "$122,064.60", dayAmount: "+$554.13", dayChange: 0.0046, mover: "META +2.6%",
                                             closestPlan: "AMZN 3.6%", nextDividend: "KO Nov 14", updatedAt: .now))
            .background(Glance.background, in: .rect(cornerRadius: 22))
            .frame(width: 370)
            .padding(.top, 200)
          Spacer()
        }
        #endif
      } else if scene == "desk-guide" {
        DeskPoseGuide()
      } else if scene == "help" {
        HelpSheet(topic: .category(.momentum), isNavy: true)
      } else if scene == "help-light" {
        HelpSheet(topic: .category(.momentum), isNavy: false)
      } else if scene == "matchup-card" {
        NavigationStack {
          ScrollView { MatchupSummaryCard().padding(20) }
            .background(Palette.canvas)
        }
      } else if scene == "matchup" {
        NavigationStack { MarketMatchupView() }
      } else if scene == "market-board" {
        NavigationStack {
          ScrollView {
            MarketBoard(heldSymbols: []) {}
              .padding(20)
          }
          .background(Palette.canvas)
          .navigationTitle("Owlfolio")
        }
      } else if scene == "email-sign-in" {
        CreateAccountView()
      } else if scene == "paywall" {
        PaywallView()
      } else if scene == "pro-welcome" {
        ProWelcomeView {}
      } else if let feature = LockedFeature(rawValue: scene.replacingOccurrences(of: "tour-", with: "")) {
        ProFeatureTour(feature: feature)
      } else if scene == "duo-render" {
        // The 3D iPhone Duo standing as a tent, written to Documents as a transparent PNG for the App Store images.
        DuoTent3D(open: 1, turn: 16, width: 300)
          .task {
            let renderer = ImageRenderer(content: DuoTent3D(open: 1, turn: 16, width: 300).padding(.vertical, 40).padding(.horizontal, 110))
            renderer.scale = 6
            #if os(iOS)
            if let data = renderer.uiImage?.pngData(),
               let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
              try? data.write(to: folder.appending(path: "duo-tent-3d.png"))
            }
            #endif
          }
      } else if scene == "wardrobe" {
        // Every outfit on Dippy at once, for checking the drawings.
        ScrollView {
          LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 10) {
            ForEach(DippyOutfit.allCases) { outfit in
              VStack(spacing: 2) {
                OwlMark().environment(\.dippyOutfit, outfit).frame(width: 84, height: 96)
                Text(outfit.title).font(.caption2).lineLimit(1)
              }
            }
          }
          .padding(.top, 50)
        }
        .background(Palette.canvas)
      } else if scene == "flag" {
        ZStack {
          Rectangle().fill(Palette.canvas)
          LivelyOwl(mood: .calm, greeting: .wave)
            .environment(\.dippyOutfit, .flagSK)
            .frame(width: 200, height: 230)
        }
      } else if scene == "profile" {
        NavigationStack { ProfileView() }
      } else if scene == "home-widgets" {
        MarketingHomeScreen()
      } else if scene.hasPrefix("widget-solo") {
        // `-marketingScene widget-solo-portfolio` (or -nvda, -plans, -portfolio-large): one widget alone on white,
        // big and without a shadow, for cutting out for the App Store images.
        MarketingHomeScreen(solo: String(scene.dropFirst("widget-solo-".count)))
      } else if isReady {
        if scene == "widget-large" {
          ZStack {
            DeviceFinish.wallpaper
            VStack(spacing: 30) {
              PortfolioWidgetView(entry: PortfolioEntry(date: .now, portfolio: model.samplePortfolio, closest: model.sampleStatuses.first,
                                                        movers: (model.previewSymbols.compactMap { model.quotes[$0] }).sorted { abs($0.change) > abs($1.change) }), previewFamily: .systemLarge)
                .padding(16)
                .frame(width: 364, height: 382)
                .background(Brand.nightMiddle, in: .rect(cornerRadius: 24, style: .continuous))
              PlansWidgetView(entry: PlansEntry(date: .now, statuses: model.sampleStatuses), previewFamily: .systemLarge)
                .padding(16)
                .frame(width: 364, height: 382)
                .background(Brand.nightMiddle, in: .rect(cornerRadius: 24, style: .continuous))
            }
          }
        } else if scene == "web-renders" {
          WebRenders(model: model)
        } else if scene == "widget-gallery" {
          WidgetGallery(model: model)
        } else if scene == "watch" {
          MarketingRenders(model: model)
        } else if scene == "lock" {
          NotifyStep(model: model, showsScreenOnly: true)
        } else {
          WidgetShowcaseStep(model: model, showsScreenOnly: true)
        }
      } else {
        Brand.nightMiddle
      }
    }
    .ignoresSafeArea()
    // The Home Screen keeps its real status bar, in white on the wallpaper.
    .dipwiseStatusBarHidden(scene != "home-widgets" && scene != "profile" && scene != "pro-welcome")
    .preferredColorScheme(scene == "profile" ? .light : nil)
    .task {
      await model.loadQuotes()
      for symbol in ["NVDA", "MSFT", "AAPL"] { model.toggle(symbol) }
      if scene == "widget-gallery" { for symbol in ["AMZN", "TSLA"] { model.toggle(symbol) } }
      model.prepareZone()
      isReady = true
    }
  }
}
#endif
