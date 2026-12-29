import Foundation
import Yams

let currentSchemaVersion = 2

/// One geometry value that each binding stores independently.
///
/// `hardcover` is nil while the hardcover has no value of its own, so it keeps
/// following the paperback. That is what makes `binding_type` a presentation
/// choice: switching it in the editor cannot rewrite the other binding's layout.
struct PerBinding: Equatable {
    var paperback: Double = 0
    var hardcover: Double?

    func resolved(_ binding: BindingType) -> Double {
        binding == .hc ? (hardcover ?? paperback) : paperback
    }

    mutating func set(_ value: Double, for binding: BindingType) {
        if binding == .hc {
            hardcover = value
        } else {
            paperback = value
        }
    }

    mutating func reset() {
        paperback = 0
        hardcover = nil
    }
}

struct CoverData: Codable, Equatable {
    var schemaVersion: Int = currentSchemaVersion

    // Binding
    var bindingType: BindingType = .pb
    var interiorType: InteriorType = .blackWhite
    var paperType: PaperType = .white
    var readingDirection: ReadingDirection = .ltr

    // Trim
    var platformPreset: Bool = true
    var trimSize: TrimPreset = .sixX9
    var customTrimWidthInches: Double = 6.0
    var customTrimHeightInches: Double = 9.0
    var customSpineWidthInches: Double = 0.0
    var customBleedInches: Double = 0.125
    var customSafeMarginInches: Double = 0.375

    // Page
    var pageCount: Int = 200
    var pbPageCount: Int = 200
    var hcPageCount: Int = 200

    // UI
    var uiUnits: Units = .inches
    var guideXOffsetInches: Double = 0.0

    func resolvedPageCount() -> Int {
        bindingType == .hc ? hcPageCount : pbPageCount
    }

    // Front cover — image
    var frontCoverImage: String = ""
    var frontCoverImageCentered: Bool = false
    var frontImageFit: FrontImageFit = .auto
    /// Extra inset (inches) around the visible front frame when `frontImageFit == .fit`.
    /// 0 = fill the visible frame edge-to-edge; positive values shrink it further.
    var frontImageFitInsetInches: Double = 0.0
    var frontCoverImageOffsetXInches: Double = 0.0
    var frontCoverImageOffsetYInches: Double = 0.0

    // Front cover — text
    var frontText: Bool = true
    var title: String = ""
    var subtitle: String = ""
    var authorName: String = ""
    var frontTitleOffsetXInches: Double = 0.0
    var frontTitleOffsetYInches: Double = 0.0
    var frontTitleCenterX: Bool = false
    var frontTitleCenterY: Bool = false
    var frontTitleScale: Double = 1.0
    var frontSubtitleOffsetXInches: Double = 0.0
    var frontSubtitleOffsetYInches: Double = 0.0
    var frontSubtitleCenterX: Bool = false
    var frontSubtitleCenterY: Bool = false
    var frontSubtitleScale: Double = 1.0
    var frontAuthorOffsetXInches: Double = 0.0
    var frontAuthorOffsetYInches: Double = 0.0
    var frontAuthorCenterX: Bool = false
    var frontAuthorCenterY: Bool = false
    var frontAuthorScale: Double = 1.0

    // Binding-specific overrides (hc_ prefixed keys in legacy cover.md)
    var hcFrontImageOffsetXInches: Double = 0.0
    var hcFrontImageOffsetYInches: Double = 0.0
    var hcFrontTitleOffsetXInches: Double = 0.0
    var hcFrontTitleOffsetYInches: Double = 0.0
    var hcFrontTitleCenterX: Bool = false
    var hcFrontTitleCenterY: Bool = false
    var hcFrontSubtitleOffsetXInches: Double = 0.0
    var hcFrontSubtitleOffsetYInches: Double = 0.0
    var hcFrontSubtitleCenterX: Bool = false
    var hcFrontSubtitleCenterY: Bool = false
    var hcFrontAuthorOffsetXInches: Double = 0.0
    var hcFrontAuthorOffsetYInches: Double = 0.0
    var hcFrontAuthorCenterX: Bool = false
    var hcFrontAuthorCenterY: Bool = false
    var hcFrontTitleScale: Double = 1.0
    var hcFrontSubtitleScale: Double = 1.0
    var hcFrontAuthorScale: Double = 1.0

    // Resolve offset based on current binding type (hc uses binding-specific overrides)
    func resolvedOffsetX() -> Double {
        if bindingType == .hc { return hcFrontTitleOffsetXInches }
        return frontTitleOffsetXInches
    }
    func resolvedOffsetY() -> Double {
        if bindingType == .hc { return hcFrontTitleOffsetYInches }
        return frontTitleOffsetYInches
    }
    func resolvedTitleScale() -> Double {
        if bindingType == .hc { return hcFrontTitleScale }
        return frontTitleScale
    }
    func resolvedTitleCenterX() -> Bool {
        if bindingType == .hc { return hcFrontTitleCenterX }
        return frontTitleCenterX
    }
    func resolvedTitleCenterY() -> Bool {
        if bindingType == .hc { return hcFrontTitleCenterY }
        return frontTitleCenterY
    }
    func resolvedAuthorOffsetX() -> Double {
        if bindingType == .hc { return hcFrontAuthorOffsetXInches }
        return frontAuthorOffsetXInches
    }
    func resolvedAuthorOffsetY() -> Double {
        if bindingType == .hc { return hcFrontAuthorOffsetYInches }
        return frontAuthorOffsetYInches
    }
    func resolvedAuthorScale() -> Double {
        if bindingType == .hc { return hcFrontAuthorScale }
        return frontAuthorScale
    }
    func resolvedAuthorCenterX() -> Bool {
        if bindingType == .hc { return hcFrontAuthorCenterX }
        return frontAuthorCenterX
    }
    func resolvedAuthorCenterY() -> Bool {
        if bindingType == .hc { return hcFrontAuthorCenterY }
        return frontAuthorCenterY
    }
    func resolvedSubtitleOffsetX() -> Double {
        if bindingType == .hc { return hcFrontSubtitleOffsetXInches }
        return frontSubtitleOffsetXInches
    }
    func resolvedSubtitleOffsetY() -> Double {
        if bindingType == .hc { return hcFrontSubtitleOffsetYInches }
        return frontSubtitleOffsetYInches
    }
    func resolvedSubtitleScale() -> Double {
        if bindingType == .hc { return hcFrontSubtitleScale }
        return frontSubtitleScale
    }
    func resolvedSubtitleCenterX() -> Bool {
        if bindingType == .hc { return hcFrontSubtitleCenterX }
        return frontSubtitleCenterX
    }
    func resolvedSubtitleCenterY() -> Bool {
        if bindingType == .hc { return hcFrontSubtitleCenterY }
        return frontSubtitleCenterY
    }
    func resolvedImageOffsetX() -> Double {
        if bindingType == .hc { return hcFrontImageOffsetXInches }
        return frontCoverImageOffsetXInches
    }
    func resolvedImageOffsetY() -> Double {
        if bindingType == .hc { return hcFrontImageOffsetYInches }
        return frontCoverImageOffsetYInches
    }
    /// The spine colour band's reach onto the front cover, in inches.
    ///
    /// A percentage of the front cover's width scales with the trim, which is what
    /// keeps a 5×8 paperback and a 6×9 hardcover looking like the same book.
    /// Zero percent keeps the fixed-inch field in charge.
    func resolvedSpineColorExtensionInches(frontWidthInches: Double) -> Double {
        guard spineColorExtensionPercent > 0 else { return spineColorExtensionInches }
        return frontWidthInches * spineColorExtensionPercent / 100
    }

    func resolvedBlurb() -> String {
        bindingType == .hc ? hcBlurb : blurb
    }
    func resolvedAuthorBio() -> String {
        bindingType == .hc ? hcAuthorBio : authorBio
    }

    // Back cover text sizes. A stored 0 means "unset", so the default applies and
    // a cover.md predating these fields renders exactly as it did before.
    func resolvedBlurbFontSizePoints() -> Double {
        let stored = bindingType == .hc ? hcBlurbFontSizePoints : blurbFontSizePoints
        return stored > 0 ? stored : CoverLayoutDefaults.backBlurbFontSizePoints
    }
    func resolvedQuoteFontSizePoints() -> Double {
        let stored = bindingType == .hc ? hcQuoteFontSizePoints : quoteFontSizePoints
        return stored > 0 ? stored : CoverLayoutDefaults.backQuoteFontSizePoints
    }
    func resolvedQuoteAttributionFontSizePoints() -> Double {
        let stored =
            bindingType == .hc ? hcQuoteAttributionFontSizePoints : quoteAttributionFontSizePoints
        return stored > 0 ? stored : CoverLayoutDefaults.backQuoteAttributionFontSizePoints
    }
    func resolvedAuthorBioFontSizePoints() -> Double {
        let stored = bindingType == .hc ? hcAuthorBioFontSizePoints : authorBioFontSizePoints
        return stored > 0 ? stored : CoverLayoutDefaults.backAuthorBioFontSizePoints
    }

    // Per-text-box style. Each box resolves its own value when set, otherwise the
    // shared default the renderer used before these fields existed. The fallbacks are
    // what make an old cover.md render identically: the back-cover blocks used Arial,
    // the subtitle used Arial, and the faces below were hardcoded to match.
    private func style(_ own: String, fallback: String) -> String {
        let trimmed = own.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? fallback : trimmed
    }
    private func sharedFont(_ value: String, default fallback: String) -> String {
        value.isEmpty ? fallback : value
    }

