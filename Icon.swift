import AppKit

let dir = CommandLine.arguments[1]
for size in [16, 32, 128, 256, 512] {
  for scale in 1...2 {
    let n = size * scale
    let rep = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let box = NSRect(
      x: 0.09 * Double(n), y: 0.09 * Double(n), width: 0.82 * Double(n), height: 0.82 * Double(n))
    let r = 0.19 * Double(n)
    NSGradient(
      starting: NSColor(calibratedRed: 1, green: 0.65, blue: 0.18, alpha: 1),
      ending: NSColor(calibratedRed: 0.86, green: 0.25, blue: 0.04, alpha: 1))!.draw(
        in: NSBezierPath(roundedRect: box, xRadius: r, yRadius: r), angle: -90)
    let mug = NSImage(systemSymbolName: "mug.fill", accessibilityDescription: nil)!
      .withSymbolConfiguration(.init(paletteColors: [.white]))!
    let w = 0.54 * Double(n)
    let h = w * mug.size.height / mug.size.width
    mug.draw(in: NSRect(x: Double(n) * 0.24, y: (Double(n) - h) / 2, width: w, height: h))
    try rep.representation(using: .png, properties: [:])!.write(
      to: URL(fileURLWithPath: "\(dir)/icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"))
  }
}
