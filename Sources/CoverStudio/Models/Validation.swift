import AppKit
import Foundation

struct Validation {
    struct Issue {
        enum Severity: String {
            case error, warning, info
        }
        let severity: Severity
        let field: String
        let message: String
    }

    static func validate(_ data: CoverData, sourceURL: URL? = nil) -> [Issue] {
        var issues: [Issue] = []

        // Custom trim
        if data.trimSize == .custom {
            if data.customTrimWidthInches <= 0 {
                issues.append(
                    Issue(
                        severity: .error, field: "custom_trim_width_inches",
                        message: "Must be greater than zero."))
            }
            if data.customTrimHeightInches <= 0 {
                issues.append(
                    Issue(
                        severity: .error, field: "custom_trim_height_inches",
                        message: "Must be greater than zero."))
            }
            if data.customSpineWidthInches < 0 {
                issues.append(
                    Issue(
                        severity: .error, field: "custom_spine_width_inches",
                        message: "Cannot be negative."))
            }
            if data.customBleedInches < 0 {
                issues.append(
                    Issue(
                        severity: .error, field: "custom_bleed_inches",
                        message: "Cannot be negative."))
            }
            if data.customSafeMarginInches < 0 {
                issues.append(
                    Issue(
                        severity: .error, field: "custom_safe_margin_inches",
                        message: "Cannot be negative."))
            }
        }

        // Paper. A hand-edited file can name a paper its interior does not offer
        // (Standard Color on Cream), and the renderer then has no spine width for it.
        if !data.availablePaperTypes.contains(data.paperType) {
            let available = data.availablePaperTypes.map(\.label).joined(separator: ", ")
            issues.append(
                Issue(
                    severity: .error, field: "paper_type",
                    message:
                        "\(data.interiorType.label) is not available on \(data.paperType.label.lowercased()) paper. Use \(available)."
                ))
        }

        // Page count
        if data.resolvedPageCount() < 24 {
            issues.append(
                Issue(
                    severity: .error, field: "page_count",
                    message: "Print books usually require at least 24 pages."))
        }

        // Spine width against the page count. A spine that disagrees with the interior
        // prints a wrap that does not fit the book, and this is the only place that
        // knows the page count; the renderer just draws whatever it is told.
        let pages = data.resolvedPageCount()
        if data.bindingType == .hc, let templateSpine = data.templateSpineWidth {
            let expected = data.hardcoverDefaults.spineWidth(
                for: pages, interior: data.interiorType, paper: data.paperType)
            if abs(templateSpine - expected) > 0.02 {
                issues.append(
                    Issue(
                        severity: .warning, field: "template_spine_width",
                        message:
                            "Template spine is \(format(templateSpine))in but \(pages) pages give \(format(expected))in. Check the page count or the template."
                    ))
            }
        } else if data.bindingType == .pb, data.customSpineWidthInches > 0,
            let perPage = spineMultipliers[data.interiorType]?[data.paperType]
        {
            let expected = Double(pages) * perPage
            if abs(data.customSpineWidthInches - expected) > 0.02 {
                issues.append(
                    Issue(
                        severity: .warning, field: "custom_spine_width_inches",
                        message:
                            "Spine width is \(format(data.customSpineWidthInches))in but \(pages) pages give \(format(expected))in. Check the page count or the spine width."
                    ))
            }
        }

        // Front cover image
        if data.frontCoverImage.isEmpty {
            issues.append(
                Issue(
                    severity: .error, field: "front_cover_image",
                    message: "Front cover image is required."))
        } else {
            let resolved = ProjectManager.resolveImagePath(
                data.frontCoverImage, relativeTo: sourceURL)
            if !FileManager.default.fileExists(atPath: resolved) {
                issues.append(
                    Issue(
                        severity: .error, field: "front_cover_image",
                        message: "Image does not exist: \(data.frontCoverImage)"))
            }
        }

        // Author photo
        if !data.authorPhoto.isEmpty {
            let resolved = ProjectManager.resolveImagePath(data.authorPhoto, relativeTo: sourceURL)
            if !FileManager.default.fileExists(atPath: resolved) {
                issues.append(
                    Issue(
                        severity: .warning, field: "author_photo",
                        message: "Author photo path does not exist."))
            }
        }

        issues.append(contentsOf: resolutionIssues(for: data, sourceURL: sourceURL))

        // Colors. The shared title/body colors are always checked; a text box that
        // names its own color is checked under its own field.
        for (key, color, label) in [
            ("color_title", data.colorTitle, "Front text color"),
            ("color_body", data.colorBody, "Back and spine text color"),
        ] {
            if !isValidHexColor(color) {
                issues.append(
                    Issue(
                        severity: .error, field: key,
                        message: "\(label) must be a HEX color such as #daa520."))
            }
        }
        for (key, color, label) in [
            ("front_title_color", data.frontTitleColor, "Title color"),
            ("front_subtitle_color", data.frontSubtitleColor, "Subtitle color"),
            ("front_author_color", data.frontAuthorColor, "Author color"),
            ("blurb_color", data.blurbColor, "Blurb color"),
            ("quote_color", data.quoteColor, "Quote color"),
            ("quote_attribution_color", data.quoteAttributionColor, "Attribution color"),
            ("author_bio_color", data.authorBioColor, "Author bio color"),
            ("spine_title_color", data.spineTitleColor, "Spine title color"),
            ("spine_author_color", data.spineAuthorColor, "Spine author color"),
        ] where !color.trimmingCharacters(in: .whitespaces).isEmpty {
            if !isValidHexColor(color) {
                issues.append(
                    Issue(
                        severity: .error, field: key,
                        message: "\(label) must be a HEX color such as #daa520."))
            }
        }
        let spineColor = data.spineColor.trimmingCharacters(in: .whitespaces)
        if !spineColor.isEmpty, spineColor.lowercased() != "auto",
            !isValidHexColor(spineColor)
        {
            issues.append(
                Issue(
                    severity: .error, field: "spine_color",
                    message: "Spine color must be a HEX color such as #6C1715, or auto."))
        }

        // Hardcover template
        if data.bindingType == .hc {
            let templateFields: [(String, Double?)] = [
                ("template_full_cover_width", data.templateFullCoverWidth),
                ("template_full_cover_height", data.templateFullCoverHeight),
                ("template_front_cover_width", data.templateFrontCoverWidth),
                ("template_front_cover_height", data.templateFrontCoverHeight),
                ("template_spine_width", data.templateSpineWidth),
                ("template_hinge_width", data.templateHingeWidth),
                ("template_wrap_width", data.templateWrapWidth),
            ]
            for (key, value) in templateFields where value == nil {
                issues.append(
                    Issue(
                        severity: .error, field: key,
                        message: "Hardcover requires this template dimension."))
            }
        }

        // Fonts. A value is a PostScript or family name, or a path to a font file; when
        // it resolves to neither, the renderer substitutes a system font and the cover
        // silently changes typeface. `font_bold: EBGaramond12-AllSC` in a real project
        // rendered Helvetica this way, with no diagnostic at all.
        for (field, name) in [
            ("font_title", data.fontTitle),
            ("font_bold", data.fontBold),
            ("font_regular", data.fontRegular),
            ("font_italic", data.fontItalic),
            ("front_title_font", data.frontTitleFont),
            ("front_subtitle_font", data.frontSubtitleFont),
            ("front_author_font", data.frontAuthorFont),
            ("blurb_font", data.blurbFont),
            ("quote_font", data.quoteFont),
            ("quote_attribution_font", data.quoteAttributionFont),
            ("author_bio_font", data.authorBioFont),
            ("spine_title_font", data.spineTitleFont),
            ("spine_author_font", data.spineAuthorFont),
        ] where !name.trimmingCharacters(in: .whitespaces).isEmpty {
            if FontResolver.postScriptName(for: name, relativeTo: sourceURL) == nil {
                issues.append(
                    Issue(
                        severity: .warning, field: field,
                        message:
                            "Font \"\(name)\" is not installed and is not a readable font file; the renderer substitutes a system font."
                    ))
            }
        }

        // Custom trim info
        if data.trimSize == .custom {
            issues.append(
                Issue(
                    severity: .info, field: "trim_size",
                    message:
                        "Using a custom size. Check your printer’s bleed, spine, and safe-area requirements."
                ))
        }

        // Scale fields
        for (field, scale) in [
            ("front_title_scale", data.frontTitleScale),
            ("front_subtitle_scale", data.frontSubtitleScale),
            ("front_author_scale", data.frontAuthorScale),
            ("hc_front_title_scale", data.hcFrontTitleScale),
            ("hc_front_subtitle_scale", data.hcFrontSubtitleScale),
            ("hc_front_author_scale", data.hcFrontAuthorScale),
        ] where scale <= 0 {
            issues.append(
                Issue(
                    severity: .warning, field: field,
                    message: "Scale is 0 or negative — text will be invisible or mirrored."))
        }

        // Blurb warning
        if data.resolvedBlurb().isEmpty {
            issues.append(
                Issue(severity: .warning, field: "blurb", message: "Back-cover blurb is empty."))
        }

        // Font sizes. A negative size would be encoded but means nothing, and an
        // absurd one is worth flagging before it clips the copy.
        for (field, size) in [
            ("blurb_font_size_points", data.blurbFontSizePoints),
            ("hc_blurb_font_size_points", data.hcBlurbFontSizePoints),
            ("quote_font_size_points", data.quoteFontSizePoints),
            ("hc_quote_font_size_points", data.hcQuoteFontSizePoints),
            ("quote_attribution_font_size_points", data.quoteAttributionFontSizePoints),
            ("hc_quote_attribution_font_size_points", data.hcQuoteAttributionFontSizePoints),
            ("author_bio_font_size_points", data.authorBioFontSizePoints),
            ("hc_author_bio_font_size_points", data.hcAuthorBioFontSizePoints),
        ] {
            if size < 0 {
                issues.append(
                    Issue(
                        severity: .error, field: field,
                        message: "Font size cannot be negative. Use 0 for the default."))
            } else if size > 0 && size < 6 {
                issues.append(
                    Issue(
                        severity: .warning, field: field,
                        message: "Font size \(Int(size))pt is too small to read in print."))
            }
        }

        return issues
    }