    func resolvedFrontTitleFont() -> String {
        style(frontTitleFont, fallback: sharedFont(fontTitle, default: "Arial Black"))
    }
    func resolvedFrontSubtitleFont() -> String {
        style(frontSubtitleFont, fallback: "Arial")
    }
    func resolvedFrontAuthorFont() -> String {
        style(frontAuthorFont, fallback: sharedFont(fontBold, default: "Arial"))
    }
    func resolvedBlurbFont() -> String { style(blurbFont, fallback: "Arial") }
    func resolvedQuoteFont() -> String { style(quoteFont, fallback: "Arial") }
    func resolvedQuoteAttributionFont() -> String {
        style(quoteAttributionFont, fallback: "Arial")
    }
    func resolvedAuthorBioFont() -> String { style(authorBioFont, fallback: "Arial") }
    func resolvedSpineTitleFont() -> String {
        style(spineTitleFont, fallback: sharedFont(fontBold, default: "Arial"))
    }
    func resolvedSpineAuthorFont() -> String {
        style(spineAuthorFont, fallback: sharedFont(fontRegular, default: "Arial"))
    }

    func resolvedFrontTitleColor() -> String { style(frontTitleColor, fallback: colorTitle) }
    func resolvedFrontSubtitleColor() -> String {
        style(frontSubtitleColor, fallback: colorTitle)
    }
    func resolvedFrontAuthorColor() -> String { style(frontAuthorColor, fallback: colorTitle) }
    func resolvedBlurbColor() -> String { style(blurbColor, fallback: colorBody) }
    func resolvedQuoteColor() -> String { style(quoteColor, fallback: colorBody) }
    func resolvedQuoteAttributionColor() -> String {
        style(quoteAttributionColor, fallback: colorBody)
    }
    func resolvedAuthorBioColor() -> String { style(authorBioColor, fallback: colorBody) }
    func resolvedSpineTitleColor() -> String { style(spineTitleColor, fallback: colorBody) }
    func resolvedSpineAuthorColor() -> String { style(spineAuthorColor, fallback: colorBody) }

    // Spine
    var spineText: Bool = true
    var spineColor: String = "auto"
    var spineTextOffsetInches: Double = 0.0
    var spineColorExtensionInches: Double = CoverLayoutDefaults.spineColorExtensionInches
    /// The band's reach onto the front cover as a percentage of the front cover's
    /// width. Non-zero wins over `spineColorExtensionInches`, so the band keeps its
    /// proportion when the paperback and the hardcover are different trims.
    var spineColorExtensionPercent: Double = 0.0
    var spineTitleOffsetX = PerBinding()
    var spineTitleOffsetY = PerBinding()
    var spineAuthorOffsetX = PerBinding()
    var spineAuthorOffsetY = PerBinding()

    // Routed through the active binding. Reading while the editor shows the
    // hardcover returns the hardcover's own value, or the paperback's when it has
    // none; writing stores it under the active binding only.
    var spineTitleOffsetXInches: Double {
        get { spineTitleOffsetX.resolved(bindingType) }
        set { spineTitleOffsetX.set(newValue, for: bindingType) }
    }
    var spineTitleOffsetYInches: Double {
        get { spineTitleOffsetY.resolved(bindingType) }
        set { spineTitleOffsetY.set(newValue, for: bindingType) }
    }
    var spineAuthorOffsetXInches: Double {
        get { spineAuthorOffsetX.resolved(bindingType) }
        set { spineAuthorOffsetX.set(newValue, for: bindingType) }
    }
    var spineAuthorOffsetYInches: Double {
        get { spineAuthorOffsetY.resolved(bindingType) }
        set { spineAuthorOffsetY.set(newValue, for: bindingType) }
    }

    // Back cover — text (the blurb and bio text is per binding)
    var blurb: String = ""
    /// Set only when the hardcover has its own copy; nil means it follows `blurb`,
    /// so an absent hc_blurb stays absent instead of being frozen on the next save.
    private var hcBlurbOverride: String?
    var hcBlurb: String {
        get { hcBlurbOverride ?? blurb }
        set { hcBlurbOverride = newValue }
    }
    var quote: String = ""
    var quoteAttribution: String = ""
    var quoteAttributionOffsetXInches: Double = 0.0
    var quoteAttributionOffsetYInches: Double = 0.0
    var authorBio: String = ""
    private var hcAuthorBioOverride: String?
    var hcAuthorBio: String {
        get { hcAuthorBioOverride ?? authorBio }
        set { hcAuthorBioOverride = newValue }
    }
    var authorBioParagraphGapPoints: Double = CoverLayoutDefaults.backAuthorBioParagraphGapPoints

    // Back cover — layout geometry, stored per binding and routed by `bindingType`.
    var blurbOffsetX = PerBinding()
    var blurbOffsetY = PerBinding()
    var blurbWidth = PerBinding()
    var quoteOffsetX = PerBinding()
    var quoteOffsetY = PerBinding()
    var authorBioOffsetX = PerBinding()
    var authorBioOffsetY = PerBinding()
    var authorBioWidth = PerBinding()
    var authorPhotoOffsetX = PerBinding()
    var authorPhotoOffsetY = PerBinding()

    var blurbOffsetXInches: Double {
        get { blurbOffsetX.resolved(bindingType) }
        set { blurbOffsetX.set(newValue, for: bindingType) }
    }
    var blurbOffsetYInches: Double {
        get { blurbOffsetY.resolved(bindingType) }
        set { blurbOffsetY.set(newValue, for: bindingType) }
    }
    var blurbWidthInches: Double {
        get { blurbWidth.resolved(bindingType) }
        set { blurbWidth.set(newValue, for: bindingType) }
    }
    var quoteOffsetXInches: Double {
        get { quoteOffsetX.resolved(bindingType) }
        set { quoteOffsetX.set(newValue, for: bindingType) }
    }
    var quoteOffsetYInches: Double {
        get { quoteOffsetY.resolved(bindingType) }
        set { quoteOffsetY.set(newValue, for: bindingType) }
    }
    var authorBioOffsetXInches: Double {
        get { authorBioOffsetX.resolved(bindingType) }
        set { authorBioOffsetX.set(newValue, for: bindingType) }
    }
    var authorBioOffsetYInches: Double {
        get { authorBioOffsetY.resolved(bindingType) }
        set { authorBioOffsetY.set(newValue, for: bindingType) }
    }
    var authorBioWidthInches: Double {
        get { authorBioWidth.resolved(bindingType) }
        set { authorBioWidth.set(newValue, for: bindingType) }
    }
    var authorPhotoOffsetXInches: Double {
        get { authorPhotoOffsetX.resolved(bindingType) }
        set { authorPhotoOffsetX.set(newValue, for: bindingType) }
    }
    var authorPhotoOffsetYInches: Double {
        get { authorPhotoOffsetY.resolved(bindingType) }
        set { authorPhotoOffsetY.set(newValue, for: bindingType) }
    }

    // Back cover — text sizes, per binding, in points at the render DPI.
    // 0 means "use the default", so a cover.md written before these existed
    // renders exactly as it did before.
    var blurbFontSizePoints: Double = 0.0
    var hcBlurbFontSizePoints: Double = 0.0
    var quoteFontSizePoints: Double = 0.0
    var hcQuoteFontSizePoints: Double = 0.0
    var quoteAttributionFontSizePoints: Double = 0.0
    var hcQuoteAttributionFontSizePoints: Double = 0.0
    var authorBioFontSizePoints: Double = 0.0
    var hcAuthorBioFontSizePoints: Double = 0.0

    // Back cover — image
    var authorPhoto: String = ""
    var authorPhotoScaleInches: Double = CoverLayoutDefaults.backAuthorPhotoSizeInches
    var authorPhotoShape: AuthorPhotoShape = .circle
    var authorPhotoCropOffsetX: Double = 0.0  // -1…+1, shifts crop window left/right within source image
    var authorPhotoCropOffsetY: Double = 0.0  // -1…+1, shifts crop window up/down within source image

    // Colors. colorTitle and colorBody are the shared defaults: front-cover text
    // falls back to colorTitle, back-cover and spine text to colorBody, unless that
    // text box has a color of its own.
    var colorTitle: String = "#daa520"
    var colorBody: String = "#efe6d4"

    // Fonts. fontTitle, fontBold and fontRegular are the shared defaults each text
    // box inherits until it names a face of its own.
    var fontTitle: String = ""
    var fontBold: String = ""
    var fontRegular: String = ""
    var fontItalic: String = ""

    // Per-text-box style overrides. Empty means "inherit the shared default above",
    // so a cover.md written before these fields renders exactly as it did.
    var frontTitleFont: String = ""
    var frontTitleColor: String = ""
    var frontSubtitleFont: String = ""
    var frontSubtitleColor: String = ""
    var frontAuthorFont: String = ""
    var frontAuthorColor: String = ""
    var blurbFont: String = ""
    var blurbColor: String = ""
    var quoteFont: String = ""
    var quoteColor: String = ""
    var quoteAttributionFont: String = ""
    var quoteAttributionColor: String = ""
    var authorBioFont: String = ""
    var authorBioColor: String = ""
    var spineTitleFont: String = ""
    var spineTitleColor: String = ""
    var spineAuthorFont: String = ""
    var spineAuthorColor: String = ""

    // Hardcover template
    var templateFullCoverWidth: Double?
    var templateFullCoverHeight: Double?
    var templateFrontCoverWidth: Double?
    var templateFrontCoverHeight: Double?
    var templateSpineWidth: Double?
    var templateHingeWidth: Double?
    var templateWrapWidth: Double?

    // Default init (required since custom init(from:) removes the auto-generated one)
    init() {}

