import StoreKit
import SwiftUI

/// One name for things iPhone and Mac do differently, so shared screens read the same on both.
/// A sheet's close action, handed from inside its navigation stack up to the sheet's root, which draws the X.
struct SheetCloseAction {
  var run: () -> Void
}

struct SheetCloseKey: PreferenceKey {
  static let defaultValue: SheetCloseAction? = nil
  /// The innermost screen's close wins, so a screen pushed inside a sheet closes the way it should.
  static func reduce(value: inout SheetCloseAction?, nextValue: () -> SheetCloseAction?) {
    value = nextValue() ?? value
  }
}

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

  /// Every sheet's close X. On iPhone and iPad it's in the toolbar, where the system puts it. On the Mac it's the
  /// sheet's own round X in its top corner, with Esc: a toolbar Close there adds a system bar along the bottom that
  /// the Mac draws grey (white in light mode) until the sheet has finished sliding in, a stripe under the sheet.
  @ViewBuilder func dipwiseSheetClose(_ close: @escaping () -> Void) -> some View {
    #if os(macOS)
    // Handed up to the sheet's root, which draws it once in the title bar's row, leading, beside the title, where a
    // Mac puts a window's controls: never over what's in the sheet, and in the same spot on every sheet.
    preference(key: SheetCloseKey.self, value: SheetCloseAction(run: close))
    #else
    toolbar { ToolbarItem(placement: .cancellationAction) { Button(role: .close, action: close) } }
    #endif
  }

  /// A sheet's main button, like Save or Show. On iPhone and iPad it's in the toolbar's confirm spot. On the Mac it's
  /// the app's big button along the bottom of the sheet, in the sheet's own color, with Return, never a system bar.
  @ViewBuilder func dipwiseSheetConfirm(_ title: LocalizedStringKey, isDisabled: Bool = false, action: @escaping () -> Void) -> some View {
    #if os(macOS)
    safeAreaInset(edge: .bottom, spacing: 0) {
      SheetConfirmBar(title: title, isDisabled: isDisabled, action: action)
    }
    #else
    // While typing it's the checkmark that puts the keyboard away, like Notes.
    modifier(SheetConfirmButton(title: title, isDisabled: isDisabled, action: action))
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

extension ToolbarItemPlacement {
  /// A sheet's trailing end, for something that isn't a button, like the brief's streak: the confirm spot on iPhone
  /// and iPad, the top bar on the Mac, where the confirm spot would add a bar along the bottom.
  static var dipwiseSheetTrailing: ToolbarItemPlacement {
    #if os(macOS)
    .primaryAction
    #else
    .confirmationAction
    #endif
  }
}

/// The close X on a sheet that only sometimes has one.
struct OptionalSheetClose: ViewModifier {
  var isShown: Bool
  var close: () -> Void

  func body(content: Content) -> some View {
    if isShown { content.dipwiseSheetClose(close) } else { content }
  }
}

#if os(macOS)
/// The Mac's bar along the bottom of a sheet with its one main button, in the sheet's own color.
private struct SheetConfirmBar: View {
  var title: LocalizedStringKey
  var isDisabled: Bool
  var action: () -> Void
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.isNavySheet) private var isNavy

  var body: some View {
    Button(action: action) {
      Text(title).frame(maxWidth: .infinity)
    }
    .buttonStyle(.dipwisePrimary)
    .keyboardShortcut(.defaultAction)
    .disabled(isDisabled)
    .padding(.horizontal, 22)
    .padding(.vertical, 14)
    .frame(maxWidth: .infinity)
    .background(isNavy ? Brand.nightMiddle : (colorScheme == .dark ? Color("SheetBackground") : Color("CanvasBackground")))
  }
}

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
      // The X centers in the title bar's row of a sheet with a title, and sits in the corner of one without.
      .overlayPreferenceValue(SheetCloseKey.self, alignment: .topLeading) { close in
        if let close {
          DipwiseCloseButton(action: close.run)
            .padding(.leading, 10)
            .padding(.top, 9)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .ignoresSafeArea()
        }
      }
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
      // Dark inside, navy behind the title bar and the bar with Close too, in light mode as much as in dark. Painted
      // here, from the very first frame: the sheet around it only learns it's navy a moment later, through the
      // preference, and would show its light or dark canvas until then.
      self
        .environment(\.colorScheme, .dark)
        .environment(\.isNavySheet, true)
        .background { Brand.nightMiddle.ignoresSafeArea() }
        .containerBackground(Brand.nightMiddle, for: .window)
        .background(SheetWindowBackground(isNavy: true))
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
    static let navy = NSUserInterfaceItemIdentifier("dipwise.navySheet")
    static let backdropID = NSUserInterfaceItemIdentifier("dipwise.sheetBackdrop")

    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      paint()
      // SwiftUI builds the sheet's window, its title bar and the bar with Close bit by bit as the sheet slides in, each
      // with the system's own white or grey background. Painting on every frame of that first second catches each
      // piece the moment it appears, so the bar never shows white or grey before the sheet's color.
      guard window != nil else { return }
      let start = Date.now
      let timer = Timer(timeInterval: 1.0 / 120, repeats: true) { [weak self] timer in
        MainActor.assumeIsolated {
          guard let self, self.window != nil, Date.now.timeIntervalSince(start) < 1.2 else {
            timer.invalidate()
            return
          }
          self.paint()
        }
      }
      // In every run loop mode: while a sheet slides in, the Mac runs its animation outside the default mode.
      RunLoop.main.add(timer, forMode: .common)
    }

    func paint() {
      guard let window else { return }
      // Once a navy sheet has painted its window, the sheet around it never paints it back to the canvas color.
      if !isNavy && window.identifier == Self.navy { return }
      if isNavy {
        window.identifier = Self.navy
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
      backdrop(in: window)
    }

    /// The sheet's color as a plain layer right behind its content, covering the whole window, bars included. While
    /// a sheet slides in, the Mac shows its own grey or white material behind the bar with Close and keeps showing it
    /// for a moment whatever the window's color is; this layer sits above that material, so the bar is the sheet's
    /// color from the very first frame.
    private func backdrop(in window: NSWindow) {
      guard let content = window.contentView, let frame = content.superview else { return }
      let view = frame.subviews.first { $0.identifier == Self.backdropID } ?? {
        let view = NSView(frame: frame.bounds)
        view.identifier = Self.backdropID
        view.wantsLayer = true
        view.autoresizingMask = [.width, .height]
        frame.addSubview(view, positioned: .below, relativeTo: content)
        return view
      }()
      var color = window.backgroundColor.cgColor
      window.effectiveAppearance.performAsCurrentDrawingAppearance { color = window.backgroundColor.cgColor }
      view.layer?.backgroundColor = color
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
    // The same Liquid Glass circle as iPhone's X. A Mac glass button style would take the accent color, so the glass is
    // drawn directly and the X stays neutral.
    Button(role: .close, action: action) {
      Label("Close", systemImage: "xmark")
        .labelStyle(.iconOnly)
        .font(.body.weight(.semibold))
        .foregroundStyle(.primary)
        .frame(width: 30, height: 30)
        .contentShape(.circle)
        .glassEffect(.regular.interactive(), in: .circle)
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
