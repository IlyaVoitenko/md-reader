import SwiftUI

/// Sidebar listing the document's headings.
struct OutlineView: View {
    let items: [OutlineItem]
    let onSelect: (OutlineItem) -> Void

    @State private var selection: OutlineItem.ID?

    var body: some View {
        Group {
            if items.isEmpty {
                ContentUnavailableView(
                    "No Headings",
                    systemImage: "list.bullet.indent",
                    description: Text("Headings in the document appear here.")
                )
            } else {
                List(items, selection: $selection) { item in
                    Text(item.title)
                        .font(item.level == 1 ? .body.weight(.semibold) : .body)
                        .foregroundStyle(item.level > 2 ? .secondary : .primary)
                        .lineLimit(2)
                        .padding(.leading, CGFloat(item.level - minLevel) * 12)
                        .tag(item.id)
                }
                .listStyle(.sidebar)
            }
        }
        .onChange(of: selection) { _, newValue in
            if let item = items.first(where: { $0.id == newValue }) {
                onSelect(item)
            }
        }
    }

    private var minLevel: Int {
        items.map(\.level).min() ?? 1
    }
}
