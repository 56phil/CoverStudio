import Foundation

// ── KDP Hardcover Template Defaults ──────────────────────────────────
// These are the exact output from KDP's cover template calculator.
// Hinge (0.394") and wrap (0.591") are constant across all trim sizes.
// Front cover is trim + 0.197" wide, trim + 0.236" tall.
// Full cover = frontWidth×2 + spine + wrap×2 (hinge is a fold within the total width).
// Spine width comes from the calculator and varies by page count.
//
// They live here rather than in the Setup tab so the editor's displayed values and
// `CoverData.materializeHardcoverTemplate()` come from one source.

struct HCDefaults {
    let frontWidth: Double
    let frontHeight: Double
    let hingeWidth: Double = 0.394
    let wrapWidth: Double = 0.591

    /// Spine width computed from page count using KDP's hardcover formula:
    /// page block (pages × paper thickness) + 0.189" board allowance.
    /// Verified against KDP's calculator: 100 pages B&W white → 0.4142".
    func spineWidth(
        for pageCount: Int, interior: InteriorType = .blackWhite, paper: PaperType = .white
    ) -> Double {
        Double(pageCount) * (spineMultipliers[interior]?[paper] ?? 0.002252) + 0.189
    }

    /// Full cover width = front×2 + spine + wrap×2 (hinge does NOT add width)
    func fullWidth(
        for pageCount: Int, interior: InteriorType = .blackWhite, paper: PaperType = .white
    ) -> Double {
        frontWidth * 2 + spineWidth(for: pageCount, interior: interior, paper: paper) + wrapWidth
            * 2
    }

    /// Full cover height = front height + wrap×2
    var fullHeight: Double {
        frontHeight + wrapWidth * 2
    }

    init(trimWidth: Double, trimHeight: Double) {
        frontWidth = trimWidth + 0.197
        frontHeight = trimHeight + 0.236
    }
}

enum CoverLayoutDefaults {
    // Front cover anchors. Positive offset values still move from these anchors.
    static let frontTitleTopInches = 0.72
    static let frontSubtitleGapInches = 0.42 + (80.0 / 300.0)
    static let frontAuthorBottomInches = 0.57

    // Spine anchors.
    static let spineTitleTopInches = 0.9
    static let spineAuthorBottomInches = 0.85
    static let spineColorExtensionInches = 0.25

    // Back cover anchors.
    static let backBlurbTopInches = 0.5
    static let backQuoteGapInches = 42.0 / 300.0
    static let backQuoteAttributionGapInches = 60.0 / 300.0
    static let backAuthorBioBottomInches = 2.5
    static let backAuthorBioParagraphGapPoints = 8.0
    static let backAuthorPhotoSizeInches = 1.18
    static let backBarcodeBottomMarginInches = 0.25

    // Back cover text sizes, in points at the render DPI (300). The renderer
    // converts with px(), so 1pt here is 1px on the cover rather than a
    // typographic point. These are the sizes the renderer hardcoded before the
    // size became configurable, so an unset field reproduces the old output
    // exactly.
    static let backBlurbFontSizePoints = 43.0
    static let backQuoteFontSizePoints = 38.0
    static let backAuthorBioFontSizePoints = 32.0

    /// The quote is scaled down to fit the panel when it is too wide. These bound
    /// that reduction so a long quote shrinks rather than overflowing.
    static let backQuoteMinFontSizePoints = 14.0
    static let backQuoteAttributionFontSizePoints = 30.0
}
