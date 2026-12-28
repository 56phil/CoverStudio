import Foundation

/// The covers opened recently, most recent first, kept in user defaults.
///
/// One remembered path is enough to reopen the last book at launch; this list is for
/// the case the app is built around — a shelf of books, each revised a few times.
enum RecentCoverFiles {
    static let limit = 10
    static let defaultsKey = "recentCoverFiles"

    /// Stored paths, newest first, with files that have since been deleted dropped.
    static func load(from defaults: UserDefaults = .standard) -> [String] {
        let stored = defaults.stringArray(forKey: defaultsKey) ?? []
        let existing = stored.filter { FileManager.default.fileExists(atPath: $0) }
        if existing != stored {
            save(existing, to: defaults)
        }
        return existing
    }

    static func save(_ paths: [String], to defaults: UserDefaults = .standard) {
        defaults.set(paths, forKey: defaultsKey)
    }

    /// The list with `path` first: no duplicates, capped at `limit`.
    static func adding(_ path: String, to paths: [String]) -> [String] {
        Array(([path] + paths.filter { $0 != path }).prefix(limit))
    }
}
