import Foundation
import PDFKit

enum PDFPageCountError: LocalizedError {
    case unreadable(String)
    case empty(String)

    var errorDescription: String? {
        switch self {
        case .unreadable(let path):
            "Could not read a page count from \(path)."
        case .empty(let path):
            "The PDF has no pages: \(path)"
        }
    }
}

/// The interior's page count, read from the typeset PDF.
///
/// The spine is computed from this number, so transcribing it by hand is the one
/// mistake that silently prints a wrap which does not fit the book.
enum PDFPageCount {
    static func count(atPath path: String) throws -> Int {
        guard FileManager.default.fileExists(atPath: path) else {
            throw PDFPageCountError.unreadable(path)
        }
        guard let document = PDFDocument(url: URL(fileURLWithPath: path)) else {
            throw PDFPageCountError.unreadable(path)
        }
        let pages = document.pageCount
        guard pages > 0 else { throw PDFPageCountError.empty(path) }
        return pages
    }
}