    mutating func applyDefaultLocations() {
        frontCoverImageOffsetXInches = 0.0
        frontCoverImageOffsetYInches = 0.0
        frontTitleOffsetXInches = 0.0
        frontTitleOffsetYInches = 0.0
        frontTitleCenterX = false
        frontTitleCenterY = false
        frontTitleScale = 1.0
        frontSubtitleOffsetXInches = 0.0
        frontSubtitleOffsetYInches = 0.0
        frontSubtitleCenterX = false
        frontSubtitleCenterY = false
        frontSubtitleScale = 1.0
        frontAuthorOffsetXInches = 0.0
        frontAuthorOffsetYInches = 0.0
        frontAuthorCenterX = false
        frontAuthorCenterY = false
        frontAuthorScale = 1.0

        hcFrontImageOffsetXInches = 0.0
        hcFrontImageOffsetYInches = 0.0
        hcFrontTitleOffsetXInches = 0.0
        hcFrontTitleOffsetYInches = 0.0
        hcFrontTitleCenterX = false
        hcFrontTitleCenterY = false
        hcFrontSubtitleOffsetXInches = 0.0
        hcFrontSubtitleOffsetYInches = 0.0
        hcFrontSubtitleCenterX = false
        hcFrontSubtitleCenterY = false
        hcFrontAuthorOffsetXInches = 0.0
        hcFrontAuthorOffsetYInches = 0.0
        hcFrontAuthorCenterX = false
        hcFrontAuthorCenterY = false
        hcFrontTitleScale = 1.0
        hcFrontSubtitleScale = 1.0
        hcFrontAuthorScale = 1.0

        spineTextOffsetInches = 0.0
        spineColorExtensionInches = CoverLayoutDefaults.spineColorExtensionInches
        spineColorExtensionPercent = 0.0
        spineTitleOffsetX.reset()
        spineTitleOffsetY.reset()
        spineAuthorOffsetX.reset()
        spineAuthorOffsetY.reset()

        blurbOffsetX.reset()
        blurbOffsetY.reset()
        blurbWidth.reset()
        quoteOffsetX.reset()
        quoteOffsetY.reset()
        quoteAttributionOffsetXInches = 0.0
        quoteAttributionOffsetYInches = 0.0
        authorBioOffsetX.reset()
        authorBioOffsetY.reset()
        authorBioWidth.reset()
        authorBioParagraphGapPoints = CoverLayoutDefaults.backAuthorBioParagraphGapPoints
        authorPhotoScaleInches = CoverLayoutDefaults.backAuthorPhotoSizeInches
        authorPhotoOffsetX.reset()
        authorPhotoOffsetY.reset()
        authorPhotoCropOffsetX = 0.0
        authorPhotoCropOffsetY = 0.0
    }

    /// The paper types this interior and binding actually offer. KDP prints colour
    /// interiors on white only, and hardcovers do not come in groundwood.
    var availablePaperTypes: [PaperType] {
        PaperType.options(for: interiorType, binding: bindingType)
    }

    /// Trim dimensions in inches, resolving the custom case.
    var resolvedTrimDimensions: (width: Double, height: Double) {
        trimSize == .custom
            ? (customTrimWidthInches, customTrimHeightInches)
            : trimSize.dimensions
    }

    /// Switch between a preset trim and a custom one.
    ///
    /// `platform_preset` used only to show or hide the picker, so turning it off hid
    /// every trim control while the preset stayed in effect. This moves `trim_size`
    /// too: off seeds the custom fields with the current size, on snaps to the nearest
    /// preset for the binding.
    mutating func setUsesPresetTrim(_ enabled: Bool) {
        let presets =
            (bindingType == .pb
            ? TrimPreset.paperbackPresets()
            : TrimPreset.hardcoverPresets())
            .filter { $0 != .custom }
        let (width, height) = resolvedTrimDimensions
        if enabled {
            trimSize =
                presets.min {
                    abs($0.dimensions.width - width) + abs($0.dimensions.height - height)
                        < abs($1.dimensions.width - width) + abs($1.dimensions.height - height)
                } ?? trimSize
        } else {
            customTrimWidthInches = width
            customTrimHeightInches = height
            trimSize = .custom
        }
        platformPreset = enabled
    }

    /// The interior's page count, applied to the shared field and the active binding.
    ///
    /// The spine is computed from the page count, so this is what lets the count come
    /// from the typeset PDF instead of being transcribed by hand.
    mutating func applyPageCount(_ count: Int) {
        let pages = max(count, 0)
        pageCount = pages
        if bindingType == .hc {
            hcPageCount = pages
        } else {
            pbPageCount = pages
        }
    }

    /// Move `paperType` to an option this interior supports.
    ///
    /// Switching Interior to Standard Color while Cream was selected left a paper
    /// type with no spine multiplier: the picker looked valid, and the preview and
    /// export failed with a geometry error instead.
    mutating func clampPaperTypeToAvailable() {
        let options = availablePaperTypes
        if !options.contains(paperType) {
            paperType = options.first ?? .white
        }
    }

    /// KDP's estimates for this trim, from the one place that computes them.
    var hardcoverDefaults: HCDefaults {
        let (width, height): (Double, Double) =
            trimSize == .custom
            ? (customTrimWidthInches, customTrimHeightInches)
            : trimSize.dimensions
        return HCDefaults(trimWidth: width, trimHeight: height)
    }

    /// KDP's estimate for each hardcover template value at the current trim, paper and
    /// page count.
    private var hardcoverTemplateEstimates:
        (
            fullWidth: Double, fullHeight: Double, frontWidth: Double, frontHeight: Double,
            spine: Double, hinge: Double, wrap: Double
        )
    {
        let defaults = hardcoverDefaults
        let pages = resolvedPageCount()
        return (
            defaults.fullWidth(for: pages, interior: interiorType, paper: paperType),
            defaults.fullHeight,
            defaults.frontWidth,
            defaults.frontHeight,
            defaults.spineWidth(for: pages, interior: interiorType, paper: paperType),
            defaults.hingeWidth,
            defaults.wrapWidth
        )
    }

    /// Fill every hardcover template value the printer's calculator would supply.
    ///
    /// The template fields show these estimates as placeholders, but nothing stored
    /// them, so switching a paperback project to hardcover displayed plausible
    /// numbers and then failed to render for want of the template. Only missing
    /// values are filled: a value that came from the printer's template wins.
    mutating func materializeHardcoverTemplate() {
        guard bindingType == .hc else { return }
        let estimates = hardcoverTemplateEstimates
        templateFullCoverWidth = templateFullCoverWidth ?? estimates.fullWidth
        templateFullCoverHeight = templateFullCoverHeight ?? estimates.fullHeight
        templateFrontCoverWidth = templateFrontCoverWidth ?? estimates.frontWidth
        templateFrontCoverHeight = templateFrontCoverHeight ?? estimates.frontHeight
        templateSpineWidth = templateSpineWidth ?? estimates.spine
        templateHingeWidth = templateHingeWidth ?? estimates.hinge
        templateWrapWidth = templateWrapWidth ?? estimates.wrap
    }

    /// Replace every template value with KDP's estimates.
    ///
    /// The spine is cut for a page count, so a project whose count came from the
    /// typeset interior needs its template cut again. Unlike materializing, this
    /// overwrites values a printer supplied, which is why it is an explicit action.
    mutating func recomputeHardcoverTemplate() {
        guard bindingType == .hc else { return }
        let estimates = hardcoverTemplateEstimates
        templateFullCoverWidth = estimates.fullWidth
        templateFullCoverHeight = estimates.fullHeight
        templateFrontCoverWidth = estimates.frontWidth
        templateFrontCoverHeight = estimates.frontHeight
        templateSpineWidth = estimates.spine
        templateHingeWidth = estimates.hinge
        templateWrapWidth = estimates.wrap
    }

    // ── Coding Keys — bridge snake_case (legacy Python) and camelCase (Swift) ──

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"

        case bindingType = "binding_type"
        case interiorType = "interior_type"
        case paperType = "paper_type"
        case readingDirection = "reading_direction"

        case platformPreset = "platform_preset"
        case trimSize = "trim_size"
        case customTrimWidthInches = "custom_trim_width_inches"
        case customTrimHeightInches = "custom_trim_height_inches"
        case customSpineWidthInches = "custom_spine_width_inches"
        case customBleedInches = "custom_bleed_inches"
        case customSafeMarginInches = "custom_safe_margin_inches"

        case pageCount = "page_count"
        case pbPageCount = "pb_page_count"
        case hcPageCount = "hc_page_count"

        case uiUnits = "ui_units"
        case guideXOffsetInches = "guide_x_offset_inches"
        case frontImageFitInsetInches = "front_image_fit_inset_inches"
        case frontCoverImage = "front_cover_image"
        case frontCoverImageCentered = "front_cover_image_centered"
        case frontImageFit = "front_image_fit"
        case frontCoverImageOffsetXInches = "front_cover_image_offset_x_inches"
        case frontCoverImageOffsetYInches = "front_cover_image_offset_y_inches"
        case pbFrontImageOffsetXInches = "pb_front_image_offset_x_inches"
        case pbFrontImageOffsetYInches = "pb_front_image_offset_y_inches"

        case title, subtitle
        case frontText = "front_text"
        case authorName = "author_name"
        case frontTitleOffsetXInches = "front_title_offset_x_inches"
        case frontTitleOffsetYInches = "front_title_offset_y_inches"
        case frontTitleCenterX = "front_title_center_x"
        case frontTitleCenterY = "front_title_center_y"
        case frontTitleCentered = "front_title_centered"
        case frontTitleScale = "front_title_scale"
        case frontSubtitleOffsetXInches = "front_subtitle_offset_x_inches"
        case frontSubtitleOffsetYInches = "front_subtitle_offset_y_inches"
        case frontSubtitleCenterX = "front_subtitle_center_x"
        case frontSubtitleCenterY = "front_subtitle_center_y"
        case frontSubtitleCentered = "front_subtitle_centered"
        case frontSubtitleScale = "front_subtitle_scale"
        case frontAuthorOffsetXInches = "front_author_offset_x_inches"
        case frontAuthorOffsetYInches = "front_author_offset_y_inches"
        case frontAuthorCenterX = "front_author_center_x"
        case frontAuthorCenterY = "front_author_center_y"
        case frontAuthorCentered = "front_author_centered"
        case frontAuthorScale = "front_author_scale"
        case pbFrontTitleOffsetXInches = "pb_front_title_offset_x_inches"
        case pbFrontTitleOffsetYInches = "pb_front_title_offset_y_inches"
        case pbFrontTitleCenterX = "pb_front_title_center_x"
        case pbFrontTitleCenterY = "pb_front_title_center_y"
        case pbFrontSubtitleOffsetXInches = "pb_front_subtitle_offset_x_inches"
        case pbFrontSubtitleOffsetYInches = "pb_front_subtitle_offset_y_inches"
        case pbFrontSubtitleCenterX = "pb_front_subtitle_center_x"
        case pbFrontSubtitleCenterY = "pb_front_subtitle_center_y"
        case pbFrontSubtitleScale = "pb_front_subtitle_scale"
        case pbFrontAuthorOffsetXInches = "pb_front_author_offset_x_inches"
        case pbFrontAuthorOffsetYInches = "pb_front_author_offset_y_inches"
        case pbFrontAuthorCenterX = "pb_front_author_center_x"
        case pbFrontAuthorCenterY = "pb_front_author_center_y"

