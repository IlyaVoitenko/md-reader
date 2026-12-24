import AppKit
import SwiftUI

/// What sits behind the text: the theme's solid color, or translucent glass
/// that lets the desktop show through, tinted with the theme's color.
struct PageBackground: View {
    let palette: Palette
    let isGlass: Bool

    /// How much of the theme color covers the glass. Enough to keep the
    /// text readable over a busy wallpaper.
    static let tintOpacity = 0.58

    var body: some View {
        if isGlass {
            ZStack {
                BehindWindowBlur()
                Color(hex: palette.background).opacity(Self.tintOpacity)
            }
            .ignoresSafeArea()
        } else {
            Color(hex: palette.background)
                .ignoresSafeArea()
        }
    }
}

/// Blurs whatever is behind the window.
private struct BehindWindowBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
