import Foundation
import Observation

/// The documents opened lately, newest first, remembered between launches
/// as file paths. Shared by every window.
@MainActor
@Observable
final class RecentFiles {
    static let shared = RecentFiles()
    static let limit = 20
    private static let defaultsKey = "recentFiles"

    private(set) var urls: [URL]

    private init() {
        let paths = UserDefaults.standard.stringArray(forKey: Self.defaultsKey) ?? []
        urls = paths.map { URL(fileURLWithPath: $0) }
    }

    /// Records that `url` was just opened.
    func note(_ url: URL) {
        save(Self.list(adding: url.standardizedFileURL.path, to: urls.map(\.path)))
    }

    func remove(_ url: URL) {
        save(urls.map(\.path).filter { $0 != url.path })
    }

    private func save(_ paths: [String]) {
        guard paths != urls.map(\.path) else { return }
        urls = paths.map { URL(fileURLWithPath: $0) }
        UserDefaults.standard.set(paths, forKey: Self.defaultsKey)
    }

    /// `paths` with `path` moved or added to the front, cut to `limit`.
    nonisolated static func list(adding path: String, to paths: [String], limit: Int = RecentFiles.limit) -> [String] {
        Array(([path] + paths.filter { $0 != path }).prefix(limit))
    }
}
