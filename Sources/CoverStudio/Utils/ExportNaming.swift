import Foundation

/// What an export is called.
///
/// The GUI writes three families into one folder, and a folder whose names do
/// not sort together gets read as three unrelated files. The wraps are
/// `<binding>-<base>` when the binding prefix is on (`pb-cover.pdf`,
/// `hc-cover.pdf`); the ebook cover is neither of those editions, so `kindle`
/// takes the prefix slot rather than being appended as a suffix to one of them.
enum ExportNaming {
  /// File name for the ebook cover: `kindle-<base>.jpg`.
  static func ebook(base: String) -> String {
    "kindle-\(base).jpg"
  }
}
