import CoreGraphics
import Foundation
import XCTest

@testable import CoverStudio

/// The ebook frame is one number for the whole corpus, and the rule that puts
/// a panel inside it has to hold for every trim the books use: 5 × 8 and
/// 5.5 × 8.5 are narrower than 3:2 and get a band, 6 × 9 is exactly 3:2 and gets
/// nothing, a wider trim gets a band top and bottom.
///
/// These use a fill colour no artwork contains, so "no padding" is observable:
/// if the frame had been filled at all, magenta would be somewhere in it.
final class EbookCoverTests: XCTestCase {
    private let fill = CGColor(red: 1, green: 0, blue: 1, alpha: 1)
    private let art = CGColor(red: 0, green: 0.5, blue: 0, alpha: 1)

    func testAPanelNarrowerThanThreeByTwoIsPaddedOnTheSides() throws {
        let cover = try XCTUnwrap(EbookCover.fit(front: try panel(1500, 2400), fill: fill))
        XCTAssertEqual(cover.width, 1600)
        XCTAssertEqual(cover.height, 2400)

        try assertFill(cover, 2, 1200, "left band")
        try assertFill(cover, 1597, 1200, "right band")
        try assertArt(cover, 800, 1200, "art, centred")
    }

    func testAPanelOfExactlyThreeByTwoIsNotPadded() throws {
        let cover = try XCTUnwrap(EbookCover.fit(front: try panel(1800, 2700), fill: fill))
        XCTAssertEqual(cover.width, 1600)
        XCTAssertEqual(cover.height, 2400)

        for (x, y) in [(0, 0), (1599, 0), (0, 2399), (1599, 2399), (800, 1200)] {
            try assertArt(
                cover, x, y,
                "a 3:2 panel fills the frame, so no fill may show at (\(x), \(y))")
        }
    }

    func testAPanelWiderThanThreeByTwoIsPaddedTopAndBottom() throws {
        let cover = try XCTUnwrap(EbookCover.fit(front: try panel(2400, 3000), fill: fill))
        XCTAssertEqual(cover.width, 1600)
        XCTAssertEqual(cover.height, 2400)

        try assertFill(cover, 800, 2, "top band")
        try assertFill(cover, 800, 2397, "bottom band")
        try assertArt(cover, 2, 1200, "art reaches the left edge")
    }

    // MARK: - Fixtures

    private func panel(_ width: Int, _ height: Int) throws -> CGImage {
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(art)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return try XCTUnwrap(context.makeImage())
    }

    /// The fill is magenta and the art is green. Comparing channel *shapes*
    /// rather than exact triples keeps the test about the padding rule: drawing
    /// an unattributed CGImage into an sRGB context shifts every channel a
    /// little, and a test that pins 255 would fail for a reason that is not the
    /// subject.
    private func assertFill(
        _ image: CGImage, _ x: Int, _ y: Int, _ what: String,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let c = try pixel(image, x, y)
        XCTAssertTrue(
            c[0] > 200 && c[1] < 100 && c[2] > 200,
            "expected the fill at (\(x), \(y)) for \(what), got \(c)", file: file, line: line)
    }

    private func assertArt(
        _ image: CGImage, _ x: Int, _ y: Int, _ what: String,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let c = try pixel(image, x, y)
        XCTAssertTrue(
            c[1] > 100 && c[0] < 80 && c[2] < 80,
            "expected artwork at (\(x), \(y)) for \(what), got \(c)", file: file, line: line)
    }

    /// RGB at a top-left-origin point, so the coordinates read the way the image
    /// does on screen.
    private func pixel(_ image: CGImage, _ x: Int, _ y: Int) throws -> [Int] {
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        try pixels.withUnsafeMutableBytes { buffer in
            let context = try XCTUnwrap(CGContext(
                data: buffer.baseAddress, width: image.width, height: image.height,
                bitsPerComponent: 8, bytesPerRow: image.width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(
                image,
                in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        let index = ((image.height - 1 - y) * image.width + x) * 4
        return [Int(pixels[index]), Int(pixels[index + 1]), Int(pixels[index + 2])]
    }
}
