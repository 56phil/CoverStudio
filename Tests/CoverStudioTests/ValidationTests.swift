import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest

@testable import CoverStudio

final class ValidationTests: XCTestCase {
    private var temporaryRoots: [URL] = []

    override func tearDownWithError() throws {
        for root in temporaryRoots {
            try? FileManager.default.removeItem(at: root)
        }
        temporaryRoots.removeAll()
        try super.tearDownWithError()
    }

    // MARK: - Front cover image path resolution

    func testValidationPassesWhenFrontImageExistsAtResolvedPath() throws {
        let (coverURL, imageURL) = try makeCoverProjectWithImage()
        var data = CoverData()
        data.frontCoverImage = "cover/assets/base.png"
        data.pbPageCount = 200
        data.blurb = "A blurb."

        // Create the image file so it resolves
        try Data().write(to: imageURL)

        let issues = Validation.validate(data, sourceURL: coverURL)
        let imageErrors = issues.filter { $0.field == "front_cover_image" && $0.severity == .error }
        XCTAssertTrue(
            imageErrors.isEmpty, "Should not report missing image when file exists at resolved path"
        )
    }

    func testValidationFailsWhenFrontImageMissing() throws {
        let (coverURL, _) = try makeCoverProjectWithImage()
        var data = CoverData()
        data.frontCoverImage = "cover/assets/base.png"
        data.pbPageCount = 200

        // Do NOT create the image file
        let issues = Validation.validate(data, sourceURL: coverURL)
        let imageErrors = issues.filter { $0.field == "front_cover_image" && $0.severity == .error }
        XCTAssertFalse(
            imageErrors.isEmpty,
            "Should report error when relative image path does not resolve to an existing file")
    }

    func testValidationReportsErrorForAbsoluteMissingImage() {
        var data = CoverData()
        data.frontCoverImage = "/nonexistent/path/cover.png"
        data.pbPageCount = 200

        let issues = Validation.validate(data)
        let imageErrors = issues.filter { $0.field == "front_cover_image" && $0.severity == .error }
        XCTAssertFalse(imageErrors.isEmpty)
    }

    func testValidationReportsErrorWhenFrontImageEmpty() {
        var data = CoverData()
        data.frontCoverImage = ""
        data.pbPageCount = 200

        let issues = Validation.validate(data)
        let imageErrors = issues.filter { $0.field == "front_cover_image" }
        XCTAssertFalse(imageErrors.isEmpty)
    }

    // MARK: - Colors

    func testValidationAcceptsValidHexColors() {
        var data = CoverData()
        data.pbPageCount = 200
        data.colorTitle = "#daa520"
        data.colorBody = "#cccccc"

        let issues = Validation.validate(data)
        let colorErrors = issues.filter {
            ["color_title", "color_body"].contains($0.field) && $0.severity == .error
        }
        XCTAssertTrue(colorErrors.isEmpty)
    }

    func testValidationRejectsInvalidHexColor() {
        var data = CoverData()
        data.pbPageCount = 200
        data.colorTitle = "not-a-color"

        let issues = Validation.validate(data)
        let colorErrors = issues.filter { $0.field == "color_title" && $0.severity == .error }
        XCTAssertFalse(colorErrors.isEmpty)
    }

    func testValidationAcceptsHexColorWithoutHash() {
        var data = CoverData()
        data.pbPageCount = 200
        data.colorTitle = "daa520"

        let issues = Validation.validate(data)
        let colorErrors = issues.filter { $0.field == "color_title" && $0.severity == .error }
        XCTAssertTrue(colorErrors.isEmpty)
    }

    // MARK: - Page count

    func testValidationRejectsPageCountBelowMinimum() {
        var data = CoverData()
        data.pbPageCount = 10

        let issues = Validation.validate(data)
        XCTAssertTrue(issues.contains { $0.field == "page_count" && $0.severity == .error })
    }

