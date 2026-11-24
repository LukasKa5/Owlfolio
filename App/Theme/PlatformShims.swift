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
  /// A sheet that's navy in dark mode and unchanged in light mode.
  func dipwiseSheet<Content: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Content) -> some View {
    sheet(isPresented: isPresented, onDismiss: onDismiss) { content().modifier(SheetSurface()).dipwiseGrabber() }
  }

  func dipwiseSheet<Item: Identifiable, Content: View>(item: Binding<Item?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (Item) -> Content) -> some View {
    sheet(item: item, onDismiss: onDismiss) { content($0).modifier(SheetSurface()).dipwiseGrabber() }
  }

  /// Text that shrinks to fit. The Mac shrinks such text even when it fits, so there it's shown full size whenever
  /// it fits and only shrinks when it really doesn't.
  @ViewBuilder func dipwiseScale(_ factor: CGFloat) -> some View {
    #if os(macOS)
    ViewThatFits(in: .horizontal) {
      self
      minimumScaleFactor(factor)
    }
    #else
    minimumScaleFactor(factor)
    #endif
  }

  /// Gives a sheet a size that suits a Mac window. iPhone and iPad sheets size themselves.
  @ViewBuilder func dipwiseMacSheet(width: CGFloat = 520, height: CGFloat = 640) -> some View {
    #if os(macOS)
    // The Mac's type runs a step larger than iPhone's, so its sheets get the room to match. One fixed size: the sheet
    // drops in at it and stays there, instead of growing and shrinking while its content loads and animates.
    frame(width: max(width * 1.1, 560), height: max(height * 1.1, 640))
    #else
    self
    #endif
  }

  /// Macs have no swipe to dismiss, so sheets without a toolbar get a close button there, and the Esc key.
  @ViewBuilder func dipwiseMacClose(_ close: @escaping () -> Void) -> some View {
    #if os(macOS)
    overlay(alignment: .topLeading) {
      DipwiseCloseButton(action: close)
        .padding(10)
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
    fullScreenCover(isPresented: isPresented, onDismiss: onDismiss, content: content)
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

extension EnvironmentValues {
  /// True inside a sheet, where the canvas turns navy in dark mode.
  @Entry var isSheetSurface = false
  /// True inside a sheet that's always navy, like the paywall and the Pro tours.
  @Entry var isNavySheet = false
}

extension View {
  /// A sheet's title bar in the sheet's own color on the Mac, instead of the system's grey. Applied inside the sheet's
  /// NavigationStack, the only place the Mac reads it from.
  @ViewBuilder func dipwiseSheetBars() -> some View {
    #if os(macOS)
    modifier(SheetBars())
    #else
    self
    #endif
  }
}

#if os(macOS)
private struct SheetBars: ViewModifier {
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.isNavySheet) private var isNavy

  func body(content: Content) -> some View {
    let color = isNavy ? Brand.nightMiddle : (colorScheme == .dark ? Color("SheetBackground") : Color("CanvasBackground"))
    content
      .toolbarBackground(color, for: .automatic)
      .toolbarBackgroundVisibility(.visible, for: .automatic)
  }
}
#endif

/// Set by a sheet that's always navy, so the Mac window around it paints the same navy behind its bars.
struct NavySheetPreference: PreferenceKey {
  static let defaultValue = false
  static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

private struct SheetSurface: ViewModifier {
  @Environment(\.colorScheme) private var colorScheme
  @State private var isNavy = false

  /// The sheet's one color, top to bottom: the navy of an always-navy sheet, otherwise navy in dark mode and the
  /// canvas in light.
  private var sheetColor: Color {
    isNavy ? Brand.nightMiddle : (colorScheme == .dark ? Color("SheetBackground") : Color("CanvasBackground"))
  }

  func body(content: Content) -> some View {
    surface(content)
      #if os(macOS)
      // A Mac sheet's title bar and its bar with Close and Save are the sheet's own color, never the system's grey or
      // a second shade: the sheet's color runs under both bars, which draw no background of their own.
      .background { sheetColor.ignoresSafeArea() }
      .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
      .containerBackground(sheetColor, for: .window)
      .background(SheetWindowBackground(isNavy: isNavy))
      .onPreferenceChange(NavySheetPreference.self) { isNavy = $0 }
      // Never smaller than a comfortable window, so lists and forms inside a sheet always have room to show. Only a
      // minimum: the sheet opens at its content's own size (`dipwiseMacSheet`), so nothing wider is ever cut off.
      .frame(minWidth: 560, minHeight: 640)
      .presentationSizing(.fitted)
      #endif
  }

  @ViewBuilder
  private func surface(_ content: Content) -> some View {
    if colorScheme == .dark {
      content
        .environment(\.isSheetSurface, true)
        .presentationBackground(Color("SheetBackground"))
    } else {
      content
        .environment(\.isSheetSurface, true)
    }
  }
}

/// The background behind cards: near-black in dark mode, navy when that's inside a sheet.
struct DipwiseCanvas: ShapeStyle {
  func resolve(in environment: EnvironmentValues) -> Color {
    environment.isSheetSurface && environment.colorScheme == .dark ? Color("SheetBackground") : Color("CanvasBackground")
  }
}

extension ContainerValues {
  /// A form row that draws its own background, like the Pro card, instead of sitting on a card row.
  @Entry var isBareFormRow = false
}

extension View {
  /// Takes a row out of the form's card look, on every platform.
  func dipwiseBareRow() -> some View {
    containerValue(\.isBareFormRow, true)
      .listRowBackground(Color.clear)
      .listRowInsets(EdgeInsets())
  }
}

extension View {
  /// On the Mac, a card that opens something lifts a little under the pointer, so the app feels alive to the mouse.
  @ViewBuilder func dipwiseHoverLift(cornerRadius: CGFloat = 24) -> some View {
    #if os(macOS)
    modifier(HoverLift(cornerRadius: cornerRadius))
    #else
    self
    #endif
  }

  /// Hides a sheet's grabber; the X in the sheet's top corner closes it, like every sheet in the app.
  @ViewBuilder func dipwiseGrabber() -> some View {
    #if os(iOS)
    modifier(SheetGrabber())
    #else
    self
    #endif
  }

  /// Sheets that are always navy, like the Pro demos and the paywall. On the Mac their window bars match too.
  @ViewBuilder func dipwiseNavySheet(_ isNavy: Bool = true) -> some View {
    #if os(iOS)
    // Dark inside, without preferredColorScheme: that would turn the sheet underneath dark too, rebuilding it and
    // throwing this sheet away. The system grabber would flip from black to white on navy, so this sheet draws its
    // own white one.
    if isNavy {
      self
        .modifier(SheetGrabber())
        .environment(\.colorScheme, .dark)
        // Navy all the way to the top edge, behind the handle and the title bar too, never the sheet's own black.
        .presentationBackground(Brand.nightMiddle)
        .toolbarBackground(Brand.nightMiddle, for: .navigationBar)
    } else {
      self
    }
    #elseif os(macOS)
    if isNavy {
      // Dark inside, navy behind the title bar and the bar with Close too, in light mode as much as in dark.
      self
        .environment(\.colorScheme, .dark)
        .environment(\.isNavySheet, true)
        .preference(key: NavySheetPreference.self, value: true)
    } else {
      self
    }
    #else
    self
    #endif
  }
}

#if os(iOS)
/// No grabber on any sheet: every sheet closes the same way, with the X in its top corner (or a swipe down).
private struct SheetGrabber: ViewModifier {
  func body(content: Content) -> some View {
    content.presentationDragIndicator(.hidden)
  }
}
#endif

#if os(macOS)
private struct HoverLift: ViewModifier {
  var cornerRadius: CGFloat
  @State private var isHovered = false

  func body(content: Content) -> some View {
    content
      .scaleEffect(isHovered ? 1.012 : 1)
      .shadow(color: .black.opacity(isHovered ? 0.14 : 0), radius: isHovered ? 14 : 0, y: isHovered ? 6 : 0)
      .onHover { hovering in withAnimation(.snappy(duration: 0.22)) { isHovered = hovering } }
  }
}
#endif

#if os(macOS)
/// Gives the sheet's window the sheet's own color: navy in dark mode, the app's canvas in light mode.
private struct SheetWindowBackground: NSViewRepresentable {
  var isNavy: Bool

  func makeNSView(context: Context) -> NSView { WindowPainter() }
  func updateNSView(_ nsView: NSView, context: Context) {
    guard let painter = nsView as? WindowPainter else { return }
    painter.isNavy = isNavy
    painter.paint()
  }

  private final class WindowPainter: NSView {
    var isNavy = false

    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      paint()
      // SwiftUI sets the sheet's window up after this view arrives, so paint again once it has.
      DispatchQueue.main.async { [weak self] in self?.paint() }
      // The toolbar arrives a moment later still, with its own title bar background.
      for delay in [0.25, 0.8] {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.paint() }
      }
    }

    func paint() {
      guard let window else { return }
      if isNavy {
        // An always-navy sheet: its bars and buttons drawn for dark, on the same navy as inside, in either mode.
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = NSColor(Brand.nightMiddle)
      } else {
        window.backgroundColor = NSColor(name: nil) { appearance in
          let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
          return NSColor(named: isDark ? "SheetBackground" : "CanvasBackground") ?? .windowBackgroundColor
        }
      }
      window.isOpaque = true
      // The title bar and the bar with Close and Save draw a grey material of their own; clear, they show the sheet's
      // color underneath, so the whole sheet is one color from top to bottom.
      window.titlebarAppearsTransparent = true
      if let frame = window.contentView?.superview { clearMaterials(in: frame) }
    }

    private func clearMaterials(in view: NSView) {
      for subview in view.subviews {
        if let material = subview as? NSVisualEffectView, !material.isDescendant(of: self) {
          material.state = .inactive
          material.material = .windowBackground
          material.isHidden = true
        }
        clearMaterials(in: subview)
      }
    }
  }
}
#endif

