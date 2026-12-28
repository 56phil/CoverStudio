import XCTest

@testable import CoverStudio

final class HelpDocumentTests: XCTestCase {
    func testParsesHeadingsBulletsAndCode() {
        let blocks = HelpDocument.parse(
            """
            # Title

            One line
            wrapped.

            - first
            - second

            ```
            CoverStudio help
            ```
            """)

        XCTAssertEqual(
            blocks.map(\.kind),
            [.heading(1), .paragraph, .bullet, .bullet, .code])
        XCTAssertEqual(blocks[0].text, "Title")
        XCTAssertEqual(blocks[1].text, "One line wrapped.")
        XCTAssertEqual(blocks[2].text, "first")
        XCTAssertEqual(blocks[4].text, "CoverStudio help")
    }

    func testBundledHelpLoadsAndCoversEveryTab() throws {
        // The page is a resource: if it stops shipping, Help opens empty.
        let markdown = try XCTUnwrap(HelpDocument.bundled(), "HELP.md is missing from the bundle")
        let blocks = HelpDocument.parse(markdown)
        XCTAssertFalse(blocks.isEmpty)

        let headings = blocks.compactMap { block -> String? in
            if case .heading = block.kind { return block.text }
            return nil
        }
        for tab in ["Fonts", "Setup", "Front", "Back", "Spine"] {
            XCTAssertTrue(headings.contains(tab), "The help page is missing the \(tab) tab")
        }
        XCTAssertTrue(headings.contains("Keyboard shortcuts"))
        XCTAssertTrue(headings.contains("Command line"))
    }

    func testInlineMarkdownKeepsEmphasis() {
        let text = HelpDocument.inline("Use **⌘S** to save `cover.md`.")
        XCTAssertEqual(String(text.characters), "Use ⌘S to save cover.md.")
    }
}