    func testValidationPassesMinimumPageCount() {
        var data = CoverData()
        data.pbPageCount = 24

        let issues = Validation.validate(data)
        XCTAssertFalse(issues.contains { $0.field == "page_count" && $0.severity == .error })
    }

    // MARK: - Hardcover template

    func testValidationRequiresTemplateDimensionsForHardcover() {
        var data = CoverData()
        data.bindingType = .hc
        data.hcPageCount = 200

        let issues = Validation.validate(data)
        let templateErrors = issues.filter {
            $0.field.hasPrefix("template_") && $0.severity == .error
        }
        XCTAssertEqual(
            templateErrors.count, 7, "All 7 template fields should be flagged when missing for HC")
    }

    func testValidationPassesHardcoverWithAllTemplateFields() {
        var data = CoverData()
        data.bindingType = .hc
        data.hcPageCount = 200
        data.templateFullCoverWidth = 13.996
        data.templateFullCoverHeight = 10.417
        data.templateFrontCoverWidth = 6.197
        data.templateFrontCoverHeight = 9.236
        data.templateSpineWidth = 0.421
        data.templateHingeWidth = 0.394
        data.templateWrapWidth = 0.591

        let issues = Validation.validate(data)
        let templateErrors = issues.filter {
            $0.field.hasPrefix("template_") && $0.severity == .error
        }
        XCTAssertTrue(templateErrors.isEmpty)
    }

    // MARK: - Colors, scales, spine width

    func testMalformedSpineColorIsAnError() {
        var data = CoverData()
        data.spineColor = "#6C171"

        let issues = Validation.validate(data)

        XCTAssertTrue(
            issues.contains { $0.field == "spine_color" && $0.severity == .error },
            "A short hex value used to reach NSColor and render black without a word")
    }

    func testAutoSpineColorIsAccepted() {
        var data = CoverData()
        data.spineColor = "auto"
        XCTAssertFalse(Validation.validate(data).contains { $0.field == "spine_color" })
    }

    func testMalformedHexParsesToBlackInsteadOfASurpriseColor() {
        // `#1234` used to scan as 0x1234, painting an arbitrary colour.
        XCTAssertEqual(NSColor(hex: "#1234").hexString, "#000000")
        XCTAssertEqual(NSColor(hex: "#GGGGGG").hexString, "#000000")
        XCTAssertEqual(NSColor(hex: "daa520").hexString, "#daa520")
    }

    func testHexStringRoundsRatherThanTruncates() {
        let gray = NSColor(srgbRed: 0.5, green: 0.5, blue: 0.5, alpha: 1)
        XCTAssertEqual(gray.hexString, "#808080", "0.5 × 255 is 127.5 and must round up")
    }

    func testNegativeOrZeroSubtitleScaleIsReported() {
        var data = CoverData()
        data.frontSubtitleScale = -1

        XCTAssertTrue(Validation.validate(data).contains { $0.field == "front_subtitle_scale" })
    }

    func testSpineWidthThatDisagreesWithThePageCountIsReported() {
        var data = CoverData()
        data.bindingType = .pb
        data.pbPageCount = 200
        data.customSpineWidthInches = 1.0

        let issues = Validation.validate(data)

        XCTAssertTrue(
            issues.contains {
                $0.field == "custom_spine_width_inches" && $0.severity == .warning
            },
            "200 pages of white paper give 0.450in, not 1.000in")
    }

    func testMatchingSpineWidthIsNotReported() {
        var data = CoverData()
        data.bindingType = .pb
        data.pbPageCount = 200
        data.customSpineWidthInches = 200 * 0.002252

        XCTAssertFalse(
            Validation.validate(data).contains { $0.field == "custom_spine_width_inches" })
    }

    func testTemplateSpineThatDisagreesWithThePageCountIsReported() {
        var data = CoverData()
        data.bindingType = .hc
        data.hcPageCount = 200
        data.materializeHardcoverTemplate()
        XCTAssertFalse(Validation.validate(data).contains { $0.field == "template_spine_width" })

        // The real failure this exists for: the template was cut for another page count.
        data.hcPageCount = 109
        XCTAssertTrue(Validation.validate(data).contains { $0.field == "template_spine_width" })
    }

