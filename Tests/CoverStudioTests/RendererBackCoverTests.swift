import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import XCTest

@testable import CoverStudio

/// Back-panel and spine layout rules that only a rendered cover can show.
final class RendererBackCoverTests: XCTestCase {
    private var temporaryDirectory: URL?

    override func setUpWithError() throws {
        temporaryDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "RendererBackCoverTests-\(UUID().uuidString)", isDirectory: true)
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

    /// The spine colour band reaches onto the front cover, which is right of the spine
    /// in LTR and left of it in RTL. It used to extend right unconditionally, so an RTL
    /// cover painted the back panel and left the front with a bare spine.
    func testSpineBandExtendsTowardTheFrontInBothDirections() throws {
        for direction in [ReadingDirection.ltr, .rtl] {
            let data = try quietCover(readingDirection: direction)
            let geometry = try computeGeometry(from: data)
            let image = try XCTUnwrap(
                CoverRenderer(data: data, geometry: geometry).renderFullCover(includeGuides: false))

            let extensionPixels = geometry.bleed + 60  // well inside the 0.48in band
            let y = geometry.totalHeight / 2
            let onFrontSide =
                direction == .rtl
                ? geometry.spineLeft - extensionPixels
                : geometry.spineRight + extensionPixels
            let pastTheBand =
                direction == .rtl
                ? geometry.spineLeft - extensionPixels - 300
                : geometry.spineRight + extensionPixels + 300

            assertRed(pixel(in: image, x: onFrontSide, y: y), "\(direction): front side")
            XCTAssertFalse(
                isRed(pixel(in: image, x: pastTheBand, y: y)),
                "\(direction): the band must stop, leaving the front panel unpainted")
        }
    }

    /// A block with no room at all used to be dropped without a diagnostic, which is
    /// the case the clipping report exists to catch.
    func testBlockWithNoRoomIsReportedAsClipped() throws {
        var data = try quietCover(readingDirection: .ltr)
        data.blurb = "Copy pushed past the bottom of the panel."
        data.blurbOffsetYInches = 12
        let geometry = try computeGeometry(from: data)

        let renderer = CoverRenderer(data: data, geometry: geometry)
        _ = renderer.renderFullCover(includeGuides: false)

        XCTAssertTrue(renderer.diagnostics.hasClipping)
    }

    /// The bio gives up room to the photo only when a photo will actually draw. A stale
    /// path or a zero scale used to shrink the bio for an empty slot and clip it.
    func testMissingAuthorPhotoDoesNotShrinkTheBio() throws {
        let bio = Array(
            repeating: "The author writes about games and the people who play them.", count: 12
        )
        .joined(separator: " ")

        var withoutPhoto = try quietCover(readingDirection: .ltr)
        withoutPhoto.authorBio = bio
        let noPhotoClipping = try clipping(of: withoutPhoto)

        var withMissingPhoto = withoutPhoto
        withMissingPhoto.authorPhoto =
            temporaryDirectory!
            .appendingPathComponent("absent.png").path
        let missingPhotoClipping = try clipping(of: withMissingPhoto)

        XCTAssertFalse(noPhotoClipping, "The bio fits when nothing else occupies the panel")
        XCTAssertEqual(
            missingPhotoClipping, noPhotoClipping,
            "A missing photo must not reserve its slot")

        // The reservation still applies when there really is a photo.
        var withPhoto = withoutPhoto
        withPhoto.authorPhoto = try writePNG(width: 600, height: 600).path
        XCTAssertTrue(try clipping(of: withPhoto), "A real photo squeezes the bio")
    }

    /// Spine copy is centred on its anchor and used to be drawn at a fixed 42pt, so a
    /// long title ran off the top of the cover and through the author line.
    func testLongSpineTitleIsFittedBetweenTheAnchors() throws {
        var data = try quietCover(readingDirection: .ltr)
        data.spineColor = "#122b22"
        data.title = "A VERY LONG BOOK TITLE FOR THE SPINE"
        data.authorName = "P. HUFFMAN"
        let geometry = try computeGeometry(from: data)
        let image = try XCTUnwrap(
            CoverRenderer(data: data, geometry: geometry).renderFullCover(includeGuides: false))

        let bands = inkBands(
            in: image,
            columns: Range(
                uncheckedBounds: (lower: geometry.spineLeft + 8, upper: geometry.spineRight - 8)))
        let title = try XCTUnwrap(bands.first, "No spine text found")
        let authorAnchor =
            geometry.trimBottom - CoverGeometry.px(CoverLayoutDefaults.spineAuthorBottomInches)
        let gap = CoverGeometry.px(0.125)

        XCTAssertGreaterThanOrEqual(
            title.0, geometry.trimTop, "The spine title must not run off the top of the cover")
        XCTAssertLessThanOrEqual(
            title.1, authorAnchor - gap, "The spine title must stop short of the author line")
    }

