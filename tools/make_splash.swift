// The launch image: his icon's shield (docs/icon/think-ahead-icon-default.svg) centred on the icon's dark brown
// (#1B130C), so the launch screen matches the app icon. Until 22 Nov 2026 this was make_icons.swift, which drew the
// Stage 0 placeholder (a cburnett knight on navy) for the icons and this image.
//
//   swift tools/make_splash.swift        (on a Mac; then update tools/guard/assets.lock)
//
// LaunchScreen.storyboard shows the image aspect-fill over the same brown, so every screen shape and orientation
// gets a brown screen with the shield in the middle. Opaque PNG, no alpha channel.
import AppKit

let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
let svg = root.appendingPathComponent("docs/icon/think-ahead-icon-default.svg")
guard let icon = NSImage(contentsOf: svg) else { print("make_splash FAILED: can't read \(svg.path)"); exit(1) }

let size = 2732                      // the largest iPad screen side, in pixels
let shieldShare: CGFloat = 0.17      // the shield's width as a share of the image (the shield is 640/1024 of the icon)
let iconSide = CGFloat(size) * shieldShare / (640.0 / 1024.0)

let cs = CGColorSpace(name: CGColorSpace.sRGB)!
guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { exit(1) }   // no alpha channel
ctx.setFillColor(CGColor(srgbRed: 0x1B / 255.0, green: 0x13 / 255.0, blue: 0x0C / 255.0, alpha: 1))
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
// The icon's own background is the same brown, so drawing the whole icon leaves only the shield visible.
let o = (CGFloat(size) - iconSide) / 2
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
icon.draw(in: NSRect(x: o, y: o, width: iconSide, height: iconSide))
NSGraphicsContext.restoreGraphicsState()

let rel = "ios/App/App/Assets.xcassets/Splash.imageset/splash.png"
try! NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
    .write(to: root.appendingPathComponent(rel))
print("Launch image: \(rel) (\(size) px, shield \(Int(CGFloat(size) * shieldShare)) px wide)")
