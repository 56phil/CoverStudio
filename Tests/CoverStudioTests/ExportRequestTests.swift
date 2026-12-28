import CoreGraphics
import XCTest

@testable import CoverStudio

/// The export job the window hands to a background task.
final class ExportRequestTests: XCTestCase {
    private var directory: URL?

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ExportRequestTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: directory!, withIntermediateDirectories: true)
        try super.setUpWithError()
    }

    override func tearDownWithError() throws {
        if let directory {
            try? FileManager.default.removeItem(at: directory)
        }
        try super.tearDownWithError()
    }

    func testEveryFormatIsWrittenFromOneRender() throws {
        let files = try request(
            prependBinding: false, pdf: true, png: true, jpg: true, kindle: true
        )
        .run()

        XCTAssertEqual(
            files.map(\.lastPathComponent).sorted(),
            ["cover.jpg", "cover.pdf", "cover.png", "kindle-cover.jpg"])
        for file in files {
            XCTAssertTrue(FileManager.default.fileExists(atPath: file.path), "missing \(file.path)")
        }
    }

    func testTheBindingPrefixCoversTheWrapExportsOnly() throws {
        let files = try request(
            binding: .hc, prependBinding: true, png: true, kindle: true
        ).run()

        XCTAssertEqual(
            files.map(\.lastPathComponent).sorted(),
            ["hc-cover.png", "kindle-cover.jpg"],
            "the ebook cover replaces the binding prefix rather than taking one")
    }

    func testNoFormatsWritesNothing() throws {
        XCTAssertTrue(try request().run().isEmpty)
    }

    private func request(
        binding: BindingType = .pb,
        prependBinding: Bool = false,
        pdf: Bool = false,
        png: Bool = false,
        jpg: Bool = false,
        kindle: Bool = false
    ) -> ExportRequest {
        var data = CoverData()
        data.bindingType = binding
        data.trimSize = .fiveX8
        data.pbPageCount = 100
        data.hcPageCount = 100
        data.frontCoverImage = ""
        data.title = "Export"
        data.authorName = ""
        data.materializeHardcoverTemplate()
        return ExportRequest(
            data: data, sourceURL: nil, directory: directory!, baseName: "cover",
            prependBinding: prependBinding, binding: binding,
            pdf: pdf, png: png, jpg: jpg, kindle: kindle)
    }
}