    /// When even the smallest size does not fit, the renderer says so.
    func testSpineTitleThatCannotFitIsReported() throws {
        var data = try quietCover(readingDirection: .ltr)
        data.spineColor = "#122b22"
        data.title = String(repeating: "LONG TITLE ", count: 20)
        let geometry = try computeGeometry(from: data)
        let renderer = CoverRenderer(data: data, geometry: geometry)

        _ = renderer.renderFullCover(includeGuides: false)

        XCTAssertTrue(
            renderer.diagnostics.clippedText.contains { $0.block == "spine title" },
            "A spine title that cannot be shrunk to fit must be reported")
    }

    /// The crop's first row is the trim line, not the bleed above it. `CGImage`
    /// cropping and the pillow coordinates both count from the top, and art with a
    /// strip above the trim makes a wrong sign visible.
    func testFrontCropStartsAtTheTrimLine() throws {
        let art = try writeStripedPNG(width: 1200, height: 2700, topBandHeight: 20)
        var data = try quietCover(readingDirection: .ltr)
        data.spineColor = "#122b22"
        // No band: the sample points below must read the art, not the spine colour.
        data.spineColorExtensionPercent = 0
        data.spineColorExtensionInches = 0
        data.frontCoverImage = art.path
        data.frontImageFit = .stretch
        data.title = ""
        let geometry = try computeGeometry(from: data)
        let renderer = CoverRenderer(data: data, geometry: geometry)
        let full = try XCTUnwrap(renderer.renderFullCover(includeGuides: false))
        let crop = try XCTUnwrap(renderer.renderFrontCrop(of: full))

        XCTAssertEqual(crop.height, geometry.frontHeight)
        let bleed = pixel(in: full, x: geometry.spineRight + 40, y: 2)
        XCTAssertGreaterThan(bleed.red, 200, "The art's top strip is red: \(bleed)")
        let start = pixel(in: crop, x: 40, y: 0)
        XCTAssertGreaterThan(
            start.blue, 200, "The crop starts at the trim, below the red: \(start)")
    }

    // MARK: - Helpers

    private func writeStripedPNG(width: Int, height: Int, topBandHeight: Int) throws -> URL {
        let url = temporaryDirectory!.appendingPathComponent("striped-\(UUID().uuidString).png")
        let context = try XCTUnwrap(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 0, green: 0, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        // CGContext's y=0 is the bottom; the strip belongs at the top of the image.
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(
            CGRect(x: 0, y: height - topBandHeight, width: width, height: topBandHeight))
        let image = try XCTUnwrap(context.makeImage())
        let destination = try XCTUnwrap(
            CGImageDestinationCreateWithURL(
                url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return url
    }

    /// Contiguous rows containing ink in the given columns.
    private func inkBands(in image: CGImage, columns: Range<Int>) -> [(Int, Int)] {
        let representation = NSBitmapImageRep(cgImage: image)
        var bands: [(Int, Int)] = []
        var start = -1
        for row in 0..<representation.pixelsHigh {
            var hasInk = false
            for column in columns where column < representation.pixelsWide {
                if let color = representation.colorAt(x: column, y: row),
                    color.brightnessComponent > 0.5
                {
                    hasInk = true
                    break
                }
            }
            if hasInk, start < 0 { start = row }
            if !hasInk, start >= 0 {
                bands.append((start, row - 1))
                start = -1
            }
        }
        if start >= 0 { bands.append((start, representation.pixelsHigh - 1)) }
        return bands.filter { $0.1 > $0.0 }
    }

    private func quietCover(readingDirection: ReadingDirection) throws -> CoverData {
        var data = CoverData()
        data.bindingType = .pb
        data.readingDirection = readingDirection
        data.frontCoverImage = ""
        data.title = ""
        data.subtitle = ""
        data.authorName = ""
        data.blurb = ""
        data.quote = ""
        data.authorBio = ""
        data.spineColor = "#ff0000"
        data.spineColorExtensionPercent = 8
        return data
    }

    private func clipping(of data: CoverData) throws -> Bool {
        let geometry = try computeGeometry(from: data)
        let renderer = CoverRenderer(data: data, geometry: geometry)
        _ = renderer.renderFullCover(includeGuides: false)
        return renderer.diagnostics.hasClipping
    }

    private func writePNG(width: Int, height: Int) throws -> URL {
        let url = temporaryDirectory!.appendingPathComponent("photo-\(UUID().uuidString).png")
        let context = try XCTUnwrap(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.6, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try XCTUnwrap(context.makeImage())
        let destination = try XCTUnwrap(
            CGImageDestinationCreateWithURL(
                url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return url
    }

    private func pixel(in image: CGImage, x: Int, y: Int) -> (red: Int, green: Int, blue: Int) {
        let representation = NSBitmapImageRep(cgImage: image)
        guard let color = representation.colorAt(x: x, y: y) else { return (-1, -1, -1) }
        return (
            Int(color.redComponent * 255), Int(color.greenComponent * 255),
            Int(color.blueComponent * 255)
        )
    }

    private func isRed(_ pixel: (red: Int, green: Int, blue: Int)) -> Bool {
        pixel.red > 200 && pixel.green < 60 && pixel.blue < 60
    }

    private func assertRed(
        _ pixel: (red: Int, green: Int, blue: Int), _ what: String,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(
            isRed(pixel), "\(what): expected the spine band, got \(pixel)", file: file, line: line)
    }
}
