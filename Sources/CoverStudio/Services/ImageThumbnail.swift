import AppKit
import CoreGraphics
import ImageIO

/// Small preview images for the editor.
///
/// `NSImage(contentsOfFile:)` decodes the whole file — a 300 DPI cover is tens of
/// megabytes — and SwiftUI re-evaluates a tab's `body` on every keystroke. Decoding
/// through `CGImageSource` with a maximum pixel size yields a thumbnail-sized image
/// in one pass, so what the view caches costs almost nothing to hold.
enum ImageThumbnail {
    /// The downsampled image itself, at no more than `maxPixelSize` on its long edge.
    static func cgImage(atPath path: String, maxPixelSize: Int) -> CGImage? {
        guard
            let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil)
        else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    static func load(atPath path: String, maxPixelSize: Int) -> NSImage? {
        guard let image = cgImage(atPath: path, maxPixelSize: maxPixelSize) else { return nil }
        return NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
    }
}
