import Foundation
import Testing
@testable import MDReader

/// Two of these tests write the same preference, so they run one at a time.
@Suite(.serialized)
struct ViewModeTests {
    @Test func readShowsOnlyThePreview() {
        #expect(!ViewMode.read.showsEditor)
        #expect(ViewMode.read.showsPreview)
    }

    @Test func splitShowsBoth() {
        #expect(ViewMode.split.showsEditor)
        #expect(ViewMode.split.showsPreview)
    }

    @Test func editShowsOnlyTheEditor() {
        #expect(ViewMode.edit.showsEditor)
        #expect(!ViewMode.edit.showsPreview)
    }

    @Test func titlesAndSymbolsAreUnique() {
        #expect(Set(ViewMode.allCases.map(\.title)).count == ViewMode.allCases.count)
        #expect(Set(ViewMode.allCases.map(\.symbol)).count == ViewMode.allCases.count)
    }

    /// Writes to the app's real preferences, so the value found there is put back.
    @Test func preferredModeIsRemembered() {
        let saved = ViewMode.preferred
        defer { ViewMode.preferred = saved }

        ViewMode.preferred = .split
        #expect(ViewMode.preferred == .split)
        ViewMode.preferred = .edit
        #expect(ViewMode.preferred == .edit)
    }

    @Test func unknownStoredModeFallsBackToRead() {
        let key = "preferredViewMode"
        let saved = UserDefaults.standard.string(forKey: key)
        defer { UserDefaults.standard.set(saved, forKey: key) }

        UserDefaults.standard.set("sideways", forKey: key)
        #expect(ViewMode.preferred == .read)
    }
}