/// The one close button for sheets without a toolbar, drawn like the system's: an X in a circle in the top-leading
/// corner, where every sheet in Dipwise closes, with a 44-point hit area and Esc on a Mac. Sheets with a toolbar use
/// the system's own X in the same place, and a confirm button on the other side.
struct DipwiseCloseButton: View {
  var action: () -> Void

  /// The same X in a glass circle that every sheet's toolbar shows, so every close button in the app looks alike.
  /// Outside a toolbar the system's close button draws the word "Close", so the X is drawn explicitly.
  var body: some View {
    #if os(macOS)
    // A Mac glass button takes the accent color; the close button stays neutral, like a Mac sheet's own.
    Button(role: .close, action: action) {
      Label("Close", systemImage: "xmark")
        .labelStyle(.iconOnly)
        .font(.body.weight(.semibold))
        .foregroundStyle(.primary)
        .frame(width: 30, height: 30)
        .background(.regularMaterial, in: .circle)
        .contentShape(.circle)
    }
      .buttonStyle(.plain)
      .keyboardShortcut(.cancelAction)
    #else
    Button(role: .close, action: action) {
      Label("Close", systemImage: "xmark")
        .labelStyle(.iconOnly)
        .font(.body.weight(.semibold))
        .frame(width: 22, height: 22)
    }
      .buttonStyle(.glass)
      .buttonBorderShape(.circle)
      .controlSize(.large)
      .keyboardShortcut(.cancelAction)
    #endif
  }
}