    func testMissingFontIsReported() {
        // fd's cover.md asks for EBGaramond12-AllSC, which is a TeX font name. The
        // renderer substituted Helvetica and said nothing; the committed export still
        // had the Garamond.
        var data = CoverData()
        data.fontBold = "EBGaramond12-AllSC"

        let issues = Validation.validate(data)

        XCTAssertTrue(
            issues.contains { $0.field == "font_bold" && $0.severity == .warning },
            "A font the system cannot resolve must be reported")
    }

    func testInstalledFontIsNotReported() {
        var data = CoverData()
        data.fontTitle = "Arial"
        XCTAssertFalse(Validation.validate(data).contains { $0.field == "font_title" })
    }

    func testPaperTheInteriorCannotUseIsAnError() {
        var data = CoverData()
        data.bindingType = .pb
        data.interiorType = .standardColor
        data.paperType = .cream

        XCTAssertTrue(
            Validation.validate(data).contains {
                $0.field == "paper_type" && $0.severity == .error
            },
            "Standard Color prints on white only")
    }

    func testGroundwoodPaperIsAnErrorForHardcover() {
        var data = CoverData()
        data.bindingType = .hc
        data.paperType = .groundwood

        XCTAssertTrue(Validation.validate(data).contains { $0.field == "paper_type" })
    }

    func testUnsetFontsAreNotReported() {
        XCTAssertFalse(Validation.validate(CoverData()).contains { $0.field.hasPrefix("font_") })
    }

    // MARK: - Print resolution

    func testSmallFrontArtIsReported() throws {
        let art = try writePNG(width: 900, height: 1200)
        var data = CoverData()
        data.bindingType = .pb
        data.frontCoverImage = art.path
        data.blurb = "A blurb."

        XCTAssertTrue(
            Validation.validate(data).contains {
                $0.field == "front_cover_image" && $0.severity == .warning
            },
            "900 px across a 6 in panel is about 150 DPI, not a print-ready cover")
    }

    func testPrintSizedFrontArtIsNotReported() throws {
        let art = try writePNG(width: 1850, height: 2800)
        var data = CoverData()
        data.bindingType = .pb
        data.frontCoverImage = art.path
        data.blurb = "A blurb."

        XCTAssertFalse(
            Validation.validate(data).contains {
                $0.field == "front_cover_image" && $0.severity == .warning
            })
    }

    func testSmallAuthorPhotoIsReported() throws {
        let photo = try writePNG(width: 200, height: 200)
        var data = CoverData()
        data.bindingType = .pb
        data.authorPhoto = photo.path

        XCTAssertTrue(
            Validation.validate(data).contains {
                $0.field == "author_photo" && $0.severity == .warning
            })
    }

    // MARK: - Helpers

    private func writePNG(width: Int, height: Int) throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("ValidationTests-\(UUID().uuidString)", isDirectory: true)
        temporaryRoots.append(root)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let url = root.appendingPathComponent("art.png")

        let context = try XCTUnwrap(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try XCTUnwrap(context.makeImage())
        let destination = try XCTUnwrap(
            CGImageDestinationCreateWithURL(
                url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return url
    }

    private func makeCoverProjectWithImage() throws -> (coverURL: URL, imageURL: URL) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("ValidationTests-\(UUID().uuidString)", isDirectory: true)
        temporaryRoots.append(root)

        let coverDir = root.appendingPathComponent("cover", isDirectory: true)
        let assetsDir = coverDir.appendingPathComponent("assets", isDirectory: true)
        try FileManager.default.createDirectory(at: assetsDir, withIntermediateDirectories: true)

        let coverURL = coverDir.appendingPathComponent("cover.md")
        try "---\nschema_version: 1\n---\n".write(to: coverURL, atomically: true, encoding: .utf8)

        let imageURL = assetsDir.appendingPathComponent("base.png")
        return (coverURL, imageURL)
    }
}
