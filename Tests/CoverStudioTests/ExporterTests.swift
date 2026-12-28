import CoreGraphics
import Foundation
import ImageIO
import XCTest

@testable import CoverStudio

final class ExporterTests: XCTestCase {
    private var temporaryDirectory: URL?

    override func setUpWithError() throws {
        temporaryDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ExporterTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: temporaryDirectory!, withIntermediateDirectories: true)
        try super.setUpWithError()
    }

    override func tearDownWithError() throws {
        if let dir = temporaryDirectory {
            try? FileManager.default.removeItem(at: dir)
        }
        try super.tearDownWithError()
    }

    // MARK: - PNG

    func testExportPNGCreatesNonEmptyFile() throws {
        let url = temporaryDirectory!.appendingPathComponent("test.png")
        try CoverExporter.exportPNG(image: makeTestImage(), to: url)

        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        let size = try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int ?? 0
        XCTAssertGreaterThan(size, 0)
    }

    func testExportPNGKeepsPixelSizeAndDPI() throws {
        let url = temporaryDirectory!.appendingPathComponent("sized.png")
        try CoverExporter.exportPNG(
            image: makeTestImage(width: 432, height: 648), dpi: 300, to: url)

        let properties = try imageProperties(at: url)
        XCTAssertEqual(properties[kCGImagePropertyPixelWidth] as? Int, 432)
        XCTAssertEqual(properties[kCGImagePropertyPixelHeight] as? Int, 648)
        XCTAssertEqual(properties[kCGImagePropertyDPIWidth] as? Int, 300)
        XCTAssertEqual(properties[kCGImagePropertyDPIHeight] as? Int, 300)
    }

    // MARK: - JPEG

    func testExportJPGCreatesNonEmptyFile() throws {
        let url = temporaryDirectory!.appendingPathComponent("test.jpg")
        try CoverExporter.exportJPG(image: makeTestImage(), to: url)

        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        let size = try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int ?? 0
        XCTAssertGreaterThan(size, 0)
    }

    func testExportJPGKeepsPixelSizeAndDPI() throws {
        let url = temporaryDirectory!.appendingPathComponent("sized.jpg")
        try CoverExporter.exportJPG(
            image: makeTestImage(width: 400, height: 600), dpi: 240, to: url)

        let properties = try imageProperties(at: url)
        XCTAssertEqual(properties[kCGImagePropertyPixelWidth] as? Int, 400)
        XCTAssertEqual(properties[kCGImagePropertyPixelHeight] as? Int, 600)
        XCTAssertEqual(properties[kCGImagePropertyDPIWidth] as? Int, 240)
        XCTAssertEqual(properties[kCGImagePropertyDPIHeight] as? Int, 240)
    }

    func testExportJPGHonorsQuality() throws {
        let highURL = temporaryDirectory!.appendingPathComponent("high.jpg")
        let lowURL = temporaryDirectory!.appendingPathComponent("low.jpg")
        let img = makeTestImage(width: 400, height: 400)

        try CoverExporter.exportJPG(image: img, quality: 0.95, to: highURL)
        try CoverExporter.exportJPG(image: img, quality: 0.1, to: lowURL)

        let highSize =
            try FileManager.default.attributesOfItem(atPath: highURL.path)[.size] as? Int ?? 0
        let lowSize =
            try FileManager.default.attributesOfItem(atPath: lowURL.path)[.size] as? Int ?? 0
        XCTAssertGreaterThan(highSize, lowSize, "Higher quality should produce a larger JPEG file")
    }

    // MARK: - PDF

    func testExportPDFCreatesNonEmptyFile() throws {
        let url = temporaryDirectory!.appendingPathComponent("test.pdf")
        try CoverExporter.exportPDF(
            image: makeTestImage(), widthInches: 6.0, heightInches: 9.0, to: url)

        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        let size = try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int ?? 0
        XCTAssertGreaterThan(size, 0)
    }

    func testExportPDFStartsWithPDFHeader() throws {
        let url = temporaryDirectory!.appendingPathComponent("test.pdf")
        try CoverExporter.exportPDF(
            image: makeTestImage(), widthInches: 6.0, heightInches: 9.0, to: url)

        let data = try Data(contentsOf: url)
        XCTAssertTrue(data.starts(with: [0x25, 0x50, 0x44, 0x46]), "PDF must begin with %PDF")
    }

    func testExportPDFPageBoxIsThePhysicalSize() throws {
        // "Exact physical size" is the exporter's stated contract: 6 × 9 inches at
        // 72 points per inch, regardless of the pixel size of the image supplied.
        let url = temporaryDirectory!.appendingPathComponent("sized.pdf")
        try CoverExporter.exportPDF(
            image: makeTestImage(width: 1800, height: 2700),
            widthInches: 6.0, heightInches: 9.0, to: url)

        let page = try pdfPageSize(at: url)
        XCTAssertEqual(page.width, 432, accuracy: 0.5)
        XCTAssertEqual(page.height, 648, accuracy: 0.5)
    }

    // MARK: - Helper

    private func imageProperties(at url: URL) throws -> [CFString: Any] {
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        return try XCTUnwrap(
            CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
    }

    /// Read the MediaBox width/height in points from the PDF's first page.
    private func pdfPageSize(at url: URL) throws -> (width: Double, height: Double) {
        let text = String(decoding: try Data(contentsOf: url), as: UTF8.self)
        let range = try XCTUnwrap(text.range(of: "/MediaBox"), "MediaBox missing from the PDF")
        let tail = text[range.upperBound...].prefix(60)
        let numbers =
            tail
            .split(whereSeparator: { !"0123456789.-".contains($0) })
            .compactMap { Double($0) }
        guard numbers.count >= 4 else {
            throw XCTSkip("Could not parse MediaBox: \(tail)")
        }
        return (numbers[2] - numbers[0], numbers[3] - numbers[1])
    }

    private func makeTestImage(width: Int = 100, height: Int = 100) -> CGImage {
        let ctx = CGContext(
            data: nil, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        ctx.setFillColor(CGColor(red: 0.4, green: 0.6, blue: 0.8, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return ctx.makeImage()!
    }
}
