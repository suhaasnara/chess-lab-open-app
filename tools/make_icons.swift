// Stage 0's placeholder app icon and launch image, generated (docs/04-stage0-plan.md PR 13):
// Chess Lab Open's cburnett white knight (Lichess, GPLv2+; build/open/site/assets/pieces/cburnett/wN.svg from the
// pinned Open) on the app's navy (#13284a, the site's theme-color and the app's backgroundColor).
//
//   swift tools/make_icons.swift        (on a Mac, after tools/fetch_open.py; then update tools/guard/assets.lock)
//
// Writes opaque PNGs (App Store icons may not have transparency): the iPhone icon, the watch icon (the knight smaller,
// since watchOS cuts the icon to a circle), and the launch image. The final icon comes in Stage 1.
import AppKit

let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
let svg = root.appendingPathComponent("build/open/site/assets/pieces/cburnett/wN.svg")
guard let knight = NSImage(contentsOf: svg) else { print("make_icons FAILED: no \(svg.path); run tools/fetch_open.py"); exit(1) }

func render(size: Int, knightShare: CGFloat, to rel: String) {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { exit(1) }   // no alpha channel
    ctx.setFillColor(CGColor(srgbRed: 0x13 / 255.0, green: 0x28 / 255.0, blue: 0x4a / 255.0, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
    let k = CGFloat(size) * knightShare, o = (CGFloat(size) - k) / 2
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    knight.draw(in: NSRect(x: o, y: o, width: k, height: k))
    NSGraphicsContext.restoreGraphicsState()
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    let url = root.appendingPathComponent(rel)
    try! FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try! rep.representation(using: .png, properties: [:])!.write(to: url)
    print("  \(rel) (\(size) px)")
}

print("Placeholder icons from cburnett wN.svg:")
render(size: 1024, knightShare: 0.78, to: "ios/App/App/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
render(size: 1024, knightShare: 0.62, to: "ios/App/Watch/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
render(size: 2732, knightShare: 0.16, to: "ios/App/App/Assets.xcassets/Splash.imageset/splash.png")
