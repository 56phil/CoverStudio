import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Materializes a front-cover image copy fitted to the current front-panel dimensions.
///
/// The copy lives next to the source image and is named `<base>-fitted.png`, so the
/// original base art is never modified. Auto mode cover-fits when the source aspect is
/// close to the panel, stretches otherwise, matching how the renderer draws the image.
///
/// The check whether the existing copy is still current reads only file headers and
/// attributes: decoding a 300 DPI panel to compare two integers costs tens of megabytes
/// and is exactly the work this type exists to avoid.
enum FrontImageFitter {

    /// Everything the fitted copy depends on, and nothing else. The editor re-runs the
    /// update only when this value changes, so typing copy or moving a text offset —
    /// which changes the document — never touches image files.
    struct Request: Equatable {
        let sourcePath: String
        let fit: FrontImageFit
        let panelWidth: Int
        let panelHeight: Int
        let relativeTo: URL?

        init?(data: CoverData, relativeTo: URL?) {
            guard !data.frontCoverImage.isEmpty,
                let geometry = try? computeGeometry(from: data)
            else {
                return nil
            }
            sourcePath = data.frontCoverImage
            fit = data.frontImageFit
            panelWidth = geometry.frontImageWidth
            panelHeight = geometry.totalHeight
            self.relativeTo = relativeTo
        }

        func update() -> String? {
            FrontImageFitter.updateFittedImage(
                sourcePath: sourcePath,
                fit: fit,
                panelWidth: panelWidth,
                panelHeight: panelHeight,
                relativeTo: relativeTo
            )
        }
    }

    /// The path a fitted copy would have, without creating it.
    static func fittedPath(for sourceURL: URL) -> URL {
        sourceURL
            .deletingLastPathComponent()
            .appendingPathComponent(
                sourceURL.deletingPathExtension().lastPathComponent + "-fitted.png")
    }

    /// The project-relative path to the fitted copy for `imagePath`, if one exists.
    static func relativeFittedPath(for imagePath: String, relativeTo sourceURL: URL?) -> String? {
        let resolved = ProjectManager.resolveImagePath(imagePath, relativeTo: sourceURL)
        let fitted = fittedPath(for: URL(fileURLWithPath: resolved))
        guard FileManager.default.fileExists(atPath: fitted.path) else { return nil }
        return ProjectManager.makeRelativePath(fitted, relativeTo: sourceURL)
    }

    /// Pixel size from the image header, without decoding the pixels.
    static func pixelSize(atPath path: String) -> (width: Int, height: Int)? {
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
                as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int,
            let height = properties[kCGImagePropertyPixelHeight] as? Int
        else {
            return nil
        }
        return (width, height)
    }

    /// The fit mode stamped into a fitted copy when it was written. Without it a mode
    /// change on the same panel size and source file kept the old pixels in place.
    static func stampedMode(atPath path: String) -> String? {
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
                as? [CFString: Any],
            let png = properties[kCGImagePropertyPNGDictionary] as? [CFString: Any]
        else {
            return nil
        }
        return png[kCGImagePropertyPNGDescription] as? String
    }

    /// True when the fitted copy was written at or after the source's last modification.
    private static func fittedModified(after fitted: URL, source: String) -> Bool {
        guard let fittedAttrs = try? FileManager.default.attributesOfItem(atPath: fitted.path),
            let sourceAttrs = try? FileManager.default.attributesOfItem(atPath: source),
            let fittedDate = (fittedAttrs[.creationDate] as? Date)
                ?? (fittedAttrs[.modificationDate] as? Date),
            let sourceDate = sourceAttrs[.modificationDate] as? Date
        else {
            return false
        }
        return fittedDate >= sourceDate
    }

