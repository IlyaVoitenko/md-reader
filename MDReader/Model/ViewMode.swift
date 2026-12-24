import Foundation

enum ViewMode: String, CaseIterable, Identifiable {
    case read
    case split
    case edit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .read: "Read"
        case .split: "Split"
        case .edit: "Edit"
        }
    }

    var symbol: String {
        switch self {
        case .read: "book"
        case .split: "rectangle.split.2x1"
        case .edit: "square.and.pencil"
        }
    }

    var showsEditor: Bool { self != .read }
    var showsPreview: Bool { self != .edit }

    private static let defaultsKey = "preferredViewMode"

    /// The mode new windows open in; remembers the last mode the user picked.
    static var preferred: ViewMode {
        get {
            UserDefaults.standard.string(forKey: defaultsKey).flatMap(ViewMode.init) ?? .read
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey)
        }
    }
}
