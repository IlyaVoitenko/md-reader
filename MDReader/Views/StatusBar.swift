import SwiftUI

/// Thin bar under the document with word count and reading time.
struct StatusBar: View {
    let stats: DocumentStats

    var body: some View {
        HStack(spacing: 14) {
            Text("^[\(stats.words) word](inflect: true)")
            Text("^[\(stats.characters) character](inflect: true)")
            Spacer()
            if stats.readingMinutes > 0 {
                Label("\(stats.readingMinutes) min read", systemImage: "clock")
            }
        }
        .font(.caption)
        .monospacedDigit()
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }
}
