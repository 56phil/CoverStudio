import CoreGraphics
import XCTest

@testable import CoverStudio

final class PageCountTests: XCTestCase {
    private var pages: [URL] = []

    override func tearDownWithError() throws {
        for url in pages {
            try? FileManager.default.removeItem(at: url)
        }
        pages.removeAll()
        try super.tearDownWithError()
    }

    func testCountsThePagesOfAPDF() throws {
        let url = try writePDF(pages: 3)
        XCTAssertEqual(try PDFPageCount.count(atPath: url.path), 3)
    }

    func testAPathThatIsNotAPDFIsRejected() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("not-a-pdf-\(UUID().uuidString).pdf")
        try "not a pdf".write(to: url, atomically: true, encoding: .utf8)
        pages.append(url)

        XCTAssertThrowsError(try PDFPageCount.count(atPath: url.path))
    }

    func testAMissingFileIsRejected() {
        XCTAssertThrowsError(
            try PDFPageCount.count(atPath: "/tmp/missing-\(UUID().uuidString).pdf"))
    }

    private func writePDF(pages count: Int) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("interior-\(UUID().uuidString).pdf")
        self.pages.append(url)

        var box = CGRect(x: 0, y: 0, width: 300, height: 400)
        let consumer = try XCTUnwrap(CGDataConsumer(url: url as CFURL))
        let context = try XCTUnwrap(CGContext(consumer: consumer, mediaBox: &box, nil))
        for _ in 0..<count {
            context.beginPDFPage(nil)
            context.endPDFPage()
        }
        context.closePDF()
        return url
    }
}