        // Binding-specific CodingKeys for legacy hc_ prefixed fields
        case hcFrontImageOffsetXInches = "hc_front_image_offset_x_inches"
        case hcFrontImageOffsetYInches = "hc_front_image_offset_y_inches"
        case hcFrontTitleOffsetXInches = "hc_front_title_offset_x_inches"
        case hcFrontTitleOffsetYInches = "hc_front_title_offset_y_inches"
        case hcFrontTitleCenterX = "hc_front_title_center_x"
        case hcFrontTitleCenterY = "hc_front_title_center_y"
        case hcFrontTitleCentered = "hc_front_title_centered"
        case hcFrontSubtitleOffsetXInches = "hc_front_subtitle_offset_x_inches"
        case hcFrontSubtitleOffsetYInches = "hc_front_subtitle_offset_y_inches"
        case hcFrontSubtitleCenterX = "hc_front_subtitle_center_x"
        case hcFrontSubtitleCenterY = "hc_front_subtitle_center_y"
        case hcFrontSubtitleCentered = "hc_front_subtitle_centered"
        case hcFrontAuthorOffsetXInches = "hc_front_author_offset_x_inches"
        case hcFrontAuthorOffsetYInches = "hc_front_author_offset_y_inches"
        case hcFrontAuthorCenterX = "hc_front_author_center_x"
        case hcFrontAuthorCenterY = "hc_front_author_center_y"
        case hcFrontAuthorCentered = "hc_front_author_centered"
        case hcFrontTitleScale = "hc_front_title_scale"
        case hcFrontSubtitleScale = "hc_front_subtitle_scale"
        case hcFrontAuthorScale = "hc_front_author_scale"
        case pbSpineTitleOffsetXInches = "pb_spine_title_offset_x_inches"
        case pbSpineTitleOffsetYInches = "pb_spine_title_offset_y_inches"
        case pbSpineAuthorOffsetXInches = "pb_spine_author_offset_x_inches"
        case pbSpineAuthorOffsetYInches = "pb_spine_author_offset_y_inches"
        case hcSpineTitleOffsetXInches = "hc_spine_title_offset_x_inches"
        case hcSpineTitleOffsetYInches = "hc_spine_title_offset_y_inches"
        case hcSpineAuthorOffsetXInches = "hc_spine_author_offset_x_inches"
        case hcSpineAuthorOffsetYInches = "hc_spine_author_offset_y_inches"
        case pbBackBlurbOffsetXInches = "pb_back_blurb_offset_x_inches"
        case pbBackBlurbOffsetYInches = "pb_back_blurb_offset_y_inches"
        case hcBackBlurbOffsetXInches = "hc_back_blurb_offset_x_inches"
        case hcBackBlurbOffsetYInches = "hc_back_blurb_offset_y_inches"
        case blurbWidthInches = "blurb_width_inches"
        case pbBackBlurbWidthInches = "pb_back_blurb_width_inches"
        case hcBackBlurbWidthInches = "hc_back_blurb_width_inches"
        case pbBackQuoteOffsetXInches = "pb_back_quote_offset_x_inches"
        case pbBackQuoteOffsetYInches = "pb_back_quote_offset_y_inches"
        case hcBackQuoteOffsetXInches = "hc_back_quote_offset_x_inches"
        case hcBackQuoteOffsetYInches = "hc_back_quote_offset_y_inches"
        case pbBackAuthorBioOffsetXInches = "pb_back_author_bio_offset_x_inches"
        case pbBackAuthorBioOffsetYInches = "pb_back_author_bio_offset_y_inches"
        case hcBackAuthorBioOffsetXInches = "hc_back_author_bio_offset_x_inches"
        case hcBackAuthorBioOffsetYInches = "hc_back_author_bio_offset_y_inches"
        case backAuthorBioOffsetYInches = "back_author_bio_offset_y_inches"
        case authorBioWidthInches = "author_bio_width_inches"
        case pbBackAuthorBioWidthInches = "pb_back_author_bio_width_inches"
        case hcBackAuthorBioWidthInches = "hc_back_author_bio_width_inches"
        case backAuthorBioParagraphGapPoints = "back_author_bio_paragraph_gap_points"
        case blurbFontSizePoints = "blurb_font_size_points"
        case hcBlurbFontSizePoints = "hc_blurb_font_size_points"
        case quoteFontSizePoints = "quote_font_size_points"
        case hcQuoteFontSizePoints = "hc_quote_font_size_points"
        case quoteAttributionFontSizePoints = "quote_attribution_font_size_points"
        case hcQuoteAttributionFontSizePoints = "hc_quote_attribution_font_size_points"
        case authorBioFontSizePoints = "author_bio_font_size_points"
        case hcAuthorBioFontSizePoints = "hc_author_bio_font_size_points"
        case pbBackAuthorImageOffsetXInches = "pb_back_author_image_offset_x_inches"
        case pbBackAuthorImageOffsetYInches = "pb_back_author_image_offset_y_inches"
        case hcBackAuthorImageOffsetXInches = "hc_back_author_image_offset_x_inches"
        case hcBackAuthorImageOffsetYInches = "hc_back_author_image_offset_y_inches"
        case backAuthorImageOffsetXInches = "back_author_image_offset_x_inches"
        case backAuthorImageOffsetYInches = "back_author_image_offset_y_inches"

        case spineText = "spine_text"
        case spineColor = "spine_color"
        case spineTextOffsetInches = "spine_text_offset_inches"
        case spineColorExtensionInches = "spine_color_extension_inches"
        case spineColorExtensionPercent = "spine_color_extension_percent"
        case spineTitleOffsetXInches = "spine_title_offset_x_inches"
        case spineTitleOffsetYInches = "spine_title_offset_y_inches"
        case spineAuthorOffsetXInches = "spine_author_offset_x_inches"
        case spineAuthorOffsetYInches = "spine_author_offset_y_inches"

        case blurb
        case blurbOffsetXInches = "blurb_offset_x_inches"
        case blurbOffsetYInches = "blurb_offset_y_inches"
        case hcBlurb = "hc_blurb"
        case hcAuthorBio = "hc_author_bio"

        case quote
        case quoteAttribution = "quote_attribution"
        case quoteOffsetXInches = "quote_offset_x_inches"
        case quoteOffsetYInches = "quote_offset_y_inches"
        case quoteAttributionOffsetXInches = "quote_attribution_offset_x_inches"
        case quoteAttributionOffsetYInches = "quote_attribution_offset_y_inches"
        case authorBio = "author_bio"
        case authorBioOffsetXInches = "author_bio_offset_x_inches"
        case authorBioOffsetYInches = "author_bio_offset_y_inches"
        case authorBioParagraphGapPoints = "author_bio_paragraph_gap_points"

        case authorPhoto = "author_photo"
        case authorPhotoScaleInches = "author_photo_scale_inches"
        case authorPhotoOffsetXInches = "author_photo_offset_x_inches"
        case authorPhotoOffsetYInches = "author_photo_offset_y_inches"
        case authorPhotoShape = "author_photo_shape"
        case authorPhotoCircular = "author_photo_circular"
        case authorPhotoCropOffsetX = "author_photo_crop_offset_x"
        case authorPhotoCropOffsetY = "author_photo_crop_offset_y"

        case colorTitle = "color_title"
        case colorBody = "color_body"

        case fontTitle = "font_title"
        case fontBold = "font_bold"
        case fontRegular = "font_regular"
        case fontItalic = "font_italic"

        case frontTitleFont = "front_title_font"
        case frontTitleColor = "front_title_color"
        case frontSubtitleFont = "front_subtitle_font"
        case frontSubtitleColor = "front_subtitle_color"
        case frontAuthorFont = "front_author_font"
        case frontAuthorColor = "front_author_color"
        case blurbFont = "blurb_font"
        case blurbColor = "blurb_color"
        case quoteFont = "quote_font"
        case quoteColor = "quote_color"
        case quoteAttributionFont = "quote_attribution_font"
        case quoteAttributionColor = "quote_attribution_color"
        case authorBioFont = "author_bio_font"
        case authorBioColor = "author_bio_color"
        case spineTitleFont = "spine_title_font"
        case spineTitleColor = "spine_title_color"
        case spineAuthorFont = "spine_author_font"
        case spineAuthorColor = "spine_author_color"

