import SwiftUI

/*
 The watch's colours: Chess Lab Open's tokens (site/shared/theme.css, colour direction A), so the watch and the iPhone
 app's page read as one product. The watch is always dark, so these are the site's dark-theme values; the board's
 colours are the same everywhere because the wood is. Brought over from the private watch app (import_private_swift.py).
 Right and wrong differ in lightness as well as hue (teal and orange, after Okabe and Ito), and a wrong move also gets a
 ✗ on its square, so the verdict never rests on colour alone. The asset catalogue's AccentColor is the same blue.
*/
enum Palette {
    static let accent = Color(hex: 0x9fc2f2)        // --accent: links, focus (the Crown outline), the current move
    static let accentSolid = Color(hex: 0x2f5590)   // --accent-solid: the Next pill and Next buttons (white text 7.4:1)
    static let onAccent = Color.white               // --on-accent
    static let success = Color(hex: 0x7fd6c8)       // --success: Solved
    static let warn = Color(hex: 0xe8cc66)          // --warn: not on the first try
    static let error = Color(hex: 0xf59e7e)         // --error: Try again

    // the board (--sq-*: Lichess's own highlights; --sq-bad and --mark-bad for a wrong move)
    static let lastMove = Color(red: 155 / 255, green: 199 / 255, blue: 0).opacity(0.41)
    static let picked = Color(red: 20 / 255, green: 85 / 255, blue: 30 / 255).opacity(0.5)
    static let dot = Color(red: 20 / 255, green: 85 / 255, blue: 30 / 255).opacity(0.5)
    static let wrongSquare = Color(red: 240 / 255, green: 120 / 255, blue: 30 / 255).opacity(0.62)
    static let wrongMark = Color(hex: 0xa64b00)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xff) / 255, green: Double((hex >> 8) & 0xff) / 255, blue: Double(hex & 0xff) / 255)
    }
}
