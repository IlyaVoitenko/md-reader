import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Sidebar with two lists: the document's headings, and the other Markdown
/// files in the same folder.
struct SidebarView: View {
    let outline: [OutlineItem]
    let activeHeading: OutlineItem.ID?
    let fileURL: URL?
    let onSelect: (OutlineItem) -> Void

    private enum Tab: String {
        case outline, files
    }

    @AppStorage("sidebarTab") private var tab: Tab = .outline
    @State private var files: [URL] = []

    var body: some View {
        VStack(spacing: 0) {
            Picker("Sidebar", selection: $tab) {
                Label("Outline", systemImage: "list.bullet.indent").tag(Tab.outline)
                Label("Folder", systemImage: "folder").tag(Tab.files)
            }
            .pickerStyle(.segmented)
            .labelStyle(.iconOnly)
            .labelsHidden()
            .padding(.horizontal, 12)
            .padding(.bottom, 8)

            switch tab {
            case .outline: outlineList
            case .files: fileList
            }
        }
        .task(id: fileURL) { files = Self.markdownFiles(nextTo: fileURL) }
    }

    // MARK: Outline

    @ViewBuilder
    private var outlineList: some View {
        if outline.isEmpty {
            ContentUnavailableView(
                "No Headings",
                systemImage: "list.bullet.indent",
                description: Text("Headings in the document appear here.")
            )
        } else {
            ScrollViewReader { proxy in
                List(outline) { item in
                    Button {
                        onSelect(item)
                    } label: {
                        OutlineRow(item: item, isActive: item.id == activeHeading, indent: item.level - minLevel)
                    }
                    .buttonStyle(.plain)
                    .id(item.id)
                }
                .listStyle(.sidebar)
                .onChange(of: activeHeading) { _, heading in
                    guard let heading else { return }
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo(heading)
                    }
                }
            }
        }
    }

    private var minLevel: Int {
        outline.map(\.level).min() ?? 1
    }

    // MARK: Files

    @ViewBuilder
    private var fileList: some View {
        if fileURL == nil {
            ContentUnavailableView(
                "Not Saved Yet",
                systemImage: "folder",
                description: Text("Save the document to see the other Markdown files in its folder.")
            )
        } else {
            List(files, id: \.self) { file in
                let isCurrent = file.standardizedFileURL == fileURL?.standardizedFileURL
                Button {
                    guard !isCurrent else { return }
                    NSDocumentController.shared.openDocument(withContentsOf: file, display: true) { _, _, _ in }
                } label: {
                    Label(file.deletingPathExtension().lastPathComponent, systemImage: "doc.text")
                        .fontWeight(isCurrent ? .semibold : .regular)
                        .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(file.lastPathComponent)
            }
            .listStyle(.sidebar)
        }
    }

    /// Markdown files in the same folder as `fileURL`, sorted the way Finder sorts.
    static func markdownFiles(nextTo fileURL: URL?) -> [URL] {
        guard let folder = fileURL?.deletingLastPathComponent() else { return [] }
        let contents = (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )) ?? []
        return contents
            .filter { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .markdown) == true }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }
}

private struct OutlineRow: View {
    let item: OutlineItem
    let isActive: Bool
    let indent: Int

    var body: some View {
        HStack(spacing: 8) {
            // Marks the section the reader is in.
            Capsule()
                .fill(.tint)
                .frame(width: 3, height: 14)
                .opacity(isActive ? 1 : 0)

            Text(item.title)
                .fontWeight(isActive || item.level == 1 ? .semibold : .regular)
                .foregroundStyle(foreground)
                .lineLimit(2)
                .padding(.leading, CGFloat(indent) * 12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .animation(.easeOut(duration: 0.15), value: isActive)
    }

    private var foreground: AnyShapeStyle {
        if isActive { return AnyShapeStyle(.tint) }
        return item.level > 2 ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary)
    }
}
