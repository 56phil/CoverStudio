import AppKit
import CoreText
import XCTest

@testable import CoverStudio

final class FontResolverTests: XCTestCase {
    func testResolvesAnInstalledFontByName() {
        XCTAssertEqual(FontResolver.postScriptName(for: "Helvetica", relativeTo: nil), "Helvetica")
        XCTAssertNil(FontResolver.postScriptName(for: "No-Such-Font-XYZ", relativeTo: nil))
        XCTAssertNil(FontResolver.postScriptName(for: "   ", relativeTo: nil))
    }

    /// A project can point at a font file; it is registered and then behaves like an
    /// installed face, and validation stops warning about it.
    func testResolvesAFontFileAndValidationAcceptsIt() throws {
        let helvetica = try XCTUnwrap(NSFont(name: "Helvetica", size: 12))
        let url = try XCTUnwrap(CTFontCopyAttribute(helvetica, kCTFontURLAttribute) as? URL)

        let name = try XCTUnwrap(FontResolver.postScriptName(forFileAt: url.path))
        XCTAssertFalse(name.isEmpty)

        var data = CoverData()
        data.fontBold = url.path
        XCTAssertFalse(
            Validation.validate(data).contains { $0.field == "font_bold" },
            "A readable font file must satisfy the font check")
    }

    func testAPathThatIsNotAFontIsReported() {
        var data = CoverData()
        data.fontBold = "/tmp/not-a-font-\(UUID().uuidString).ttf"

        XCTAssertTrue(Validation.validate(data).contains { $0.field == "font_bold" })
    }
}
