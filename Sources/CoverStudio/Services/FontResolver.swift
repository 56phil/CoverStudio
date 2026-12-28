import AppKit
import CoreText

/// Resolves a font field: a PostScript or family name, or a path to a font file.
///
/// A project can keep its typefaces beside the cover — or point at the TeX tree — and
/// have them used, instead of depending on what is installed for the current user. A
/// file is registered with CoreText for the life of the process and then behaves like
/// any installed font.
enum FontResolver {
    private static let lock = NSLock()
    private static var registered: Set<String> = []

    /// The PostScript name to draw with, or nil when the value resolves to nothing.
    static func postScriptName(for value: String, relativeTo sourceURL: URL?) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if isFontPath(trimmed) {
            let path = ProjectManager.resolveProjectPath(trimmed, relativeTo: sourceURL)
            return postScriptName(forFileAt: path)
        }
        return NSFont(name: trimmed, size: 12) != nil ? trimmed : nil
    }

    /// The PostScript name of a font file, registering it with CoreText first.
    static func postScriptName(forFileAt path: String) -> String? {
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        register(path)

        let url = URL(fileURLWithPath: path)
        guard
            let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL)
                as? [CTFontDescriptor],
            let descriptor = descriptors.first
        else {
            return nil
        }
        let font = CTFontCreateWithFontDescriptor(descriptor, 12, nil)
        let name = CTFontCopyPostScriptName(font) as String
        return name.isEmpty ? nil : name
    }

    /// True when the value is meant as a file rather than a name.
    static func isFontPath(_ value: String) -> Bool {
        if value.contains("/") { return true }
        return ["otf", "ttf", "ttc", "otc"].contains(
            (value as NSString).pathExtension.lowercased())
    }

    private static func register(_ path: String) {
        lock.lock()
        defer { lock.unlock() }
        guard !registered.contains(path) else { return }
        _ = CTFontManagerRegisterFontsForURL(URL(fileURLWithPath: path) as CFURL, .process, nil)
        registered.insert(path)
    }
}