        case templateFullCoverWidth = "template_full_cover_width"
        case templateFullCoverHeight = "template_full_cover_height"
        case templateFrontCoverWidth = "template_front_cover_width"
        case templateFrontCoverHeight = "template_front_cover_height"
        case templateSpineWidth = "template_spine_width"
        case templateHingeWidth = "template_hinge_width"
        case templateWrapWidth = "template_wrap_width"
    }

    // ── Custom Decoding: handle trimSize enum, binding-specific overrides ──

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        let fileSchemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        schemaVersion = currentSchemaVersion
        _ = fileSchemaVersion  // retained for future per-version migration logic

        bindingType = try container.decodeIfPresent(BindingType.self, forKey: .bindingType) ?? .pb
        interiorType =
            try container.decodeIfPresent(InteriorType.self, forKey: .interiorType) ?? .blackWhite
        paperType = try container.decodeIfPresent(PaperType.self, forKey: .paperType) ?? .white
        readingDirection =
            try container.decodeIfPresent(ReadingDirection.self, forKey: .readingDirection) ?? .ltr

        platformPreset = try container.decodeIfPresent(Bool.self, forKey: .platformPreset) ?? true
        trimSize = try container.decodeTrimPreset(forKey: .trimSize) ?? .sixX9
        customTrimWidthInches = container.doubleOrZero(.customTrimWidthInches)
        customTrimHeightInches = container.doubleOrZero(.customTrimHeightInches)
        customSpineWidthInches = container.doubleOrZero(.customSpineWidthInches)
        customBleedInches = container.doubleOrZero(.customBleedInches)
        customSafeMarginInches = container.doubleOrZero(.customSafeMarginInches)

        pageCount = try container.decodeIfPresent(Int.self, forKey: .pageCount) ?? 200
        pbPageCount = try container.decodeIfPresent(Int.self, forKey: .pbPageCount) ?? pageCount
        hcPageCount = try container.decodeIfPresent(Int.self, forKey: .hcPageCount) ?? pageCount

        uiUnits = try container.decodeIfPresent(Units.self, forKey: .uiUnits) ?? .inches
        guideXOffsetInches = container.doubleOrZero(.guideXOffsetInches)
        frontCoverImage = container.stringOrEmpty(.frontCoverImage)
        frontImageFit =
            try container.decodeIfPresent(FrontImageFit.self, forKey: .frontImageFit) ?? .auto
        frontImageFitInsetInches = container.doubleOrZero(.frontImageFitInsetInches)
        frontCoverImageCentered = container.boolOrFalse(.frontCoverImageCentered)
        frontCoverImageOffsetXInches = container.bindingDouble(
            canonical: .frontCoverImageOffsetXInches,
            paperback: .pbFrontImageOffsetXInches,
            hardcover: .frontCoverImageOffsetXInches,
            bindingType: .pb
        )
        frontCoverImageOffsetYInches = container.bindingDouble(
            canonical: .frontCoverImageOffsetYInches,
            paperback: .pbFrontImageOffsetYInches,
            hardcover: .frontCoverImageOffsetYInches,
            bindingType: .pb
        )

        frontText = container.boolOrTrue(.frontText)
        title = container.stringOrEmpty(.title)
        subtitle = container.stringOrEmpty(.subtitle)
        authorName = container.stringOrEmpty(.authorName)
        frontTitleOffsetXInches = container.bindingDouble(
            canonical: .frontTitleOffsetXInches,
            paperback: .pbFrontTitleOffsetXInches,
            hardcover: .frontTitleOffsetXInches,
            bindingType: .pb
        )
        frontTitleOffsetYInches = container.bindingDouble(
            canonical: .frontTitleOffsetYInches,
            paperback: .pbFrontTitleOffsetYInches,
            hardcover: .frontTitleOffsetYInches,
            bindingType: .pb
        )
        frontTitleCenterX = container.bindingBool(
            canonical: .frontTitleCenterX,
            paperback: .pbFrontTitleCenterX,
            hardcover: .frontTitleCenterX,
            bindingType: .pb,
            fallback: .frontTitleCentered
        )
        frontTitleCenterY = container.bindingBool(
            canonical: .frontTitleCenterY,
            paperback: .pbFrontTitleCenterY,
            hardcover: .frontTitleCenterY,
            bindingType: .pb,
            fallback: .frontTitleCentered
        )
        frontTitleScale = container.doubleOrOne(.frontTitleScale)
        frontSubtitleOffsetXInches = container.bindingDouble(
            canonical: .frontSubtitleOffsetXInches,
            paperback: .pbFrontSubtitleOffsetXInches,
            hardcover: .frontSubtitleOffsetXInches,
            bindingType: .pb
        )
        frontSubtitleOffsetYInches = container.bindingDouble(
            canonical: .frontSubtitleOffsetYInches,
            paperback: .pbFrontSubtitleOffsetYInches,
            hardcover: .frontSubtitleOffsetYInches,
            bindingType: .pb
        )
        frontSubtitleCenterX = container.bindingBool(
            canonical: .frontSubtitleCenterX,
            paperback: .pbFrontSubtitleCenterX,
            hardcover: .frontSubtitleCenterX,
            bindingType: .pb,
            fallback: .frontSubtitleCentered
        )
        frontSubtitleCenterY = container.bindingBool(
            canonical: .frontSubtitleCenterY,
            paperback: .pbFrontSubtitleCenterY,
            hardcover: .frontSubtitleCenterY,
            bindingType: .pb,
            fallback: .frontSubtitleCentered
        )
        frontSubtitleScale = container.bindingDoubleOrDefault(
            canonical: .frontSubtitleScale,
            paperback: .pbFrontSubtitleScale,
            hardcover: .frontSubtitleScale,
            bindingType: .pb,
            defaultValue: 1.0
        )
        frontAuthorOffsetXInches = container.bindingDouble(
            canonical: .frontAuthorOffsetXInches,
            paperback: .pbFrontAuthorOffsetXInches,
            hardcover: .frontAuthorOffsetXInches,
            bindingType: .pb
        )
        frontAuthorOffsetYInches = container.bindingDouble(
            canonical: .frontAuthorOffsetYInches,
            paperback: .pbFrontAuthorOffsetYInches,
            hardcover: .frontAuthorOffsetYInches,
            bindingType: .pb
        )
        frontAuthorCenterX = container.bindingBool(
            canonical: .frontAuthorCenterX,
            paperback: .pbFrontAuthorCenterX,
            hardcover: .frontAuthorCenterX,
            bindingType: .pb,
            fallback: .frontAuthorCentered
        )
        frontAuthorCenterY = container.bindingBool(
            canonical: .frontAuthorCenterY,
            paperback: .pbFrontAuthorCenterY,
            hardcover: .frontAuthorCenterY,
            bindingType: .pb,
            fallback: .frontAuthorCentered
        )
        frontAuthorScale = container.doubleOrOne(.frontAuthorScale)

        // A hardcover with no hc_front_* keys follows the canonical front-cover values,
        // the same way its blurb and bio follow the paperback text. Without the
        // fallback a hand-written hardcover cover.md rendered every front offset at 0.
        hcFrontImageOffsetXInches = container.doubleOrDefault(
            .hcFrontImageOffsetXInches, defaultValue: frontCoverImageOffsetXInches)
        hcFrontImageOffsetYInches = container.doubleOrDefault(
            .hcFrontImageOffsetYInches, defaultValue: frontCoverImageOffsetYInches)
        hcFrontTitleOffsetXInches = container.doubleOrDefault(
            .hcFrontTitleOffsetXInches, defaultValue: frontTitleOffsetXInches)
        hcFrontTitleOffsetYInches = container.doubleOrDefault(
            .hcFrontTitleOffsetYInches, defaultValue: frontTitleOffsetYInches)
        hcFrontTitleCenterX = container.boolOrDefault(
            .hcFrontTitleCenterX,
            defaultValue: container.boolOrDefault(
                .hcFrontTitleCentered, defaultValue: frontTitleCenterX))
        hcFrontTitleCenterY = container.boolOrDefault(
            .hcFrontTitleCenterY,
            defaultValue: container.boolOrDefault(
                .hcFrontTitleCentered, defaultValue: frontTitleCenterY))
        hcFrontSubtitleOffsetXInches = container.doubleOrDefault(
            .hcFrontSubtitleOffsetXInches, defaultValue: frontSubtitleOffsetXInches)
        hcFrontSubtitleOffsetYInches = container.doubleOrDefault(
            .hcFrontSubtitleOffsetYInches, defaultValue: frontSubtitleOffsetYInches)
        hcFrontSubtitleCenterX = container.boolOrDefault(
            .hcFrontSubtitleCenterX,
            defaultValue: container.boolOrDefault(
                .hcFrontSubtitleCentered, defaultValue: frontSubtitleCenterX))
        hcFrontSubtitleCenterY = container.boolOrDefault(
            .hcFrontSubtitleCenterY,
            defaultValue: container.boolOrDefault(
                .hcFrontSubtitleCentered, defaultValue: frontSubtitleCenterY))
        hcFrontAuthorOffsetXInches = container.doubleOrDefault(
            .hcFrontAuthorOffsetXInches, defaultValue: frontAuthorOffsetXInches)
        hcFrontAuthorOffsetYInches = container.doubleOrDefault(
            .hcFrontAuthorOffsetYInches, defaultValue: frontAuthorOffsetYInches)
        hcFrontAuthorCenterX = container.boolOrDefault(
            .hcFrontAuthorCenterX,
            defaultValue: container.boolOrDefault(
                .hcFrontAuthorCentered, defaultValue: frontAuthorCenterX))
        hcFrontAuthorCenterY = container.boolOrDefault(
            .hcFrontAuthorCenterY,
            defaultValue: container.boolOrDefault(
                .hcFrontAuthorCentered, defaultValue: frontAuthorCenterY))
        hcFrontTitleScale = container.doubleOrDefault(
            .hcFrontTitleScale, defaultValue: frontTitleScale)
        hcFrontSubtitleScale = container.doubleOrDefault(
            .hcFrontSubtitleScale, defaultValue: frontSubtitleScale)
        hcFrontAuthorScale = container.doubleOrDefault(
            .hcFrontAuthorScale, defaultValue: frontAuthorScale)

        spineText = container.boolOrTrue(.spineText)
        spineColor = container.stringOrAuto(.spineColor)
        spineTextOffsetInches = container.doubleOrZero(.spineTextOffsetInches)
        spineColorExtensionInches = container.doubleOrDefault(
            .spineColorExtensionInches,
            defaultValue: CoverLayoutDefaults.spineColorExtensionInches
        )
        spineColorExtensionPercent = container.doubleOrZero(.spineColorExtensionPercent)
        spineTitleOffsetX = container.perBinding(
            canonical: .spineTitleOffsetXInches, paperback: .pbSpineTitleOffsetXInches,
            hardcover: .hcSpineTitleOffsetXInches)
        spineTitleOffsetY = container.perBinding(
            canonical: .spineTitleOffsetYInches, paperback: .pbSpineTitleOffsetYInches,
            hardcover: .hcSpineTitleOffsetYInches)
        spineAuthorOffsetX = container.perBinding(
            canonical: .spineAuthorOffsetXInches, paperback: .pbSpineAuthorOffsetXInches,
            hardcover: .hcSpineAuthorOffsetXInches)
        spineAuthorOffsetY = container.perBinding(
            canonical: .spineAuthorOffsetYInches, paperback: .pbSpineAuthorOffsetYInches,
            hardcover: .hcSpineAuthorOffsetYInches)

        blurb = container.stringOrEmpty(.blurb)
        hcBlurbOverride = container.optionalString(.hcBlurb)
        blurbOffsetX = container.perBinding(
            canonical: .blurbOffsetXInches, paperback: .pbBackBlurbOffsetXInches,
            hardcover: .hcBackBlurbOffsetXInches)
        blurbOffsetY = container.perBinding(
            canonical: .blurbOffsetYInches, paperback: .pbBackBlurbOffsetYInches,
            hardcover: .hcBackBlurbOffsetYInches)
        blurbWidth = container.perBinding(
            canonical: .blurbWidthInches, paperback: .pbBackBlurbWidthInches,
            hardcover: .hcBackBlurbWidthInches)
        quote = container.stringOrEmpty(.quote)
        quoteAttribution = container.stringOrEmpty(.quoteAttribution)
        quoteOffsetX = container.perBinding(
            canonical: .quoteOffsetXInches, paperback: .pbBackQuoteOffsetXInches,
            hardcover: .hcBackQuoteOffsetXInches)
        quoteOffsetY = container.perBinding(
            canonical: .quoteOffsetYInches, paperback: .pbBackQuoteOffsetYInches,
            hardcover: .hcBackQuoteOffsetYInches)
        quoteAttributionOffsetXInches = container.doubleOrZero(.quoteAttributionOffsetXInches)
        quoteAttributionOffsetYInches = container.doubleOrZero(.quoteAttributionOffsetYInches)
        authorBio = container.stringOrEmpty(.authorBio)
        hcAuthorBioOverride = container.optionalString(.hcAuthorBio)
        blurbFontSizePoints = container.doubleOrZero(.blurbFontSizePoints)
        hcBlurbFontSizePoints = container.doubleOrZero(.hcBlurbFontSizePoints)
        quoteFontSizePoints = container.doubleOrZero(.quoteFontSizePoints)
        hcQuoteFontSizePoints = container.doubleOrZero(.hcQuoteFontSizePoints)
        quoteAttributionFontSizePoints = container.doubleOrZero(.quoteAttributionFontSizePoints)
        hcQuoteAttributionFontSizePoints = container.doubleOrZero(
            .hcQuoteAttributionFontSizePoints)
        authorBioFontSizePoints = container.doubleOrZero(.authorBioFontSizePoints)
        hcAuthorBioFontSizePoints = container.doubleOrZero(.hcAuthorBioFontSizePoints)
        authorBioOffsetX = container.perBinding(
            canonical: .authorBioOffsetXInches, paperback: .pbBackAuthorBioOffsetXInches,
            hardcover: .hcBackAuthorBioOffsetXInches)
        authorBioOffsetY = container.perBinding(
            canonical: .authorBioOffsetYInches, paperback: .pbBackAuthorBioOffsetYInches,
            hardcover: .hcBackAuthorBioOffsetYInches, fallback: .backAuthorBioOffsetYInches)
        authorBioWidth = container.perBinding(
            canonical: .authorBioWidthInches, paperback: .pbBackAuthorBioWidthInches,
            hardcover: .hcBackAuthorBioWidthInches)
        authorBioParagraphGapPoints = container.doubleOrDefault(
            .authorBioParagraphGapPoints,
            defaultValue: container.doubleOrDefault(
                .backAuthorBioParagraphGapPoints,
                defaultValue: CoverLayoutDefaults.backAuthorBioParagraphGapPoints
            )
        )

        authorPhoto = container.stringOrEmpty(.authorPhoto)
        authorPhotoScaleInches = container.doubleOrDefault(
            .authorPhotoScaleInches,
            defaultValue: CoverLayoutDefaults.backAuthorPhotoSizeInches
        )
        authorPhotoOffsetX = container.perBinding(
            canonical: .authorPhotoOffsetXInches, paperback: .pbBackAuthorImageOffsetXInches,
            hardcover: .hcBackAuthorImageOffsetXInches, fallback: .backAuthorImageOffsetXInches)
        authorPhotoOffsetY = container.perBinding(
            canonical: .authorPhotoOffsetYInches, paperback: .pbBackAuthorImageOffsetYInches,
            hardcover: .hcBackAuthorImageOffsetYInches, fallback: .backAuthorImageOffsetYInches)
        authorPhotoShape =
            try container.decodeIfPresent(AuthorPhotoShape.self, forKey: .authorPhotoShape)
            ?? (container.boolOrDefault(.authorPhotoCircular, defaultValue: true)
                ? .circle : .square)
        authorPhotoCropOffsetX = container.doubleOrDefault(
            .authorPhotoCropOffsetX, defaultValue: 0.0)
        authorPhotoCropOffsetY = container.doubleOrDefault(
            .authorPhotoCropOffsetY, defaultValue: 0.0)

        colorTitle = container.stringOrDefault(.colorTitle, defaultValue: "#daa520")
        colorBody = container.stringOrDefault(.colorBody, defaultValue: "#efe6d4")

        fontTitle = container.stringOrEmpty(.fontTitle)
        fontBold = container.stringOrEmpty(.fontBold)
        fontRegular = container.stringOrEmpty(.fontRegular)
        fontItalic = container.stringOrEmpty(.fontItalic)

        frontTitleFont = container.stringOrEmpty(.frontTitleFont)
        frontTitleColor = container.stringOrEmpty(.frontTitleColor)
        frontSubtitleFont = container.stringOrEmpty(.frontSubtitleFont)
        frontSubtitleColor = container.stringOrEmpty(.frontSubtitleColor)
        frontAuthorFont = container.stringOrEmpty(.frontAuthorFont)
        frontAuthorColor = container.stringOrEmpty(.frontAuthorColor)
        blurbFont = container.stringOrEmpty(.blurbFont)
        blurbColor = container.stringOrEmpty(.blurbColor)
        quoteFont = container.stringOrEmpty(.quoteFont)
        quoteColor = container.stringOrEmpty(.quoteColor)
        quoteAttributionFont = container.stringOrEmpty(.quoteAttributionFont)
        quoteAttributionColor = container.stringOrEmpty(.quoteAttributionColor)
        authorBioFont = container.stringOrEmpty(.authorBioFont)
        authorBioColor = container.stringOrEmpty(.authorBioColor)
        spineTitleFont = container.stringOrEmpty(.spineTitleFont)
        spineTitleColor = container.stringOrEmpty(.spineTitleColor)
        spineAuthorFont = container.stringOrEmpty(.spineAuthorFont)
        spineAuthorColor = container.stringOrEmpty(.spineAuthorColor)

        templateFullCoverWidth = try container.decodeIfPresent(
            Double.self, forKey: .templateFullCoverWidth)
        templateFullCoverHeight = try container.decodeIfPresent(
            Double.self, forKey: .templateFullCoverHeight)
        templateFrontCoverWidth = try container.decodeIfPresent(
            Double.self, forKey: .templateFrontCoverWidth)
        templateFrontCoverHeight = try container.decodeIfPresent(
            Double.self, forKey: .templateFrontCoverHeight)
        templateSpineWidth = try container.decodeIfPresent(Double.self, forKey: .templateSpineWidth)
        templateHingeWidth = try container.decodeIfPresent(Double.self, forKey: .templateHingeWidth)
        templateWrapWidth = try container.decodeIfPresent(Double.self, forKey: .templateWrapWidth)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        // Canonical and paperback keys carry the paperback value; the hardcover key
        // is written only when the hardcover has an override of its own. Writing it
        // always would freeze the "inherits the paperback" state on the first save.
        func encodePerBinding(
            _ value: PerBinding, canonical: CodingKeys, paperback: CodingKeys,
            hardcover: CodingKeys
        ) throws {
            try container.encode(value.paperback, forKey: canonical)
            try container.encode(value.paperback, forKey: paperback)
            if let hardcoverValue = value.hardcover {
                try container.encode(hardcoverValue, forKey: hardcover)
            }
        }

        // A hardcover value equal to the paperback's is inheritance, not an override.
        // Writing it would freeze the sharing on the first save.
        func encodeIfChanged(
            _ value: Double, _ inherited: Double, _ key: CodingKeys
        ) throws {
            if value != inherited { try container.encode(value, forKey: key) }
        }
        func encodeIfChanged(_ value: Bool, _ inherited: Bool, _ key: CodingKeys) throws {
            if value != inherited { try container.encode(value, forKey: key) }
        }

        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encode(bindingType, forKey: .bindingType)
        try container.encode(interiorType, forKey: .interiorType)
        try container.encode(paperType, forKey: .paperType)
        try container.encode(readingDirection, forKey: .readingDirection)
        try container.encode(platformPreset, forKey: .platformPreset)
        try container.encode(trimSize, forKey: .trimSize)
        try container.encode(customTrimWidthInches, forKey: .customTrimWidthInches)
        try container.encode(customTrimHeightInches, forKey: .customTrimHeightInches)
        try container.encode(customSpineWidthInches, forKey: .customSpineWidthInches)
        try container.encode(customBleedInches, forKey: .customBleedInches)
        try container.encode(customSafeMarginInches, forKey: .customSafeMarginInches)
        try container.encode(resolvedPageCount(), forKey: .pageCount)
        try container.encode(pbPageCount, forKey: .pbPageCount)
        try container.encode(hcPageCount, forKey: .hcPageCount)
        try container.encode(uiUnits, forKey: .uiUnits)
        try container.encode(guideXOffsetInches, forKey: .guideXOffsetInches)
        try container.encode(frontCoverImage, forKey: .frontCoverImage)
        try container.encode(frontCoverImageCentered, forKey: .frontCoverImageCentered)
        try container.encode(frontImageFit, forKey: .frontImageFit)
        try container.encode(frontImageFitInsetInches, forKey: .frontImageFitInsetInches)
        try container.encode(frontCoverImageOffsetXInches, forKey: .frontCoverImageOffsetXInches)
        try container.encode(frontCoverImageOffsetYInches, forKey: .frontCoverImageOffsetYInches)
        try container.encode(frontCoverImageOffsetXInches, forKey: .pbFrontImageOffsetXInches)
        try container.encode(frontCoverImageOffsetYInches, forKey: .pbFrontImageOffsetYInches)
        try encodeIfChanged(
            hcFrontImageOffsetXInches, frontCoverImageOffsetXInches, .hcFrontImageOffsetXInches)
        try encodeIfChanged(
            hcFrontImageOffsetYInches, frontCoverImageOffsetYInches, .hcFrontImageOffsetYInches)
        try container.encode(frontText, forKey: .frontText)
        try container.encode(title, forKey: .title)
        try container.encode(subtitle, forKey: .subtitle)
        try container.encode(authorName, forKey: .authorName)
        try container.encode(frontTitleOffsetXInches, forKey: .frontTitleOffsetXInches)
        try container.encode(frontTitleOffsetYInches, forKey: .frontTitleOffsetYInches)
        try container.encode(frontTitleCenterX, forKey: .frontTitleCenterX)
        try container.encode(frontTitleCenterY, forKey: .frontTitleCenterY)
        try container.encode(frontTitleScale, forKey: .frontTitleScale)
        try container.encode(frontTitleOffsetXInches, forKey: .pbFrontTitleOffsetXInches)
        try container.encode(frontTitleOffsetYInches, forKey: .pbFrontTitleOffsetYInches)
        try container.encode(frontTitleCenterX, forKey: .pbFrontTitleCenterX)
        try container.encode(frontTitleCenterY, forKey: .pbFrontTitleCenterY)
        try encodeIfChanged(
            hcFrontTitleOffsetXInches, frontTitleOffsetXInches, .hcFrontTitleOffsetXInches)
        try encodeIfChanged(
            hcFrontTitleOffsetYInches, frontTitleOffsetYInches, .hcFrontTitleOffsetYInches)
        try encodeIfChanged(hcFrontTitleCenterX, frontTitleCenterX, .hcFrontTitleCenterX)
        try encodeIfChanged(hcFrontTitleCenterY, frontTitleCenterY, .hcFrontTitleCenterY)
        try encodeIfChanged(hcFrontTitleScale, frontTitleScale, .hcFrontTitleScale)
        try container.encode(frontSubtitleOffsetXInches, forKey: .frontSubtitleOffsetXInches)
        try container.encode(frontSubtitleOffsetYInches, forKey: .frontSubtitleOffsetYInches)
        try container.encode(frontSubtitleCenterX, forKey: .frontSubtitleCenterX)
        try container.encode(frontSubtitleCenterY, forKey: .frontSubtitleCenterY)
        try container.encode(frontSubtitleScale, forKey: .frontSubtitleScale)
        try container.encode(frontSubtitleOffsetXInches, forKey: .pbFrontSubtitleOffsetXInches)
        try container.encode(frontSubtitleOffsetYInches, forKey: .pbFrontSubtitleOffsetYInches)
        try container.encode(frontSubtitleCenterX, forKey: .pbFrontSubtitleCenterX)
        try container.encode(frontSubtitleCenterY, forKey: .pbFrontSubtitleCenterY)
        try container.encode(frontSubtitleScale, forKey: .pbFrontSubtitleScale)
        try encodeIfChanged(
            hcFrontSubtitleOffsetXInches, frontSubtitleOffsetXInches, .hcFrontSubtitleOffsetXInches)
        try encodeIfChanged(
            hcFrontSubtitleOffsetYInches, frontSubtitleOffsetYInches, .hcFrontSubtitleOffsetYInches)
        try encodeIfChanged(hcFrontSubtitleCenterX, frontSubtitleCenterX, .hcFrontSubtitleCenterX)
        try encodeIfChanged(hcFrontSubtitleCenterY, frontSubtitleCenterY, .hcFrontSubtitleCenterY)
        try encodeIfChanged(hcFrontSubtitleScale, frontSubtitleScale, .hcFrontSubtitleScale)
        try container.encode(frontAuthorOffsetXInches, forKey: .frontAuthorOffsetXInches)
        try container.encode(frontAuthorOffsetYInches, forKey: .frontAuthorOffsetYInches)
        try container.encode(frontAuthorCenterX, forKey: .frontAuthorCenterX)
        try container.encode(frontAuthorCenterY, forKey: .frontAuthorCenterY)
        try container.encode(frontAuthorScale, forKey: .frontAuthorScale)
        try container.encode(frontAuthorOffsetXInches, forKey: .pbFrontAuthorOffsetXInches)
        try container.encode(frontAuthorOffsetYInches, forKey: .pbFrontAuthorOffsetYInches)
        try container.encode(frontAuthorCenterX, forKey: .pbFrontAuthorCenterX)
        try container.encode(frontAuthorCenterY, forKey: .pbFrontAuthorCenterY)
        try encodeIfChanged(
            hcFrontAuthorOffsetXInches, frontAuthorOffsetXInches, .hcFrontAuthorOffsetXInches)
        try encodeIfChanged(
            hcFrontAuthorOffsetYInches, frontAuthorOffsetYInches, .hcFrontAuthorOffsetYInches)
        try encodeIfChanged(hcFrontAuthorCenterX, frontAuthorCenterX, .hcFrontAuthorCenterX)
        try encodeIfChanged(hcFrontAuthorCenterY, frontAuthorCenterY, .hcFrontAuthorCenterY)
        try encodeIfChanged(hcFrontAuthorScale, frontAuthorScale, .hcFrontAuthorScale)
        try container.encode(spineText, forKey: .spineText)
        try container.encode(spineColor, forKey: .spineColor)
        try container.encode(spineTextOffsetInches, forKey: .spineTextOffsetInches)
        try container.encode(spineColorExtensionInches, forKey: .spineColorExtensionInches)
        try container.encode(spineColorExtensionPercent, forKey: .spineColorExtensionPercent)
        try encodePerBinding(
            spineTitleOffsetX, canonical: .spineTitleOffsetXInches,
            paperback: .pbSpineTitleOffsetXInches, hardcover: .hcSpineTitleOffsetXInches)
        try encodePerBinding(
            spineTitleOffsetY, canonical: .spineTitleOffsetYInches,
            paperback: .pbSpineTitleOffsetYInches, hardcover: .hcSpineTitleOffsetYInches)
        try encodePerBinding(
            spineAuthorOffsetX, canonical: .spineAuthorOffsetXInches,
            paperback: .pbSpineAuthorOffsetXInches, hardcover: .hcSpineAuthorOffsetXInches)
        try encodePerBinding(
            spineAuthorOffsetY, canonical: .spineAuthorOffsetYInches,
            paperback: .pbSpineAuthorOffsetYInches, hardcover: .hcSpineAuthorOffsetYInches)
        try container.encode(blurb, forKey: .blurb)
        if let hcBlurbOverride {
            try container.encode(hcBlurbOverride, forKey: .hcBlurb)
        }
        try encodePerBinding(
            blurbOffsetX, canonical: .blurbOffsetXInches,
            paperback: .pbBackBlurbOffsetXInches, hardcover: .hcBackBlurbOffsetXInches)
        try encodePerBinding(
            blurbOffsetY, canonical: .blurbOffsetYInches,
            paperback: .pbBackBlurbOffsetYInches, hardcover: .hcBackBlurbOffsetYInches)
        try encodePerBinding(
            blurbWidth, canonical: .blurbWidthInches,
            paperback: .pbBackBlurbWidthInches, hardcover: .hcBackBlurbWidthInches)
        try container.encode(quote, forKey: .quote)
        try container.encode(quoteAttribution, forKey: .quoteAttribution)
        try encodePerBinding(
            quoteOffsetX, canonical: .quoteOffsetXInches,
            paperback: .pbBackQuoteOffsetXInches, hardcover: .hcBackQuoteOffsetXInches)
        try encodePerBinding(
            quoteOffsetY, canonical: .quoteOffsetYInches,
            paperback: .pbBackQuoteOffsetYInches, hardcover: .hcBackQuoteOffsetYInches)
        try container.encode(quoteAttributionOffsetXInches, forKey: .quoteAttributionOffsetXInches)
        try container.encode(quoteAttributionOffsetYInches, forKey: .quoteAttributionOffsetYInches)
        try container.encode(authorBio, forKey: .authorBio)
        if let hcAuthorBioOverride {
            try container.encode(hcAuthorBioOverride, forKey: .hcAuthorBio)
        }
        try container.encode(blurbFontSizePoints, forKey: .blurbFontSizePoints)
        try container.encode(hcBlurbFontSizePoints, forKey: .hcBlurbFontSizePoints)
        try container.encode(quoteFontSizePoints, forKey: .quoteFontSizePoints)
        try container.encode(hcQuoteFontSizePoints, forKey: .hcQuoteFontSizePoints)
        try container.encode(
            quoteAttributionFontSizePoints, forKey: .quoteAttributionFontSizePoints)
        try container.encode(
            hcQuoteAttributionFontSizePoints, forKey: .hcQuoteAttributionFontSizePoints)
        try container.encode(authorBioFontSizePoints, forKey: .authorBioFontSizePoints)
        try container.encode(hcAuthorBioFontSizePoints, forKey: .hcAuthorBioFontSizePoints)
        try encodePerBinding(
            authorBioOffsetX, canonical: .authorBioOffsetXInches,
            paperback: .pbBackAuthorBioOffsetXInches, hardcover: .hcBackAuthorBioOffsetXInches)
        try encodePerBinding(
            authorBioOffsetY, canonical: .authorBioOffsetYInches,
            paperback: .pbBackAuthorBioOffsetYInches, hardcover: .hcBackAuthorBioOffsetYInches)
        try encodePerBinding(
            authorBioWidth, canonical: .authorBioWidthInches,
            paperback: .pbBackAuthorBioWidthInches, hardcover: .hcBackAuthorBioWidthInches)
        try container.encode(authorBioParagraphGapPoints, forKey: .authorBioParagraphGapPoints)
        try container.encode(authorPhoto, forKey: .authorPhoto)
        try container.encode(authorPhotoScaleInches, forKey: .authorPhotoScaleInches)
        try encodePerBinding(
            authorPhotoOffsetX, canonical: .authorPhotoOffsetXInches,
            paperback: .pbBackAuthorImageOffsetXInches,
            hardcover: .hcBackAuthorImageOffsetXInches)
        try encodePerBinding(
            authorPhotoOffsetY, canonical: .authorPhotoOffsetYInches,
            paperback: .pbBackAuthorImageOffsetYInches,
            hardcover: .hcBackAuthorImageOffsetYInches)
        try container.encode(authorPhotoShape, forKey: .authorPhotoShape)
        try container.encode(authorPhotoCropOffsetX, forKey: .authorPhotoCropOffsetX)
        try container.encode(authorPhotoCropOffsetY, forKey: .authorPhotoCropOffsetY)
        try container.encode(colorTitle, forKey: .colorTitle)
        try container.encode(colorBody, forKey: .colorBody)
        try container.encode(fontTitle, forKey: .fontTitle)
        try container.encode(fontBold, forKey: .fontBold)
        try container.encode(fontRegular, forKey: .fontRegular)
        try container.encode(fontItalic, forKey: .fontItalic)

        // Per-box styles are written only when set, so an untouched cover.md keeps
        // inheriting the shared defaults and stays free of redundant keys.
        for (value, key) in [
            (frontTitleFont, CodingKeys.frontTitleFont),
            (frontTitleColor, .frontTitleColor),
            (frontSubtitleFont, .frontSubtitleFont),
            (frontSubtitleColor, .frontSubtitleColor),
            (frontAuthorFont, .frontAuthorFont),
            (frontAuthorColor, .frontAuthorColor),
            (blurbFont, .blurbFont),
            (blurbColor, .blurbColor),
            (quoteFont, .quoteFont),
            (quoteColor, .quoteColor),
            (quoteAttributionFont, .quoteAttributionFont),
            (quoteAttributionColor, .quoteAttributionColor),
            (authorBioFont, .authorBioFont),
            (authorBioColor, .authorBioColor),
            (spineTitleFont, .spineTitleFont),
            (spineTitleColor, .spineTitleColor),
            (spineAuthorFont, .spineAuthorFont),
            (spineAuthorColor, .spineAuthorColor),
        ] where !value.isEmpty {
            try container.encode(value, forKey: key)
        }
        try container.encodeIfPresent(templateFullCoverWidth, forKey: .templateFullCoverWidth)
        try container.encodeIfPresent(templateFullCoverHeight, forKey: .templateFullCoverHeight)
        try container.encodeIfPresent(templateFrontCoverWidth, forKey: .templateFrontCoverWidth)
        try container.encodeIfPresent(templateFrontCoverHeight, forKey: .templateFrontCoverHeight)
        try container.encodeIfPresent(templateSpineWidth, forKey: .templateSpineWidth)
        try container.encodeIfPresent(templateHingeWidth, forKey: .templateHingeWidth)
        try container.encodeIfPresent(templateWrapWidth, forKey: .templateWrapWidth)
    }
}

