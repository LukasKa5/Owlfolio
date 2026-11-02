import StoreKit
import SwiftUI

/// One name for things iPhone and Mac do differently, so shared screens read the same on both.
extension ToolbarItemPlacement {
  static var dipwiseLeading: ToolbarItemPlacement {
    #if os(iOS)
    .topBarLeading
    #else
    .navigation
    #endif
  }
  static var dipwiseTrailing: ToolbarItemPlacement {
    #if os(iOS)
    .topBarTrailing
    #else
    .primaryAction
    #endif
  }
}

extension SearchFieldPlacement {
  static var dipwiseDrawer: SearchFieldPlacement {
    #if os(iOS)
    .navigationBarDrawer(displayMode: .always)
    #else
    .automatic
    #endif
  }
}

extension View {
  /// Every sheet in Dipwise is the same navy, whatever the system appearance.
  func dipwiseSheet<Content: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Content) -> some View {
    sheet(isPresented: isPresented, onDismiss: onDismiss) { content().modifier(NavySheet()) }
  }

  func dipwiseSheet<Item: Identifiable, Content: View>(item: Binding<Item?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (Item) -> Content) -> some View {
    sheet(item: item, onDismiss: onDismiss) { content($0).modifier(NavySheet()) }
  }

  /// Gives a sheet a size that suits a Mac window. iPhone and iPad sheets size themselves.
  @ViewBuilder func dipwiseMacSheet(width: CGFloat = 520, height: CGFloat = 640) -> some View {
    #if os(macOS)
    frame(minWidth: width, idealWidth: width, minHeight: height, idealHeight: height)
    #else
    self
    #endif
  }

  /// Macs have no swipe to dismiss, so sheets without a toolbar get a close button there, and the Esc key.
  @ViewBuilder func dipwiseMacClose(_ close: @escaping () -> Void) -> some View {
    #if os(macOS)
    overlay(alignment: .topTrailing) {
      Button("Close", systemImage: "xmark", action: close)
        .labelStyle(.iconOnly)
        .font(.headline)
        .foregroundStyle(Palette.secondaryText)
        .frame(width: 36, height: 36)
        .background(.quaternary, in: .circle)
        .contentShape(.circle)
        .buttonStyle(.plain)
        .keyboardShortcut(.cancelAction)
        .padding(12)
    }
    #else
    self
    #endif
  }

  /// A bare icon button: without this the Mac draws a tinted box around it.
  @ViewBuilder func dipwiseIconButton() -> some View {
    #if os(macOS)
    buttonStyle(.plain)
    #else
    self
    #endif
  }

  /// Keeps a number at full size: the Mac otherwise shrinks text marked as scalable even when there's room.
  @ViewBuilder func dipwiseFullSize() -> some View {
    #if os(macOS)
    fixedSize(horizontal: true, vertical: false)
    #else
    self
    #endif
  }

  @ViewBuilder
  func dipwiseGroupedList() -> some View {
    #if os(iOS)
    listStyle(.insetGrouped)
    #else
    listStyle(.inset)
    #endif
  }

  func dipwiseCover<Content: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Content) -> some View {
    #if os(iOS)
    fullScreenCover(isPresented: isPresented, onDismiss: onDismiss) {
      content()
        .environment(\.colorScheme, .dark)
        .background(Brand.nightMiddle.ignoresSafeArea())
    }
    #else
    dipwiseSheet(isPresented: isPresented, onDismiss: onDismiss, content: content)
    #endif
  }

  @ViewBuilder
  func dipwiseStatusBarHidden(_ hidden: Bool = true) -> some View {
    #if os(iOS)
    statusBarHidden(hidden)
    #else
    self
    #endif
  }

  @ViewBuilder
  func dipwiseManageSubscriptions(isPresented: Binding<Bool>) -> some View {
    #if os(iOS)
    manageSubscriptionsSheet(isPresented: isPresented)
    #else
    onChange(of: isPresented.wrappedValue) { _, shown in
      guard shown else { return }
      isPresented.wrappedValue = false
      if let url = URL(string: "https://apps.apple.com/account/subscriptions") { NSWorkspace.shared.open(url) }
    }
    #endif
  }
}

@MainActor
extension ImageRenderer {
  /// The rendered view as PNG data.
  var dipwisePNG: Data? {
    #if os(iOS)
    uiImage?.pngData()
    #else
    nsImage?.tiffRepresentation.flatMap { NSBitmapImageRep(data: $0)?.representation(using: .png, properties: [:]) }
    #endif
  }
}

#if os(macOS)
import AppKit

typealias PlatformImage = NSImage

extension NSImage {
  var cgImage: CGImage? { cgImage(forProposedRect: nil, context: nil, hints: nil) }
}

extension Image {
  init(platformImage: NSImage) { self.init(nsImage: platformImage) }
}

/// iOS modifiers that mean nothing on the Mac, so shared screens read the same on both.
enum MacIgnoredKeyboard { case decimalPad, numberPad, emailAddress, asciiCapable, URL, `default` }
enum MacIgnoredCapitalization { case never, characters, words, sentences }
enum MacIgnoredTitleMode { case inline, large, automatic }

extension View {
  func keyboardType(_ type: MacIgnoredKeyboard) -> some View { self }
  func textInputAutocapitalization(_ mode: MacIgnoredCapitalization?) -> some View { self }
  func navigationBarTitleDisplayMode(_ mode: MacIgnoredTitleMode) -> some View { self }
}

/// Mac stand-ins for iPhone-only services.
final class WatchSync {
  static let shared = WatchSync()
  func activate() {}
}

@MainActor
enum ZoneActivityManager {
  static var isEnabled: Bool { false }
  static func isFollowing(_ symbol: String) -> Bool { false }
  static func start(symbol: String, rule: AlertRule, quote: Quote) throws {}
  static func stop(symbol: String) async {}
  static func update(holdings: [Holding], quotes: [String: Quote]) async {}
}

@MainActor
enum PortfolioActivityManager {
  static var isFollowing: Bool { false }
  static func start(_ summary: PortfolioSummary, format: (Double) -> String) throws {}
  static func stop() async {}
  static func update(_ summary: PortfolioSummary, format: (Double) -> String) async {}
}
#else
import UIKit

typealias PlatformImage = UIImage

extension Image {
  init(platformImage: UIImage) { self.init(uiImage: platformImage) }
}
#endif

/// The look shared by every sheet.
private struct NavySheet: ViewModifier {
  func body(content: Content) -> some View {
    content
      .environment(\.colorScheme, .dark)
      .presentationBackground(Brand.nightMiddle)
      #if os(macOS)
      // A Mac sheet's title and button bars come from its window, which needs telling too.
      .preferredColorScheme(.dark)
      .toolbarBackground(Brand.nightMiddle, for: .windowToolbar)
      #endif
  }
}
