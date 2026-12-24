import AppKit
import SwiftUI

/// Shows an Apple Intelligence summary of the document.
struct SummaryPopover: View {
    let text: String

    private enum Phase {
        case working
        case done(String)
        case failed(String)
    }

    @State private var phase: Phase = .working

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Summary", systemImage: "sparkles")
                .font(.headline)

            switch phase {
            case .working:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Reading the document…")
                        .foregroundStyle(.secondary)
                }
            case .done(let summary):
                Text(summary)
                    .font(.system(.body, design: .serif))
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button("Copy Summary", systemImage: "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(summary, forType: .string)
                }
                .controlSize(.small)
            case .failed(let message):
                Text(message)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .frame(width: 380, alignment: .leading)
        .task { await summarize() }
    }

    private func summarize() async {
        if let reason = Summarizer.unavailableReason {
            phase = .failed(reason)
            return
        }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            phase = .failed("There is nothing to summarize yet.")
            return
        }
        do {
            phase = .done(try await Summarizer.summarize(text))
        } catch is CancellationError {
            // The popover was closed.
        } catch {
            phase = .failed("The summary could not be made. \(error.localizedDescription)")
        }
    }
}
