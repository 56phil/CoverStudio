import Foundation
import UniformTypeIdentifiers
import Yams

struct ProjectManager {
    static let coverContentTypes: [UTType] = [
        UTType(filenameExtension: "md") ?? .plainText
    ]

    static func load(from url: URL, bindingOverride: BindingType? = nil) throws -> CoverData {
        let contents = try String(contentsOf: url, encoding: .utf8)
        var yamlString = try yamlPayload(from: contents)
        // The binding-specific fields are resolved *during decode*, from the
        // file's `binding_type`. Setting `data.bindingType` afterwards changes
        // the binding but leaves those fields holding the other binding's
        // values — a `--bind pb` render of an `hc` project drew the hardcover's
        // bio offsets, which is how three paperback previews came out with the
        // bio over the epigraph while the exported covers were clean. Forcing
        // the key before decoding makes the override mean what it says.
        if let bindingOverride {
            yamlString = yamlForcingBinding(yamlString, to: bindingOverride)
        }
        let decoder = YAMLDecoder()
        let data = try decoder.decode(CoverData.self, from: yamlString)
        if bindingOverride == nil { migrateIfNeeded(data, to: url) }
        return data
    }

    /// The same YAML with `binding_type` set to `binding`, added when absent.
    private static func yamlForcingBinding(_ yaml: String, to binding: BindingType) -> String {
        var lines = yaml.components(separatedBy: "\n")
        let value = "binding_type: \(binding.rawValue)"
        if let i = lines.firstIndex(where: { $0.hasPrefix("binding_type:") }) {
            lines[i] = value
        } else {
            lines.insert(value, at: 0)
        }
        return lines.joined(separator: "\n")
    }

    /// Silently rewrite the file when it was loaded from an older schema version.
    private static func migrateIfNeeded(_ data: CoverData, to url: URL) {
        guard data.schemaVersion == currentSchemaVersion else { return }
        // Re-read the raw file to check whether the on-disk schema is outdated.
        let contents = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        let yaml = (try? yamlPayload(from: contents)) ?? ""
        let versionLine = yaml.components(separatedBy: "\n").first {
            $0.hasPrefix("schema_version:")
        }
        let parsed = versionLine.flatMap {
            Int(
                $0.replacingOccurrences(of: "schema_version:", with: "").trimmingCharacters(
                    in: .whitespaces))
        }
        let onDiskVersion = parsed ?? 1
        guard onDiskVersion < currentSchemaVersion else { return }
        try? save(data, to: url)
    }

    static func save(_ data: CoverData, to url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        let existing = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        let body = markdownBody(from: existing)
        let yamlString = try mergedYAML(for: data, existingAt: url)
        let frontmatter = yamlString.hasSuffix("\n") ? yamlString : "\(yamlString)\n"
        let markdown = "---\n\(frontmatter)---\n\(body)"
        try markdown.write(to: url, atomically: true, encoding: .utf8)
    }

    /// Resolve a project path relative to the project directory (the folder containing the cover file).
    static func resolveProjectPath(_ path: String, relativeTo yamlURL: URL?) -> String {
        if path.hasPrefix("/") { return path }
        guard let yamlURL else { return path }

        if path.hasPrefix("cover/") {
            return projectRoot(for: yamlURL).appendingPathComponent(path).path
        }

        let coverDirectory = yamlURL.deletingLastPathComponent()
        let coverRelative = coverDirectory.appendingPathComponent(path).path
        if FileManager.default.fileExists(atPath: coverRelative) {
            return coverRelative
        }

        return projectRoot(for: yamlURL).appendingPathComponent(path).path
    }

    /// Resolve an image path relative to the project directory (the folder containing the cover file)
    static func resolveImagePath(_ imagePath: String, relativeTo yamlURL: URL?) -> String {
        resolveProjectPath(imagePath, relativeTo: yamlURL)
    }

    /// Store a path relative to the project root when the file lives inside it; otherwise absolute.
    static func makeRelativePath(_ url: URL, relativeTo sourceURL: URL?) -> String {
        guard let sourceURL else { return url.path }
        let root = projectRoot(for: sourceURL)
        var rootPath = root.path
        if !rootPath.hasSuffix("/") { rootPath += "/" }
        guard url.path.hasPrefix(rootPath) else { return url.path }
        return String(url.path.dropFirst(rootPath.count))
    }

