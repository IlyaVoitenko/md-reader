import SwiftUI

/// Reading settings: theme, typeface and text size.
struct AppearancePopover: View {
    @Binding var theme: ReaderTheme
    @Binding var font: ReaderFont
    @Binding var size: Double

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
        }
        .padding(18)
        .frame(width: 340)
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
                    Circle().strokeBorder(Color.accentColor, lineWidth: isSelected ? 2 : 0)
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