// ── KeyedDecodingContainer helpers ──────────────────────────────

extension KeyedDecodingContainer where Key == CoverData.CodingKeys {
    func doubleOrZero(_ key: Key) -> Double {
        if let d = try? decodeIfPresent(Double.self, forKey: key) { return d }
        if let s = try? decodeIfPresent(String.self, forKey: key), let d = Double(s) { return d }
        return 0.0
    }

    func doubleOrOne(_ key: Key) -> Double {
        if let d = try? decodeIfPresent(Double.self, forKey: key) { return d }
        if let s = try? decodeIfPresent(String.self, forKey: key), let d = Double(s) { return d }
        return 1.0
    }

    func doubleOrDefault(_ key: Key, defaultValue: Double) -> Double {
        if let d = try? decodeIfPresent(Double.self, forKey: key) { return d }
        if let s = try? decodeIfPresent(String.self, forKey: key), let d = Double(s) { return d }
        return defaultValue
    }

    func optionalDouble(_ key: Key) -> Double? {
        if let d = try? decodeIfPresent(Double.self, forKey: key) { return d }
        if let s = try? decodeIfPresent(String.self, forKey: key) {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return nil }
            return Double(trimmed)
        }
        return nil
    }

    func stringOrEmpty(_ key: Key) -> String {
        (try? decodeIfPresent(String.self, forKey: key)) ?? ""
    }

    func stringOrAuto(_ key: Key) -> String {
        let s = stringOrEmpty(key)
        return s.isEmpty ? "auto" : s
    }

    func stringOrDefault(_ key: Key, defaultValue: String) -> String {
        let s = stringOrEmpty(key).trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? defaultValue : s
    }

    /// A present, non-blank string; nil when the key is missing or blank.
    func optionalString(_ key: Key) -> String? {
        let s = stringOrEmpty(key).trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? nil : s
    }

    func boolOrFalse(_ key: Key) -> Bool {
        boolOrDefault(key, defaultValue: false)
    }

    func boolOrTrue(_ key: Key) -> Bool {
        boolOrDefault(key, defaultValue: true)
    }

    func boolOrDefault(_ key: Key, defaultValue: Bool) -> Bool {
        if let b = try? decodeIfPresent(Bool.self, forKey: key) { return b }
        if let s = try? decodeIfPresent(String.self, forKey: key) {
            switch s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "true", "yes", "1": return true
            case "false", "no", "0": return false
            default: break
            }
        }
        return defaultValue
    }

    func optionalBool(_ key: Key) -> Bool? {
        if let b = try? decodeIfPresent(Bool.self, forKey: key) { return b }
        if let s = try? decodeIfPresent(String.self, forKey: key) {
            switch s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "true", "yes", "1": return true
            case "false", "no", "0": return false
            default: return nil
            }
        }
        return nil
    }

    func decodeTrimPreset(forKey key: Key) throws -> TrimPreset? {
        guard contains(key) else { return nil }
        if let preset = try? decode(TrimPreset.self, forKey: key) { return preset }
        if let raw = try? decode(String.self, forKey: key) {
            return TrimPreset(fromLegacyString: raw)
        }
        return nil
    }

    /// Decode one geometry value for both bindings at once.
    ///
    /// The paperback falls back through the prefixed key, the canonical key, then
    /// `fallback`. The hardcover keeps nil when it has no key of its own, so it
    /// inherits the paperback until someone sets it.
    func perBinding(
        canonical: Key,
        paperback: Key,
        hardcover: Key,
        fallback: Key? = nil
    ) -> PerBinding {
        PerBinding(
            paperback: bindingDouble(
                canonical: canonical,
                paperback: paperback,
                hardcover: hardcover,
                bindingType: .pb,
                fallback: fallback
            ),
            hardcover: optionalDouble(hardcover)
        )
    }

    func bindingDouble(
        canonical: Key,
        paperback: Key,
        hardcover: Key,
        bindingType: BindingType,
        fallback: Key? = nil
    ) -> Double {
        let bindingKey = bindingType == .hc ? hardcover : paperback
        if let value = optionalDouble(bindingKey) {
            return value
        }
        if let value = optionalDouble(canonical) {
            return value
        }
        if let fallback, let value = optionalDouble(fallback) {
            return value
        }
        return 0.0
    }

    func bindingDoubleOrDefault(
        canonical: Key,
        paperback: Key,
        hardcover: Key,
        bindingType: BindingType,
        fallback: Key? = nil,
        defaultValue: Double
    ) -> Double {
        let bindingKey = bindingType == .hc ? hardcover : paperback
        if let value = optionalDouble(bindingKey) {
            return value
        }
        if let value = optionalDouble(canonical) {
            return value
        }
        if let fallback, let value = optionalDouble(fallback) {
            return value
        }
        return defaultValue
    }

    func bindingBool(
        canonical: Key,
        paperback: Key,
        hardcover: Key,
        bindingType: BindingType,
        fallback: Key? = nil
    ) -> Bool {
        let bindingKey = bindingType == .hc ? hardcover : paperback
        if let value = optionalBool(bindingKey) {
            return value
        }
        if let value = optionalBool(canonical) {
            return value
        }
        if let fallback, let value = optionalBool(fallback) {
            return value
        }
        return false
    }
}

extension TrimPreset {
    init(fromLegacyString raw: String) {
        let cleaned = raw.trimmingCharacters(in: .whitespaces).lowercased()
        switch cleaned {
        case "5x7.4", "5x7_4": self = .fiveX7_4
        case "5x8": self = .fiveX8
        case "5.06x7.81": self = .five06X7_81
        case "5.25x8": self = .five25X8
        case "5.5x8.5": self = .five5X8_5
        case "6x9": self = .sixX9
        case "6.14x9.21": self = .six14X9_21
        case "6.69x9.61": self = .six69X9_61
        case "7x10": self = .sevenX10
        case "7.44x9.69": self = .seven44X9_69
        case "7.5x9.25": self = .seven5X9_25
        case "8x10": self = .eightX10
        case "8.25x6": self = .eight25X6
        case "8.25x8.25": self = .eight25X8_25
        case "8.27x11.69": self = .eight27X11_69
        case "8.5x8.5": self = .eight5X8_5
        case "8.5x11": self = .eight5X11
        case "custom": self = .custom
        default: self = .custom
        }
    }
}
