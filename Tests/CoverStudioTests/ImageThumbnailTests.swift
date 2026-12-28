import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import XCTest

@testable import CoverStudio

final class ImageThumbnailTests: XCTestCase {
    private var temporaryDirectory: URL?

    override func setUpWithError() throws {
        temporaryDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ImageThumbnailTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: temporaryDirectory!, withIntermediateDirectories: true)
        try super.setUpWithError()
    }

    override func tearDownWithError() throws {
        if let directory = temporaryDirectory {
            try? FileManager.default.removeItem(at: directory)
        }
        try super.tearDownWithError()
    }

    /// The editor draws this in an 80pt well; decoding the 300 DPI original would
    /// pull tens of megabytes through memory for a picture a few hundred pixels wide.
    func testThumbnailIsDownsampledFromAFullSizeImage() throws {
        let source = try writePNG(width: 2400, height: 3600)

        let thumbnail = try XCTUnwrap(
            ImageThumbnail.load(atPath: source.path, maxPixelSize: 320))
        let pixels = try XCTUnwrap(
            ImageThumbnail.cgImage(atPath: source.path, maxPixelSize: 320))

        XCTAssertLessThanOrEqual(
            max(pixels.width, pixels.height), 320,
            "The thumbnail must be no larger than the requested box")
        XCTAssertGreaterThan(
            max(pixels.width, pixels.height), 100,
            "The thumbnail must not be degenerate")
        XCTAssertLessThanOrEqual(max(thumbnail.size.width, thumbnail.size.height), 320)
    }

    func testMissingFileHasNoThumbnail() {
        let missing = temporaryDirectory!.appendingPathComponent("absent.png")
        XCTAssertNil(ImageThumbnail.load(atPath: missing.path, maxPixelSize: 320))
    }

    private func writePNG(width: Int, height: Int) throws -> URL {
        let url = temporaryDirectory!.appendingPathComponent("art-\(UUID().uuidString).png")
        let context = try XCTUnwrap(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 0.1, green: 0.2, blue: 0.3, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try XCTUnwrap(context.makeImage())
        let destination = try XCTUnwrap(
            CGImageDestinationCreateWithURL(
                url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return url
    }
}
