import AppKit
import SwiftUI
import Testing
@testable import MDReader

/// Themes, typefaces and the CSS variables handed to the preview.
struct ReaderStyleTests {
    static let palettes: [Palette] = [.paper, .parchment, .mist, .dusk, .night]

    // MARK: Themes

    @Test func autoFollowsTheSystemAppearance() {
        #expect(ReaderTheme.auto.palette(for: .light) == .paper)
        #expect(ReaderTheme.auto.palette(for: .dark) == .night)
        #expect(ReaderTheme.auto.colorScheme == nil)
    }

    @Test(arguments: ReaderTheme.allCases.filter { $0 != .auto })
    func fixedThemeIgnoresTheSystemAppearance(theme: ReaderTheme) {
        #expect(theme.palette(for: .light) == theme.palette(for: .dark))
    }

    @Test(arguments: ReaderTheme.allCases.filter { $0 != .auto })
    func windowAppearanceMatchesThePalette(theme: ReaderTheme) {
        let isDark = theme.palette(for: .light).isDark
        #expect(theme.colorScheme == (isDark ? .dark : .light))
    }

    @Test func autoUsesTheThemePickedForTheSystemMode() {
        #expect(ReaderTheme.auto.resolved(systemIsDark: false, light: .parchment, dark: .dusk) == .parchment)
        #expect(ReaderTheme.auto.resolved(systemIsDark: true, light: .parchment, dark: .dusk) == .dusk)
    }

    @Test func autoDefaultsToPaperAndNight() {
        #expect(ReaderTheme.auto.resolved(systemIsDark: false) == .paper)
        #expect(ReaderTheme.auto.resolved(systemIsDark: true) == .night)
    }

    @Test(arguments: ReaderTheme.allCases.filter { $0 != .auto })
    func fixedThemeIgnoresTheSystemMode(theme: ReaderTheme) {
        #expect(theme.resolved(systemIsDark: true, light: .mist, dark: .dusk) == theme)
        #expect(theme.resolved(systemIsDark: false, light: .mist, dark: .dusk) == theme)
    }

    /// A dark theme stored as the light choice, or Auto itself, must not be used.
    @Test func choiceThatDoesNotFitItsModeFallsBack() {
        #expect(ReaderTheme.auto.resolved(systemIsDark: false, light: .night, dark: .night) == .paper)
        #expect(ReaderTheme.auto.resolved(systemIsDark: true, light: .paper, dark: .paper) == .night)
        #expect(ReaderTheme.auto.resolved(systemIsDark: true, light: .auto, dark: .auto) == .night)
    }

    @Test func autoChoicesMatchTheirMode() {
        #expect(ReaderTheme.lightChoices.allSatisfy { $0.colorScheme == .light })
        #expect(ReaderTheme.darkChoices.allSatisfy { $0.colorScheme == .dark })
        #expect(Set(ReaderTheme.lightChoices + ReaderTheme.darkChoices + [.auto]) == Set(ReaderTheme.allCases))
    }

    @Test func themeTitlesAreUnique() {
        let titles = ReaderTheme.allCases.map(\.title)
        #expect(Set(titles).count == titles.count)
    }

    // MARK: Palettes

    @Test(arguments: palettes)
    func paletteColorsAreHex(palette: Palette) {
        let colors = [
            palette.background, palette.text, palette.secondary,
            palette.accent, palette.highlight, palette.code,
        ] + palette.spoken
        for color in colors {
            #expect(color.wholeMatch(of: /#[0-9A-Fa-f]{6}/) != nil, "\(color) is not #RRGGBB")
        }
    }

    @Test(arguments: palettes)
    func paletteHasThreeSpokenColors(palette: Palette) {
        #expect(palette.spoken.count == 3)
    }

    @Test(arguments: palettes)
    func backgroundBrightnessMatchesIsDark(palette: Palette) {
        let background = NSColor(hex: palette.background)
        let text = NSColor(hex: palette.text)
        #expect((background.brightnessComponent < text.brightnessComponent) == palette.isDark)
    }

    // MARK: CSS variables

    @Test func cssVariablesCarryThePalette() {
        let variables = ReaderStyle(palette: .parchment, font: .serif, size: 18).cssVariables
        #expect(variables["--bg"] == Palette.parchment.background)
        #expect(variables["--text"] == Palette.parchment.text)
        #expect(variables["--secondary"] == Palette.parchment.secondary)
        #expect(variables["--accent"] == Palette.parchment.accent)
        #expect(variables["--highlight"] == Palette.parchment.highlight)
        #expect(variables["--code"] == Palette.parchment.code)
    }

    @Test func cssVariablesCarryTheType() {
        let variables = ReaderStyle(palette: .paper, font: .sans, size: 20).cssVariables
        #expect(variables["--font"] == ReaderFont.sans.cssFamily)
        #expect(variables["--size"] == "20px")
        #expect(variables["--leading"] == "1.62")
    }

    @Test func gradientLineEndsWhereItStarts() {
        let style = ReaderStyle(palette: .night, font: .serif, size: 18)
        #expect(style.cssVariables["--spoken"] == "linear-gradient(90deg, #4DA3FF, #9A8CFF, #6FDCD0, #4DA3FF)")
    }

    @Test func plainLineUsesTheAccent() {
        let style = ReaderStyle(palette: .night, font: .serif, size: 18, usesGradientLine: false)
        #expect(style.cssVariables["--spoken"] == "linear-gradient(90deg, #4DA3FF, #4DA3FF)")
    }

    @Test func defaultSizeIsInRange() {
        #expect(ReaderStyle.sizeRange.contains(ReaderStyle.defaultSize))
    }

    // MARK: Typefaces

    @Test func serifAndMonoGetMoreLeadingThanSans() {
        #expect(ReaderFont.serif.lineHeight > ReaderFont.sans.lineHeight)
        #expect(ReaderFont.mono.lineHeight > ReaderFont.sans.lineHeight)
    }

    // MARK: Colors

    @Test func colorFromHex() throws {
        let color = try #require(NSColor(hex: "#FF8000").usingColorSpace(.sRGB))
        #expect(color.redComponent == 1)
        #expect(abs(color.greenComponent - 128.0 / 255) < 0.001)
        #expect(color.blueComponent == 0)
        #expect(color.alphaComponent == 1)
    }

    @Test func malformedHexIsBlack() throws {
        let color = try #require(NSColor(hex: "#nothex").usingColorSpace(.sRGB))
        #expect(color.redComponent == 0)
        #expect(color.greenComponent == 0)
        #expect(color.blueComponent == 0)
    }
}

/// How strongly the theme color covers the Liquid Glass background.
struct PageBackgroundTests {
    @Test func clearerGlassHasLessTint() {
        #expect(PageBackground.tintOpacity(for: 1) < PageBackground.tintOpacity(for: 0))
    }

    @Test func tintStaysReadableAtBothEnds() {
        #expect(abs(PageBackground.tintOpacity(for: 0) - 0.9) < 0.0001)
        #expect(abs(PageBackground.tintOpacity(for: 1) - 0.3) < 0.0001)
    }

    @Test func valuesOutsideTheRangeAreClamped() {
        #expect(PageBackground.tintOpacity(for: -3) == PageBackground.tintOpacity(for: 0))
        #expect(PageBackground.tintOpacity(for: 7) == PageBackground.tintOpacity(for: 1))
    }
}
