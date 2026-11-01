// Renders the SF Symbols the Mac screenshots need into Raw/.  Usage: swift mac_symbols.swift Marketing/ScreenshotStudio/Raw
import AppKit

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for name in ["house", "list.bullet", "bell", "gearshape", "person.3", "plus", "arrow.up.right", "wifi", "battery.100", "command"] {
    let configuration = NSImage.SymbolConfiguration(pointSize: 96, weight: .medium)
    guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(configuration),
          let tiff = symbol.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) else { continue }
    try png.write(to: folder.appending(path: "symbol-\(name.replacingOccurrences(of: ".", with: "-")).png"))
}
