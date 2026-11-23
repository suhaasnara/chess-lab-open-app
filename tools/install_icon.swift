// Installs Suhaas's app icon (designed 22 Nov 2026; the SVG sources are in docs/icon/) from his 1024 px PNG export:
//
//   swift tools/install_icon.swift <export folder>     (holds think-ahead-icon-{default,dark,tinted}.png)
//
// The export's PNGs are fully opaque but carry an alpha channel, which App Store icons may not have. This redraws
// each one into an sRGB context with no alpha channel (same pixels) and writes:
//   iPhone AppIcon: AppIcon.png (default), AppIcon-dark.png, AppIcon-tinted.png (iOS 18 appearances)
//   watch AppIcon:  AppIcon.png (default; watchOS has one appearance and masks the icon to a circle)
// Then update tools/guard/assets.lock.
import AppKit

let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
guard CommandLine.arguments.count == 2 else { print("usage: swift tools/install_icon.swift <export folder>"); exit(2) }
let src = URL(fileURLWithPath: CommandLine.arguments[1])

func install(_ variant: String, to rel: String) {
    let file = src.appendingPathComponent("think-ahead-icon-\(variant).png")
    guard let data = try? Data(contentsOf: file), let rep = NSBitmapImageRep(data: data), let img = rep.cgImage,
          img.width == 1024, img.height == 1024 else { print("install_icon FAILED: \(file.path) (missing or not 1024 px)"); exit(1) }
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { exit(1) }   // no alpha channel
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
    let url = root.appendingPathComponent(rel)
    try! NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: url)
    print("  \(rel) (\(variant))")
}

print("App icon from \(src.path):")
let phone = "ios/App/App/Assets.xcassets/AppIcon.appiconset/"
install("default", to: phone + "AppIcon.png")
install("dark", to: phone + "AppIcon-dark.png")
install("tinted", to: phone + "AppIcon-tinted.png")
install("default", to: "ios/App/Watch/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
