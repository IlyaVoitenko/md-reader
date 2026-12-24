import AppKit
import SwiftUI

/// Colors of one reading theme, as `#RRGGBB` strings so the same values
/// drive the native views and the preview's CSS.
struct Palette: Equatable {
    let background: String
    let text: String
    let secondary: String
    let accent: String
    /// Marker-pen color used for selection and hovered links.
    let highlight: String
    /// Strings and numbers in code.
    let code: String
    /// Neighboring hues that shimmer under the word being read aloud.
    /// Light themes use deeper tones; dark themes use lighter, softer ones.
    let spoken: [String]
    let isDark: Bool

    static let paper = Palette(
        background: "#FFFFFF", text: "#1C1C1E", secondary: "#6C6C74",
        accent: "#2B4DE0", highlight: "#FFE873", code: "#1A7F5A",
        spoken: ["#2F5BEA", "#7A5AF0", "#1FA8C9"], isDark: false
    )
    static let parchment = Palette(
        background: "#F6EEDD", text: "#3A2E20", secondary: "#7D6E5A",
        accent: "#9A4A12", highlight: "#F2D27A", code: "#5E7320",
        spoken: ["#B8501A", "#D9922B", "#B4536B"], isDark: false
    )
    static let mist = Palette(
        background: "#ECEFF4", text: "#1F2733", secondary: "#5F6B7A",
        accent: "#2B4DE0", highlight: "#FFE477", code: "#1A7F5A",
        spoken: ["#2B4DE0", "#6B58E0", "#1B98AD"], isDark: false
    )
    static let dusk = Palette(
        background: "#1D2233", text: "#DDE2F0", secondary: "#8F98B0",
        accent: "#6FB4FF", highlight: "#5F5320", code: "#8FD4B0",
        spoken: ["#6FB4FF", "#A99CFF", "#86DCE6"], isDark: true
    )
    static let night = Palette(
        background: "#151517", text: "#E8E8EC", secondary: "#8E8E96",
        accent: "#4DA3FF", highlight: "#5A4F1E", code: "#8FD4B0",
        spoken: ["#4DA3FF", "#9A8CFF", "#6FDCD0"], isDark: true
    )
}

enum ReaderTheme: String, CaseIterable, Identifiable {
    case auto, paper, parchment, mist, dusk, night

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: "Auto"
        case .paper: "Paper"
        case .parchment: "Sepia"
        case .mist: "Mist"
        case .dusk: "Dusk"
        case .night: "Night"
        }
    }

    /// Themes Auto can use while the system is in Light Mode.
    static let lightChoices: [ReaderTheme] = [.paper, .parchment, .mist]
    /// Themes Auto can use while the system is in Dark Mode.
    static let darkChoices: [ReaderTheme] = [.dusk, .night]

    /// The theme actually shown: `auto` becomes `light` or `dark` depending
    /// on the system; any other theme is itself. A choice that does not fit
    /// its mode falls back to Paper or Night.
    func resolved(systemIsDark: Bool, light: ReaderTheme = .paper, dark: ReaderTheme = .night) -> ReaderTheme {
        guard self == .auto else { return self }
        if systemIsDark {
            return Self.darkChoices.contains(dark) ? dark : .night
        }
        return Self.lightChoices.contains(light) ? light : .paper
    }

    /// `auto` follows the system appearance: Paper in light, Night in dark.
    func palette(for scheme: ColorScheme) -> Palette {
        switch self {
        case .auto: scheme == .dark ? .night : .paper
        case .paper: .paper
        case .parchment: .parchment
        case .mist: .mist
        case .dusk: .dusk
        case .night: .night
        }
    }

    /// The window appearance this theme needs, or `nil` to follow the system.
    var colorScheme: ColorScheme? {
        switch self {
        case .auto: nil
        case .paper, .parchment, .mist: .light
        case .dusk, .night: .dark
        }
    }
}

enum ReaderFont: String, CaseIterable, Identifiable {
    case serif, sans, mono

    var id: String { rawValue }

    var title: String {
        switch self {
        case .serif: "Serif"
        case .sans: "Sans"
        case .mono: "Mono"
        }
    }

    var cssFamily: String {
        switch self {
        case .serif: "ui-serif, \"New York\", Georgia, serif"
        case .sans: "-apple-system, BlinkMacSystemFont, \"Helvetica Neue\", sans-serif"
        case .mono: "ui-monospace, \"SF Mono\", Menlo, monospace"
        }
    }

    /// Serif and mono text needs a little more room between lines.
    var lineHeight: Double {
        self == .sans ? 1.62 : 1.7
    }

    var design: Font.Design {
        switch self {
        case .serif: .serif
        case .sans: .default
        case .mono: .monospaced
        }
    }
}

/// Everything the reading and editing views need to draw themselves.
struct ReaderStyle: Equatable {
    static let sizeRange: ClosedRange<Double> = 14...24
    static let defaultSize: Double = 18

    var palette: Palette
    var font: ReaderFont
    var size: Double
    /// Whether the line under the spoken word uses the theme's gradient
    /// or a single color, the theme's accent.
    var usesGradientLine = true
    /// Whether the page is translucent glass over the desktop instead of
    /// the theme's solid background.
    var usesGlassBackground = false

    /// The spoken-word colors as a gradient that ends where it starts, so
    /// it can slide sideways forever without a visible seam.
    private var spokenGradient: String {
        let colors = usesGradientLine ? palette.spoken : [palette.accent]
        let stops = colors + [colors.first ?? palette.accent]
        return "linear-gradient(90deg, \(stops.joined(separator: ", ")))"
    }

    /// CSS custom properties consumed by `preview.css`.
    var cssVariables: [String: String] {
        [
            "--bg": palette.background,
            "--text": palette.text,
            "--secondary": palette.secondary,
            "--accent": palette.accent,
            "--highlight": palette.highlight,
            "--code": palette.code,
            "--spoken": spokenGradient,
            "--font": font.cssFamily,
            "--size": "\(Int(size))px",
            "--leading": "\(font.lineHeight)",
        ]
    }
}

extension NSColor {
    /// Creates a color from `#RRGGBB`.
    convenience init(hex: String) {
        let value = UInt32(hex.dropFirst(), radix: 16) ?? 0
        self.init(
            srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension Color {
    init(hex: String) {
        self.init(nsColor: NSColor(hex: hex))
    }
}