    private static let hexColorRegex = try! NSRegularExpression(pattern: "^#?[0-9a-fA-F]{6}$")

    /// Below this, art prints soft; 300 is the target, with room for the bleed.
    private static let minimumPrintDPI = 250.0

    /// Warn when an image is too small for the size it is printed at.
    ///
    /// A path that exists is not enough: a 900 px image across a 6 in panel prints at
    /// about 150 DPI, and nothing else in the tool would say so.
    private static func resolutionIssues(
        for data: CoverData, sourceURL: URL?
    ) -> [Issue] {
        guard let geometry = try? computeGeometry(from: data) else { return [] }
        var issues: [Issue] = []

        if !data.frontCoverImage.isEmpty,
            let size = imageSize(data.frontCoverImage, sourceURL)
        {
            let panelWidth = Double(geometry.frontImageWidth) / Double(geometry.dpi)
            let panelHeight = Double(geometry.totalHeight) / Double(geometry.dpi)
            let dpi = min(Double(size.width) / panelWidth, Double(size.height) / panelHeight)
            if dpi < minimumPrintDPI {
                let neededWidth = Int((panelWidth * 300).rounded())
                let neededHeight = Int((panelHeight * 300).rounded())
                issues.append(
                    Issue(
                        severity: .warning, field: "front_cover_image",
                        message:
                            "Front art is \(size.width) × \(size.height) px, about \(Int(dpi)) DPI across the \(format(panelWidth)) × \(format(panelHeight)) in panel. Use at least \(neededWidth) × \(neededHeight) px for 300 DPI."
                    ))
            }
        }

        if !data.authorPhoto.isEmpty, data.authorPhotoScaleInches > 0,
            let size = imageSize(data.authorPhoto, sourceURL)
        {
            let required = data.authorPhotoScaleInches * 300
            let shortest = Double(min(size.width, size.height))
            if shortest < required * (minimumPrintDPI / 300) {
                let needed = Int(required.rounded())
                issues.append(
                    Issue(
                        severity: .warning, field: "author_photo",
                        message:
                            "Author photo is \(size.width) × \(size.height) px for a \(format(data.authorPhotoScaleInches)) in photo. Use at least \(needed) × \(needed) px for 300 DPI."
                    ))
            }
        }

        return issues
    }

    private static func imageSize(
        _ path: String, _ sourceURL: URL?
    ) -> (width: Int, height: Int)? {
        let resolved = ProjectManager.resolveImagePath(path, relativeTo: sourceURL)
        guard let size = FrontImageFitter.pixelSize(atPath: resolved), size.width > 0,
            size.height > 0
        else {
            return nil
        }
        return size
    }

    private static func format(_ inches: Double) -> String {
        String(format: "%.3f", inches)
    }

    private static func isValidHexColor(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespaces)
        return hexColorRegex.firstMatch(
            in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)) != nil
    }
}
