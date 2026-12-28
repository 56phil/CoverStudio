import AppKit
import CoreGraphics
import XCTest

@testable import CoverStudio

/// Where the front-cover text lands. These render the real cover, because the
/// anchor is a coordinate the drawing primitives agree on, not a number they
/// expose.
final class RendererTextTests: XCTestCase {
    /// The corpus anchors the title's line box from its bottom, so a title large
    /// enough to start above the trim line was cut by the front-panel clip. It is
    /// pushed inside instead. (The whole geometry is pinned by the golden tests.)
    func testOversizedTitleIsClampedInsideTheTrim() throws {
        let data = try coverWithTitle("GO")  // short title, so fitFontSize reaches its max
        let geometry = try computeGeometry(from: data)
        let renderer = CoverRenderer(data: data, geometry: geometry)
        let cover = try XCTUnwrap(renderer.renderFullCover(includeGuides: false))

        let columns = Range(
            uncheckedBounds: (
                lower: geometry.frontLeft + geometry.frontWidth / 3,
                upper: geometry.frontLeft + geometry.frontWidth * 2 / 3
            ))
        let inkTop = try firstInkRow(in: cover, columns: columns)

        XCTAssertGreaterThan(
            inkTop, geometry.trimTop + 40,
            "A maximum-size title must be pushed off the trim edge, not flush against it")
    }

    private func coverWithTitle(_ title: String) throws -> CoverData {
        var data = CoverData()
        data.bindingType = .pb
        data.title = title
        data.authorName = ""
        data.frontCoverImage = ""
        data.spineColor = "#000000"
        return data
    }

    /// Topmost row of bright ink. `NSBitmapImageRep` row 0 is the top of the image,
    /// and the title is the only bright thing in the scanned columns.
    private func firstInkRow(in image: CGImage, columns: Range<Int>) throws -> Int {
        let representation = NSBitmapImageRep(cgImage: image)
        for row in 0..<representation.pixelsHigh {
            for column in columns where column < representation.pixelsWide {
                guard let color = representation.colorAt(x: column, y: row) else { continue }
                if color.brightnessComponent > 0.4 { return row }
            }
        }
        XCTFail("No title ink found on the front panel")
        return -1
    }
}
