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
    let isDark: Bool

    static let paper = Palette(
        background: "#FFFFFF", text: "#1C1C1E", secondary: "#6C6C74",
        accent: "#2B4DE0", highlight: "#FFE873", code: "#1A7F5A", isDark: false
    )
    static let parchment = Palette(
        background: "#F6EEDD", text: "#3A2E20", secondary: "#7D6E5A",
        accent: "#9A4A12", highlight: "#F2D27A", code: "#5E7320", isDark: false
    )
    static let mist = Palette(
        background: "#ECEFF4", text: "#1F2733", secondary: "#5F6B7A",
        accent: "#2B4DE0", highlight: "#FFE477", code: "#1A7F5A", isDark: false
    )
    static let dusk = Palette(
        background: "#1D2233", text: "#DDE2F0", secondary: "#8F98B0",
        accent: "#9DB0FF", highlight: "#5F5320", code: "#8FD4B0", isDark: true
    )
    static let night = Palette(
        background: "#151517", text: "#E8E8EC", secondary: "#8E8E96",
        accent: "#9DB0FF", highlight: "#5A4F1E", code: "#8FD4B0", isDark: true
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

    /// CSS custom properties consumed by `preview.css`.
    var cssVariables: [String: String] {
        [
            "--bg": palette.background,
            "--text": palette.text,
            "--secondary": palette.secondary,
            "--accent": palette.accent,
            "--highlight": palette.highlight,
            "--code": palette.code,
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
