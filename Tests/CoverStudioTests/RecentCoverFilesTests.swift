import XCTest

@testable import CoverStudio

final class RecentCoverFilesTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var directory: URL!

    override func setUpWithError() throws {
        suiteName = "RecentCoverFilesTests-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(suiteName, isDirectory: true)
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true)
        try super.setUpWithError()
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: directory)
        try super.tearDownWithError()
    }

    func testAddingPutsTheNewestFirstWithoutDuplicates() {
        let first = makeFile("a.md")
        let second = makeFile("b.md")
        var paths: [String] = []

        paths = RecentCoverFiles.adding(first, to: paths)
        paths = RecentCoverFiles.adding(second, to: paths)
        paths = RecentCoverFiles.adding(first, to: paths)

        XCTAssertEqual(paths, [first, second])
    }

    func testTheListIsCapped() {
        var paths: [String] = []
        for index in 0..<(RecentCoverFiles.limit + 3) {
            paths = RecentCoverFiles.adding(makeFile("book-\(index).md"), to: paths)
        }

        XCTAssertEqual(paths.count, RecentCoverFiles.limit)
        XCTAssertEqual(paths.count, 10)
    }

    /// A deleted book must not sit in the menu as a dead entry.
    func testLoadingDropsFilesThatAreGone() throws {
        let kept = makeFile("kept.md")
        let removed = makeFile("removed.md")
        RecentCoverFiles.save([kept, removed], to: defaults)
        try FileManager.default.removeItem(atPath: removed)

        XCTAssertEqual(RecentCoverFiles.load(from: defaults), [kept])
        XCTAssertEqual(
            defaults.stringArray(forKey: RecentCoverFiles.defaultsKey), [kept],
            "the pruned list is written back")
    }

    func testSavingAndLoadingRoundTrips() {
        let paths = [makeFile("x.md"), makeFile("y.md")]
        RecentCoverFiles.save(paths, to: defaults)
        XCTAssertEqual(RecentCoverFiles.load(from: defaults), paths)
    }

    private func makeFile(_ name: String) -> String {
        let url = directory.appendingPathComponent(name)
        FileManager.default.createFile(atPath: url.path, contents: Data("---\n---\n".utf8))
        return url.path
    }
}
