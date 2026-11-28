import AppKit
import Foundation

// Reuse an Apple system symbol for the desktop icon; no third-party artwork.
let directory = CommandLine.arguments[1]
let symbol = NSImage(systemSymbolName: "leaf.fill", accessibilityDescription: nil)!
for size in [16, 32, 64, 128, 256, 512, 1024] {
  let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
  let side = CGFloat(size)
  let background = NSRect(x: side * 0.08, y: side * 0.08, width: side * 0.84, height: side * 0.84)
  NSColor(calibratedRed: 0.10, green: 0.42, blue: 0.38, alpha: 1).setFill()
  NSBezierPath(roundedRect: background, xRadius: side * 0.19, yRadius: side * 0.19).fill()
  let leaf = symbol.withSymbolConfiguration(NSImage.SymbolConfiguration(paletteColors: [.white]))!
  leaf.draw(in: NSRect(x: side * 0.24, y: side * 0.24, width: side * 0.52, height: side * 0.52))
  NSGraphicsContext.restoreGraphicsState()
  let png = bitmap.representation(using: .png, properties: [:])!
  try png.write(to: URL(fileURLWithPath: directory).appendingPathComponent("app_icon_\(size).png"))
}
