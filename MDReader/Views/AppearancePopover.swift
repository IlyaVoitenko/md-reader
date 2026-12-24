import SwiftUI

/// Reading settings: theme, typeface and text size.
struct AppearancePopover: View {
    @Binding var theme: ReaderTheme
    @Binding var autoLightTheme: ReaderTheme
    @Binding var autoDarkTheme: ReaderTheme
    @Binding var font: ReaderFont
    @Binding var size: Double
    @Binding var usesGradientLine: Bool
    @Binding var usesGlassBackground: Bool
    @Binding var glassTransparency: Double
    @Binding var keepsAwake: Bool
    /// Colors of the theme in use, for the line previews.
    let palette: Palette

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(ReaderTheme.allCases) { option in
                    ThemeSwatch(theme: option, isSelected: option == theme) {
                        theme = option
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            if theme == .auto {
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                    GridRow {
                        Label("Light Mode", systemImage: "sun.max")
                        autoPicker("Theme in Light Mode", selection: $autoLightTheme, choices: ReaderTheme.lightChoices)
                    }
                    GridRow {
                        Label("Dark Mode", systemImage: "moon")
                        autoPicker("Theme in Dark Mode", selection: $autoDarkTheme, choices: ReaderTheme.darkChoices)
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .help("Auto follows the Mac's appearance and uses these two themes")
            }

            Picker("Typeface", selection: $font) {
                ForEach(ReaderFont.allCases) { option in
                    Text(option.title)
                        .font(.system(.body, design: option.design))
                        .tag(option)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            HStack(spacing: 10) {
                Image(systemName: "textformat.size.smaller")
                Slider(value: $size, in: ReaderStyle.sizeRange, step: 1) {
                    Text("Text Size")
                }
                .labelsHidden()
                Image(systemName: "textformat.size.larger")
            }
            .foregroundStyle(.secondary)

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Text("Background")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    OptionCard(
                        title: "Solid",
                        palette: palette,
                        isGlass: false,
                        isSelected: !usesGlassBackground
                    ) {
                        usesGlassBackground = false
                    }
                    OptionCard(
                        title: "Liquid Glass",
                        palette: palette,
                        isGlass: true,
                        isSelected: usesGlassBackground
                    ) {
                        usesGlassBackground = true
                    }
                }
                if usesGlassBackground {
                    HStack(spacing: 10) {
                        Image(systemName: "circle.fill")
                        Slider(value: $glassTransparency, in: 0...1) {
                            Text("Glass Transparency")
                        }
                        .labelsHidden()
                        Image(systemName: "circle.dotted")
                    }
                    .foregroundStyle(.secondary)
                    .help("How see-through the glass is")
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Line under the word being read aloud")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    OptionCard(
                        title: "Gradient",
                        palette: palette,
                        isGlass: usesGlassBackground,
                        lineColors: palette.spoken,
                        isSelected: usesGradientLine
                    ) {
                        usesGradientLine = true
                    }
                    OptionCard(
                        title: "Plain",
                        palette: palette,
                        isGlass: usesGlassBackground,
                        lineColors: [palette.accent],
                        isSelected: !usesGradientLine
                    ) {
                        usesGradientLine = false
                    }
                }
            }

            Toggle(isOn: $keepsAwake) {
                Text("Keep Mac awake while reading aloud")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
            .controlSize(.small)
        }
        .padding(18)
        .frame(width: 340)
    }
}

private extension AppearancePopover {
    func autoPicker(_ title: String, selection: Binding<ReaderTheme>, choices: [ReaderTheme]) -> some View {
        Picker(title, selection: selection) {
            ForEach(choices) { choice in
                Text(choice.title).tag(choice)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }
}

private struct ThemeSwatch: View {
    let theme: ReaderTheme
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    Circle().fill(fill)
                    Circle().strokeBorder(.primary.opacity(0.12), lineWidth: 1)
                    Text("Aa")
                        .font(.system(size: 14, weight: .semibold, design: .serif))
                        .foregroundStyle(ink)
                }
                .frame(width: 38, height: 38)
                .padding(3)
                .overlay {
                    Circle().strokeBorder(Color.accentColor, lineWidth: isSelected ? 1 : 0)
                }

                Text(theme.title)
                    .font(.caption2)
                    .foregroundStyle(isSelected ? .primary : .secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(theme.title) theme")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Auto is drawn half light, half dark.
    private var fill: AnyShapeStyle {
        guard theme == .auto else {
            return AnyShapeStyle(Color(hex: theme.palette(for: .light).background))
        }
        return AnyShapeStyle(
            LinearGradient(
                stops: [
                    .init(color: Color(hex: Palette.paper.background), location: 0.5),
                    .init(color: Color(hex: Palette.night.background), location: 0.5),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    private var ink: Color {
        theme == .auto ? Color(hex: "#8A8A90") : Color(hex: theme.palette(for: .light).text)
    }
}

/// A selectable sample: a word on the page background it stands for,
/// optionally with the read-aloud line under it.
private struct OptionCard: View {
    let title: String
    let palette: Palette
    /// Draws the card as glass instead of the theme's solid color.
    let isGlass: Bool
    /// Colors of the line under the word; `nil` for no line.
    var lineColors: [String]?
    let isSelected: Bool
    let action: () -> Void

    private let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .medium, design: .serif))
                    .foregroundStyle(isGlass ? AnyShapeStyle(.primary) : AnyShapeStyle(Color(hex: palette.text)))
                if let lineColors {
                    Capsule()
                        .fill(LinearGradient(colors: gradient(lineColors), startPoint: .leading, endPoint: .trailing))
                        .frame(width: 58, height: 3)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .background { cardBackground }
            .overlay {
                shape.strokeBorder(
                    isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary.opacity(0.12)),
                    lineWidth: 1
                )
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var cardBackground: some View {
        if !isGlass {
            shape.fill(Color(hex: palette.background))
        } else if #available(macOS 26.0, *) {
            Color.clear.glassEffect(.regular.tint(Color(hex: palette.background).opacity(0.35)), in: shape)
        } else {
            shape.fill(.ultraThinMaterial)
        }
    }

    /// A gradient needs two stops, so a single color is repeated.
    private func gradient(_ colors: [String]) -> [Color] {
        (colors.count > 1 ? colors : colors + colors).map { Color(hex: $0) }
    }
}
