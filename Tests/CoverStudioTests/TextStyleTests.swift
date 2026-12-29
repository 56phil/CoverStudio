import XCTest
import Yams

@testable import CoverStudio

/// Each text box can name its own face and color. An unset box inherits the shared
/// default the renderer used before these fields existed, so an old `cover.md` renders
/// exactly as it did and saving it adds no keys it did not already have.
final class TextStyleTests: XCTestCase {
    func testUnsetBoxesInheritTheSharedDefaults() {
        let data = CoverData()

        XCTAssertEqual(data.resolvedFrontTitleFont(), "Arial Black")
        XCTAssertEqual(data.resolvedFrontSubtitleFont(), "Arial")
        XCTAssertEqual(data.resolvedFrontAuthorFont(), "Arial")
        XCTAssertEqual(data.resolvedBlurbFont(), "Arial")
        XCTAssertEqual(data.resolvedQuoteFont(), "Arial")
        XCTAssertEqual(data.resolvedQuoteAttributionFont(), "Arial")
        XCTAssertEqual(data.resolvedAuthorBioFont(), "Arial")
        XCTAssertEqual(data.resolvedSpineTitleFont(), "Arial")
        XCTAssertEqual(data.resolvedSpineAuthorFont(), "Arial")

        XCTAssertEqual(data.resolvedFrontTitleColor(), data.colorTitle)
        XCTAssertEqual(data.resolvedFrontSubtitleColor(), data.colorTitle)
        XCTAssertEqual(data.resolvedFrontAuthorColor(), data.colorTitle)
        XCTAssertEqual(data.resolvedBlurbColor(), data.colorBody)
        XCTAssertEqual(data.resolvedQuoteColor(), data.colorBody)
        XCTAssertEqual(data.resolvedQuoteAttributionColor(), data.colorBody)
        XCTAssertEqual(data.resolvedAuthorBioColor(), data.colorBody)
        XCTAssertEqual(data.resolvedSpineTitleColor(), data.colorBody)
        XCTAssertEqual(data.resolvedSpineAuthorColor(), data.colorBody)
    }

    func testLegacyFontsFeedTheBoxesThatUsedThem() {
        var data = CoverData()
        data.fontTitle = "Apple-Chancery"
        data.fontBold = "Galvji-Bold"
        data.fontRegular = "Galvji"

        XCTAssertEqual(data.resolvedFrontTitleFont(), "Apple-Chancery")
        XCTAssertEqual(data.resolvedFrontAuthorFont(), "Galvji-Bold")
        XCTAssertEqual(data.resolvedSpineTitleFont(), "Galvji-Bold")
        XCTAssertEqual(data.resolvedSpineAuthorFont(), "Galvji")
        // The back-cover blocks and the subtitle were hardcoded to Arial before the
        // per-box fields, so an old cover keeps that face rather than the body font.
        XCTAssertEqual(data.resolvedBlurbFont(), "Arial")
        XCTAssertEqual(data.resolvedFrontSubtitleFont(), "Arial")
    }

    func testABoxOwnValueWins() {
        var data = CoverData()
        data.colorTitle = "#000000"
        data.colorBody = "#000000"
        data.frontTitleFont = "Apple-Chancery"
        data.frontTitleColor = "#112233"
        data.blurbFont = "Galvji"
        data.blurbColor = "#445566"
        data.spineAuthorFont = "Times-Roman"
        data.spineAuthorColor = "#778899"

        XCTAssertEqual(data.resolvedFrontTitleFont(), "Apple-Chancery")
        XCTAssertEqual(data.resolvedFrontTitleColor(), "#112233")
        XCTAssertEqual(data.resolvedBlurbFont(), "Galvji")
        XCTAssertEqual(data.resolvedBlurbColor(), "#445566")
        XCTAssertEqual(data.resolvedSpineAuthorFont(), "Times-Roman")
        XCTAssertEqual(data.resolvedSpineAuthorColor(), "#778899")
    }

    func testAttributionSizeDefaultsAndRoutesPerBinding() {
        var data = CoverData()
        XCTAssertEqual(
            data.resolvedQuoteAttributionFontSizePoints(),
            CoverLayoutDefaults.backQuoteAttributionFontSizePoints)

        data.quoteAttributionFontSizePoints = 24
        XCTAssertEqual(data.resolvedQuoteAttributionFontSizePoints(), 24)

        data.bindingType = .hc
        XCTAssertEqual(
            data.resolvedQuoteAttributionFontSizePoints(),
            CoverLayoutDefaults.backQuoteAttributionFontSizePoints,
            "The hardcover keeps its own size until one is set")

        data.hcQuoteAttributionFontSizePoints = 18
        XCTAssertEqual(data.resolvedQuoteAttributionFontSizePoints(), 18)
        data.bindingType = .pb
        XCTAssertEqual(data.resolvedQuoteAttributionFontSizePoints(), 24)
    }

    func testStylesSurviveAYAMLRoundTrip() throws {
        var data = CoverData()
        data.frontTitleFont = "Apple-Chancery"
        data.frontTitleColor = "#112233"
        data.blurbFont = "Galvji"
        data.blurbColor = "#445566"
        data.quoteAttributionColor = "#778899"
        data.spineAuthorFont = "Times-Roman"

        let yaml = try YAMLEncoder().encode(data)
        let decoded = try YAMLDecoder().decode(CoverData.self, from: yaml)

        XCTAssertEqual(decoded, data)
    }

    func testAnUnsetStyleWritesNoKey() throws {
        let yaml = try YAMLEncoder().encode(CoverData())

        XCTAssertFalse(yaml.contains("front_title_font"))
        XCTAssertFalse(yaml.contains("blurb_color"))
        XCTAssertFalse(yaml.contains("spine_author_font"))
    }

    func testInvalidPerBoxColourIsAnError() {
        var data = CoverData()
        data.blurbColor = "not-a-color"

        let issues = Validation.validate(data)

        XCTAssertTrue(
            issues.contains { $0.field == "blurb_color" && $0.severity == .error },
            "A per-box color that is not HEX must be an error")
    }

    func testMissingPerBoxFontIsAWarning() {
        var data = CoverData()
        data.spineAuthorFont = "EBGaramond12-AllSC"

        let issues = Validation.validate(data)

        XCTAssertTrue(
            issues.contains { $0.field == "spine_author_font" && $0.severity == .warning },
            "A per-box font the system cannot resolve must be reported")
    }
}
