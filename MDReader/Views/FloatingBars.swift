import SwiftUI

/// Find field shown over the reading view.
struct FindBar: View {
    @Binding var text: String
    let notFound: Bool
    let onFind: (_ backwards: Bool) -> Void
    let onClose: () -> Void

    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Find in document", text: $text)
                .textFieldStyle(.plain)
                .frame(width: 190)
                .focused($isFocused)
                .onSubmit { onFind(false) }
            if notFound {
                Text("Not found")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button("Previous Match", systemImage: "chevron.up") { onFind(true) }
            Button("Next Match", systemImage: "chevron.down") { onFind(false) }
            Button("Close", systemImage: "xmark") { onClose() }
                .keyboardShortcut(.cancelAction)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .floatingGlass()
        .onAppear { isFocused = true }
    }
}

/// Playback controls shown while the document is being read aloud.
struct SpeechBar: View {
    @Bindable var speech: SpeechController

    var body: some View {
        HStack(spacing: 14) {
            Button("Previous Paragraph", systemImage: "backward.fill") { speech.previousParagraph() }
                .help("Previous paragraph")
            Button("Previous Sentence", systemImage: "backward.end.fill") { speech.previous() }
                .help("Previous sentence")
            Button(
                speech.state == .paused ? "Continue" : "Pause",
                systemImage: speech.state == .paused ? "play.fill" : "pause.fill"
            ) {
                speech.togglePause()
            }
            .font(.title3)
            .frame(width: 22)
            Button("Next Sentence", systemImage: "forward.end.fill") { speech.next() }
                .help("Next sentence")
            Button("Next Paragraph", systemImage: "forward.fill") { speech.nextParagraph() }
                .help("Next paragraph")

            Divider().frame(height: 16)

            Menu {
                Picker("Speed", selection: $speech.speed) {
                    ForEach(SpeechController.speeds, id: \.self) { speed in
                        Text(Self.label(for: speed)).tag(speed)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                Text(Self.label(for: speech.speed))
                    .monospacedDigit()
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Reading speed")

            Button("Stop", systemImage: "xmark") { speech.stop() }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .floatingGlass()
    }

    private static func label(for speed: Double) -> String {
        "\(speed.formatted(.number.precision(.fractionLength(0...2))))×"
    }
}

extension View {
    /// Capsule of Liquid Glass for controls that float over the document;
    /// a blurred material on systems before macOS 26.
    @ViewBuilder
    func floatingGlass() -> some View {
        if #available(macOS 26.0, *) {
            glassEffect(.regular, in: .capsule)
        } else {
            background(.regularMaterial, in: Capsule())
                .overlay { Capsule().strokeBorder(.primary.opacity(0.08)) }
                .shadow(color: .black.opacity(0.14), radius: 12, y: 4)
        }
    }
}
