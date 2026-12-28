import CoreGraphics
import Foundation

/// A whole export, packaged so it can run off the main actor.
///
/// The window renders and writes nothing itself: it builds one of these, runs it in
/// the background, and presents the result. Rendering the 300 DPI wrap and writing
/// PDF/PNG on the main actor froze the window for the duration of the export.
struct ExportRequest {
    let data: CoverData
    let sourceURL: URL?
    let directory: URL
    let baseName: String
    let prependBinding: Bool
    let binding: BindingType
    let pdf: Bool
    let png: Bool
    let jpg: Bool
    let kindle: Bool

    func run() throws -> [URL] {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let geometry = try computeGeometry(from: data)
        let renderer = CoverRenderer(data: data, geometry: geometry, sourceURL: sourceURL)
        let outputBaseName = prependBinding ? "\(binding.rawValue)-\(baseName)" : baseName

        // One render serves every format: the crops are cut from this image rather
        // than re-rendering the wrap for each output.
        var renderedWrap: CGImage?
        func wrap() throws -> CGImage {
            if let renderedWrap { return renderedWrap }
            guard let image = renderer.renderFullCover(includeGuides: false) else {
                throw CocoaError(.fileWriteUnknown)
            }
            renderedWrap = image
            return image
        }

        var exported: [URL] = []

        if pdf {
            let url = directory.appendingPathComponent("\(outputBaseName).pdf")
            try CoverExporter.exportPDF(
                image: try wrap(),
                widthInches: geometry.totalWidthInches,
                heightInches: geometry.totalHeightInches,
                to: url
            )
            exported.append(url)
        }

        if png {
            let url = directory.appendingPathComponent("\(outputBaseName).png")
            try CoverExporter.exportPNG(image: try wrap(), to: url)
            exported.append(url)
        }

        if jpg {
            guard let front = renderer.renderFrontCrop(of: try wrap()) else {
                throw CocoaError(.fileWriteUnknown)
            }
            let url = directory.appendingPathComponent("\(outputBaseName).jpg")
            try CoverExporter.exportJPG(image: front, to: url)
            exported.append(url)
        }

        if kindle {
            guard let cover = renderer.renderEbookCover(of: try wrap()) else {
                throw CocoaError(.fileWriteUnknown)
            }
            // `kindle` takes the place of the binding prefix: the ebook cover is
            // neither the paperback nor the hardcover wrap.
            let url = directory.appendingPathComponent(ExportNaming.ebook(base: baseName))
            try CoverExporter.exportJPG(image: cover, to: url)
            exported.append(url)
        }

        return exported
    }
}