    static func projectRoot(for coverFileURL: URL) -> URL {
        let containingDirectory = coverFileURL.deletingLastPathComponent()
        if containingDirectory.lastPathComponent == "cover" {
            return containingDirectory.deletingLastPathComponent()
        }
        return containingDirectory
    }

    /// The markdown cover file for a project root, if one exists.
    static func preferredCoverFile(in projectRoot: URL) -> URL? {
        let coverDirectory = projectRoot.appendingPathComponent("cover", isDirectory: true)
        let markdownURL = coverDirectory.appendingPathComponent("cover.md")

        if FileManager.default.fileExists(atPath: markdownURL.path) {
            return markdownURL
        }
        return nil
    }

    /// Resolve the cover file for a project root: return the existing cover.md,
    /// or scaffold a starter cover/cover.md when the project has no cover folder yet.
    static func resolveCoverFile(in projectRoot: URL) throws -> URL {
        if let existing = preferredCoverFile(in: projectRoot) {
            return existing
        }
        let coverDirectory = projectRoot.appendingPathComponent("cover", isDirectory: true)
        let coverURL = coverDirectory.appendingPathComponent("cover.md")
        try save(CoverData(), to: coverURL)
        return coverURL
    }

    static func defaultCoverFile(in projectRoot: URL) -> URL {
        projectRoot
            .appendingPathComponent("cover", isDirectory: true)
            .appendingPathComponent("cover.md")
    }

    /// The export destination for a project: its `cover` folder, created when the
    /// project does not have one yet. Exports live next to the cover metadata, so
    /// one book's renders never land in another book's tree.
    static func exportDirectory(in projectRoot: URL) throws -> URL {
        let directory = projectRoot.appendingPathComponent("cover", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    // Find \n--- that ends the line (followed by \n or end-of-string).
    // A bare \n--- mid-token (e.g. \n---key:) is not a valid closing fence.
    private static func frontmatterClose(in text: String, from start: String.Index) -> Range<
        String.Index
    >? {
        var search = start
        while let range = text[search...].range(of: "\n---") {
            let after = range.upperBound
            if after == text.endIndex || text[after] == "\n" {
                return range
            }
            guard let next = text.index(range.lowerBound, offsetBy: 1, limitedBy: text.endIndex)
            else { break }
            search = next
        }
        return nil
    }

    private static func yamlPayload(from contents: String) throws -> String {
        let normalized = contents.replacingOccurrences(of: "\r\n", with: "\n")
        guard normalized.hasPrefix("---\n") else {
            throw ProjectManagerError.missingFrontmatter
        }

        let bodyStart = normalized.index(normalized.startIndex, offsetBy: 4)
        guard let closingRange = frontmatterClose(in: normalized, from: bodyStart) else {
            throw ProjectManagerError.missingFrontmatter
        }

        return String(normalized[bodyStart..<closingRange.lowerBound])
    }

    private static func markdownBody(from contents: String) -> String {
        let normalized = contents.replacingOccurrences(of: "\r\n", with: "\n")
        guard normalized.hasPrefix("---\n") else {
            return contents.isEmpty ? "\n" : contents
        }

        let bodyStart = normalized.index(normalized.startIndex, offsetBy: 4)
        guard let closingRange = frontmatterClose(in: normalized, from: bodyStart) else {
            return "\n"
        }

        let afterFence = closingRange.upperBound
        if afterFence < normalized.endIndex,
            normalized[afterFence] == "\n"
        {
            return String(normalized[normalized.index(after: afterFence)...])
        }
        return String(normalized[afterFence...])
    }

    private static func mergedYAML(for data: CoverData, existingAt url: URL) throws -> String {
        let encoder = YAMLEncoder()
        let encoded = try encoder.encode(data)
        guard let existingContents = try? String(contentsOf: url, encoding: .utf8),
            let existingYAML = try? yamlPayload(from: existingContents),
            let existingObject = try? Yams.load(yaml: existingYAML),
            let encodedObject = try? Yams.load(yaml: encoded),
            var existingMap = existingObject as? [String: Any],
            let encodedMap = encodedObject as? [String: Any]
        else {
            return encoded
        }

        for (key, value) in encodedMap {
            existingMap[key] = value
        }

        return try Yams.dump(object: existingMap, sortKeys: true)
    }
}

enum ProjectManagerError: LocalizedError {
    case missingFrontmatter

    var errorDescription: String? {
        switch self {
        case .missingFrontmatter:
            "Markdown cover files must begin with YAML frontmatter."
        }
    }
}