    /// (Re)generate the fitted copy when the front-panel dimensions, the fit mode, or
    /// the source image changed since it was last created. Returns the fitted path, or
    /// nil when there is no readable source image.
    ///
    /// The panel is the full-height front side the renderer draws: front width plus bleed
    /// (outer cover edge to spine) by total cover height. Pixels at the geometry DPI.
    @discardableResult
    static func updateFittedImage(
        sourcePath: String,
        fit: FrontImageFit,
        panelWidth: Int,
        panelHeight: Int,
        dpi: Int = 300,
        relativeTo sourceURL: URL?
    ) -> String? {
        guard !sourcePath.isEmpty else { return nil }
        let resolved = ProjectManager.resolveImagePath(sourcePath, relativeTo: sourceURL)
        guard let (sourceWidth, sourceHeight) = pixelSize(atPath: resolved) else { return nil }
        let source = URL(fileURLWithPath: resolved)
        let fitted = fittedPath(for: source)
        let mode = fit.resolved(
            sourceWidth: sourceWidth, sourceHeight: sourceHeight,
            panelWidth: panelWidth, panelHeight: panelHeight
        )

        if let size = pixelSize(atPath: fitted.path),
            size.width == panelWidth,
            size.height == panelHeight,
            stampedMode(atPath: fitted.path) == mode.rawValue,
            fittedModified(after: fitted, source: resolved)
        {
            // Current when the pixels match the panel and the source has not changed since.
            return fitted.path
        }

        guard
            let imageSource = CGImageSourceCreateWithURL(source as CFURL, nil),
            let sourceImage = CGImageSourceCreateImageAtIndex(imageSource, 0, nil)
        else {
            return nil
        }

        let ctx = CGContext(
            data: nil, width: panelWidth, height: panelHeight,
            bitsPerComponent: 8, bytesPerRow: panelWidth * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        guard let ctx else { return nil }

        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: panelWidth, height: panelHeight))

        if mode == .stretch {
            ctx.draw(sourceImage, in: CGRect(x: 0, y: 0, width: panelWidth, height: panelHeight))
        } else if mode == .fit {
            // Contain: whole source visible, centered on a black letterbox.
            let scale = min(
                CGFloat(panelWidth) / CGFloat(sourceWidth),
                CGFloat(panelHeight) / CGFloat(sourceHeight))
            let sw = CGFloat(sourceWidth) * scale
            let sh = CGFloat(sourceHeight) * scale
            ctx.draw(
                sourceImage,
                in: CGRect(
                    x: (CGFloat(panelWidth) - sw) / 2,
                    y: (CGFloat(panelHeight) - sh) / 2,
                    width: sw,
                    height: sh))
        } else {
            let scale = max(
                CGFloat(panelWidth) / CGFloat(sourceWidth),
                CGFloat(panelHeight) / CGFloat(sourceHeight))
            let sw = CGFloat(sourceWidth) * scale
            let sh = CGFloat(sourceHeight) * scale
            ctx.draw(
                sourceImage,
                in: CGRect(
                    x: (CGFloat(panelWidth) - sw) / 2, y: (CGFloat(panelHeight) - sh) / 2,
                    width: sw, height: sh))
        }

        guard let fittedImage = ctx.makeImage() else { return nil }
        guard
            let dest = CGImageDestinationCreateWithURL(
                fitted as CFURL, UTType.png.identifier as CFString, 1, nil)
        else {
            return nil
        }
        let properties: [CFString: Any] = [
            kCGImagePropertyDPIWidth: dpi,
            kCGImagePropertyDPIHeight: dpi,
            kCGImagePropertyPNGDictionary: [
                kCGImagePropertyPNGDescription: mode.rawValue
            ],
        ]
        CGImageDestinationAddImage(dest, fittedImage, properties as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return fitted.path
    }
}

/// Serializes fitted-image writes. A request that started earlier must not land on top
/// of a newer one, and an actor's executor keeps the work off the main thread.
actor FittedImageWriter {
    static let shared = FittedImageWriter()

    func update(_ request: FrontImageFitter.Request) {
        _ = request.update()
    }
}
