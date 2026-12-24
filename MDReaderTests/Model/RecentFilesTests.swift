import Testing
@testable import MDReader

/// `RecentFiles.list(adding:to:limit:)`: the order and length of the list.
/// Saving to preferences is not covered.
struct RecentFilesTests {
    @Test func newFileGoesFirst() {
        #expect(RecentFiles.list(adding: "/c.md", to: ["/a.md", "/b.md"]) == ["/c.md", "/a.md", "/b.md"])
    }

    @Test func firstFileStartsTheList() {
        #expect(RecentFiles.list(adding: "/a.md", to: []) == ["/a.md"])
    }

    @Test func reopenedFileMovesToTheFrontWithoutDuplicates() {
        #expect(RecentFiles.list(adding: "/b.md", to: ["/a.md", "/b.md", "/c.md"]) == ["/b.md", "/a.md", "/c.md"])
    }

    @Test func openingTheNewestAgainChangesNothing() {
        let paths = ["/a.md", "/b.md"]
        #expect(RecentFiles.list(adding: "/a.md", to: paths) == paths)
    }

    @Test func oldestFilesDropOffPastTheLimit() {
        #expect(RecentFiles.list(adding: "/d.md", to: ["/a.md", "/b.md", "/c.md"], limit: 3) == ["/d.md", "/a.md", "/b.md"])
    }

    @Test func listNeverGrowsPastTheDefaultLimit() {
        var paths: [String] = []
        for number in 0..<(RecentFiles.limit + 10) {
            paths = RecentFiles.list(adding: "/\(number).md", to: paths)
        }
        #expect(paths.count == RecentFiles.limit)
        #expect(paths.first == "/\(RecentFiles.limit + 9).md")
    }

    @Test func samePathInDifferentCaseIsADifferentFile() {
        #expect(RecentFiles.list(adding: "/A.md", to: ["/a.md"]) == ["/A.md", "/a.md"])
    }

    @Test func customLimitOfZeroReturnsNoFiles() {
        #expect(RecentFiles.list(adding: "/a.md", to: ["/b.md"], limit: 0).isEmpty)
    }

    @Test func duplicateIsRemovedBeforeTheLimitIsApplied() {
        let result = RecentFiles.list(
            adding: "/c.md",
            to: ["/a.md", "/b.md", "/c.md", "/d.md"],
            limit: 3
        )
        #expect(result == ["/c.md", "/a.md", "/b.md"])
    }
}
