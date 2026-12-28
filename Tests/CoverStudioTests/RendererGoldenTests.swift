import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import XCTest

@testable import CoverStudio

/// Whole-cover regression pin.
///
/// Every visual defect found in the audit — text anchoring, spine band direction,
/// clipping, panel geometry — was invisible to the rest of the suite, because the
/// other render tests assert one property each. These compare the finished cover
/// against a committed golden, downsampled to keep it stable against antialiasing
/// differences between machines.
///
/// Regenerate after an intentional visual change:
///     COVERSTUDIO_WRITE_GOLDENS=1 swift test --filter RendererGoldenTests
final class RendererGoldenTests: XCTestCase {
    private let goldenWidth = 480

    func testPaperbackCoverMatchesItsGolden() throws {
        try assertGolden(for: try cover(binding: .pb), named: "cover-pb")
    }

    func testHardcoverCoverMatchesItsGolden() throws {
        try assertGolden(for: try cover(binding: .hc), named: "cover-hc")
    }

    // MARK: - Fixture

    /// A cover with every text block filled, no front art, and guides on: deterministic,
    /// and it exercises the spine, both panels, and the trim lines in one image.
    private func cover(binding: BindingType) throws -> CoverData {
        var data = CoverData()
        data.bindingType = binding
        data.trimSize = .sixX9
        data.pbPageCount = 173
        data.hcPageCount = 173
        data.frontCoverImage = ""
        data.spineColor = "#122b22"
        data.spineColorExtensionPercent = 8
        data.title = "BACKGAMMON"
        data.subtitle = "A History of the Game"
        data.authorName = "P. Huffman"
        data.blurb =
            "A deliberately long back cover description used to exercise the default type "
            + "size across several lines of running copy."
        data.quote = "The best book on the game."
        data.quoteAttribution = "A Reader"
        data.authorBio = "Writes about games and the people who play them."
        data.materializeHardcoverTemplate()
        return data
    }

    // MARK: - Golden comparison

    private func assertGolden(for data: CoverData, named name: String) throws {
        let geometry = try computeGeometry(from: data)
        let renderer = CoverRenderer(data: data, geometry: geometry)
        let full = try XCTUnwrap(renderer.renderFullCover(includeGuides: true))
        let small = try downsample(full, toWidth: goldenWidth)
        let goldenURL = try goldenDirectory().appendingPathComponent("\(name).png")

        if ProcessInfo.processInfo.environment["COVERSTUDIO_WRITE_GOLDENS"] == "1" {
            try writePNG(small, to: goldenURL)
            throw XCTSkip("Wrote \(goldenURL.lastPathComponent)")
        }

        guard FileManager.default.fileExists(atPath: goldenURL.path) else {
            XCTFail("Missing golden \(goldenURL.path). Run with COVERSTUDIO_WRITE_GOLDENS=1.")
            return
        }
        guard
            let source = CGImageSourceCreateWithURL(goldenURL as CFURL, nil),
            let golden = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else {
            XCTFail("Could not read golden \(goldenURL.path)")
            return
        }
        guard golden.width == small.width, golden.height == small.height else {
            XCTFail(
                "Golden is \(golden.width)×\(golden.height), cover is \(small.width)×\(small.height). "
                    + "Regenerate with COVERSTUDIO_WRITE_GOLDENS=1.")
            return
        }

        let expected = try bytes(of: golden)
        let actual = try bytes(of: small)
        var totalDifference = 0
        var largeDifferences = 0
        for index in stride(from: 0, to: min(expected.count, actual.count), by: 4) {
            for channel in 0..<3 {
                let difference = abs(Int(expected[index + channel]) - Int(actual[index + channel]))
                totalDifference += difference
                if difference > 32 { largeDifferences += 1 }
            }
        }
        let channelCount = expected.count / 4 * 3
        let meanDifference = Double(totalDifference) / Double(max(channelCount, 1))
        let largeFraction = Double(largeDifferences) / Double(max(channelCount, 1))

        // Locally a re-render is byte-identical, so these tolerances exist only for a
        // different antialiasing stack. The mean is the gate: moving the title by
        // 0.08in scores ~0.96 here, while a different rasteriser moves only the edges
        // of the glyphs. The fraction is a backstop, kept loose because it is the part
        // that a new macOS changes first.
        XCTAssertLessThanOrEqual(
            meanDifference, 0.4,
            "\(name): mean channel difference \(meanDifference) is too large")
        XCTAssertLessThan(
            largeFraction, 0.015,
            "\(name): \(String(format: "%.2f", largeFraction * 100))% of channels moved by more than 32"
        )
    }

    // MARK: - Image helpers

    private func goldenDirectory() throws -> URL {
        let directory = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Goldens", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func downsample(_ image: CGImage, toWidth width: Int) throws -> CGImage {
        let height = Int(
            (Double(image.height) / Double(image.width) * Double(width)).rounded())
        let context = try XCTUnwrap(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return try XCTUnwrap(context.makeImage())
    }

    /// RGBA bytes in sRGB, so both images meet in one colour space before comparing.
    private func bytes(of image: CGImage) throws -> [UInt8] {
        var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
        try data.withUnsafeMutableBytes { buffer in
            let context = try XCTUnwrap(
                CGContext(
                    data: buffer.baseAddress, width: image.width, height: image.height,
                    bitsPerComponent: 8, bytesPerRow: image.width * 4,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                        | CGBitmapInfo.byteOrder32Big.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return data
    }

    private func writePNG(_ image: CGImage, to url: URL) throws {
        let destination = try XCTUnwrap(
            CGImageDestinationCreateWithURL(
                url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }
}
