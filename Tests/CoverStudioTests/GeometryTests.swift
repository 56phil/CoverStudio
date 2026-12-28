import Foundation
import XCTest

@testable import CoverStudio

final class GeometryTests: XCTestCase {

  // MARK: - Paperback

  func testPaperbackGeometryDimensions() throws {
    var data = CoverData()
    data.bindingType = .pb
    data.trimSize = .sixX9
    data.pbPageCount = 200
    data.interiorType = .blackWhite
    data.paperType = .white

    let g = try computeGeometry(from: data)

    XCTAssertEqual(g.frontWidth, CoverGeometry.px(6.0))
    XCTAssertEqual(g.frontHeight, CoverGeometry.px(9.0))
    XCTAssertEqual(g.bleed, CoverGeometry.px(0.125))
    XCTAssertEqual(g.spineWidth, CoverGeometry.px(200.0 * 0.002252))

    // totalWidth and totalHeight are computed from the sum of all inches then rounded once,
    // so independent component sums can differ by ±1 px. Test the total-inches path directly.
    XCTAssertEqual(g.totalWidth, CoverGeometry.px(2 * 0.125 + 6.0 + 6.0 + 200.0 * 0.002252))
    XCTAssertEqual(g.totalHeight, CoverGeometry.px(2 * 0.125 + 9.0))
  }

  func testFrontImageRegionCoversOuterEdge() throws {
    var data = CoverData()
    data.bindingType = .pb
    data.trimSize = .sixX9
    data.pbPageCount = 200
    data.interiorType = .blackWhite
    data.paperType = .white

    let g = try computeGeometry(from: data)

    // LTR: image runs from the spine to the outer right edge, bleed included.
    XCTAssertEqual(g.frontImageLeft, g.spineRight)
    XCTAssertEqual(g.frontImageLeft + g.frontImageWidth, g.totalWidth)
    XCTAssertGreaterThan(g.frontImageWidth, g.frontWidth)

    // RTL: image runs from the outer left edge to the spine.
    data.readingDirection = .rtl
    let rtl = try computeGeometry(from: data)
    XCTAssertEqual(rtl.frontImageLeft, 0)
    XCTAssertEqual(rtl.frontImageLeft + rtl.frontImageWidth, rtl.spineLeft)
    XCTAssertGreaterThan(rtl.frontImageWidth, rtl.frontWidth)
  }

  func testPaperbackPanelLayout() throws {
    var data = CoverData()
    data.bindingType = .pb
    data.trimSize = .sixX9
    data.pbPageCount = 200

    let g = try computeGeometry(from: data)

    // Panel adjacency: back | spine | front
    XCTAssertEqual(g.spineLeft, g.backRight)
    XCTAssertEqual(g.spineRight, g.frontLeft)

    // No hinge for paperback
    XCTAssertEqual(g.hinge, 0)

    // LTR: back is on the left, front on the right
    XCTAssertLessThan(g.effectiveBackLeft, g.effectiveFrontLeft)
  }

  func testPaperbackRTLSwapsBackAndFront() throws {
    var data = CoverData()
    data.bindingType = .pb
    data.trimSize = .sixX9
    data.pbPageCount = 200
    data.readingDirection = .rtl

    let g = try computeGeometry(from: data)

    XCTAssertEqual(g.effectiveFrontLeft, g.backLeft)
    XCTAssertEqual(g.effectiveBackLeft, g.frontLeft)
  }

  // A fixed extension is a different band on a 5×8 and a 6×9 book; a percentage of
  // the front cover's width keeps the proportion identical across trims.
  func testSpineBandPercentScalesWithFrontWidth() {
    var data = CoverData()
    data.spineColorExtensionInches = 0.5
    data.spineColorExtensionPercent = 8.07

    XCTAssertEqual(
      data.resolvedSpineColorExtensionInches(frontWidthInches: 6.197), 0.5001, accuracy: 0.0005)
    XCTAssertEqual(
      data.resolvedSpineColorExtensionInches(frontWidthInches: 5), 0.4035, accuracy: 0.0001)
  }

  func testSpineBandFallsBackToInchesWithoutAPercentage() {
    var data = CoverData()
    data.spineColorExtensionInches = 0.33

    XCTAssertEqual(
      data.resolvedSpineColorExtensionInches(frontWidthInches: 5), 0.33, accuracy: 0.0001)
  }

  func testCustomSpineOverridesCalculated() throws {
    var data = CoverData()
    data.bindingType = .pb
    data.trimSize = .sixX9
    data.pbPageCount = 200
    data.customSpineWidthInches = 0.5

    let g = try computeGeometry(from: data)
    XCTAssertEqual(g.spineWidth, CoverGeometry.px(0.5))
  }

  func testCustomTrimGeometry() throws {
    var data = CoverData()
    data.bindingType = .pb
    data.trimSize = .custom
    data.customTrimWidthInches = 5.5
    data.customTrimHeightInches = 8.5
    data.customBleedInches = 0.125
    data.customSafeMarginInches = 0.375
    data.pbPageCount = 300

    let g = try computeGeometry(from: data)
    XCTAssertEqual(g.frontWidth, CoverGeometry.px(5.5))
    XCTAssertEqual(g.frontHeight, CoverGeometry.px(8.5))
  }

  // MARK: - Hardcover

  func testHardcoverGeometryUsesTemplateFields() throws {
    var data = CoverData()
    data.bindingType = .hc
    data.templateFullCoverWidth = 13.996
    data.templateFullCoverHeight = 10.417
    data.templateFrontCoverWidth = 6.197
    data.templateFrontCoverHeight = 9.236
    data.templateSpineWidth = 0.421
    data.templateHingeWidth = 0.394
    data.templateWrapWidth = 0.591

    let g = try computeGeometry(from: data)

    XCTAssertEqual(g.totalWidth, CoverGeometry.px(13.996))
    XCTAssertEqual(g.totalHeight, CoverGeometry.px(10.417))
    XCTAssertEqual(g.frontWidth, CoverGeometry.px(6.197))
    XCTAssertEqual(g.frontHeight, CoverGeometry.px(9.236))
    XCTAssertEqual(g.spineWidth, CoverGeometry.px(0.421))
    XCTAssertEqual(g.hinge, CoverGeometry.px(0.394))
    XCTAssertEqual(g.wrap, CoverGeometry.px(0.591))
    XCTAssertEqual(g.bleed, 0)
  }

  // KDP hardcover layout is [wrap][back][spine][front][wrap] — panels are adjacent
  // to the spine; the hinge is a fold inside each panel, not an extra strip.
  // The panel chain must tile the canvas: wrap + back + spine + front + wrap
  // sums to the full width (±1px rounding), and no hinge strips shift the panels.
  func testHardcoverPanelsAreAdjacentToSpine() throws {
    var data = CoverData()
    data.bindingType = .hc
    data.templateFullCoverWidth = 14.009
    data.templateFullCoverHeight = 10.417
    data.templateFrontCoverWidth = 6.197
    data.templateFrontCoverHeight = 9.236
    data.templateSpineWidth = 0.434
    data.templateHingeWidth = 0.394
    data.templateWrapWidth = 0.591

    let g = try computeGeometry(from: data)

    XCTAssertEqual(g.backLeft, CoverGeometry.px(0.591))
    XCTAssertEqual(g.spineLeft, g.backLeft + g.frontWidth)
    XCTAssertEqual(g.frontLeft, g.spineRight)
    // No gap or overlap between panels and spine, either side.
    XCTAssertEqual(g.spineLeft - g.backRight, 0)
    XCTAssertEqual(g.frontLeft - g.spineRight, 0)
    // The chain [wrap][back][spine][front][wrap] fills the full canvas.
    XCTAssertEqual(
      g.wrap + g.frontWidth + g.spineWidth + g.frontWidth + g.wrap,
      g.totalWidth,
      accuracy: 1)
    // The spine sits centered between the two panel edges (no hinge shift).
    XCTAssertEqual(
      Double(g.spineLeft + g.spineRight) / 2, Double(g.totalWidth) / 2, accuracy: 1.5)
  }

  // KDP hardcover spine = page block (pages × paper thickness) + 0.189" board
  // allowance. Verified against KDP's calculator (100 pages B&W white → 0.4142").
  func testHardcoverSpineFormulaMatchesKDPCalculator() {
    XCTAssertEqual(
      HCDefaults(trimWidth: 6, trimHeight: 9).spineWidth(for: 100),
      100 * 0.002252 + 0.189,
      accuracy: 0.0001)
    XCTAssertEqual(
      HCDefaults(trimWidth: 6, trimHeight: 9)
        .spineWidth(for: 100, interior: .blackWhite, paper: .cream),
      100 * 0.0025 + 0.189,
      accuracy: 0.0001)
  }

  // MARK: - Error cases

  // Switching a paperback project to hardcover used to display the KDP estimates in
  // the template fields without storing them, so the renderer still reported a
  // missing template. Materializing them is what makes the switch usable.
  func testSwitchingToHardcoverMaterializesTheTemplate() throws {
    var data = CoverData()
    data.bindingType = .pb
    data.pbPageCount = 173
    data.hcPageCount = 173
    XCTAssertNil(data.templateFullCoverWidth)

    data.bindingType = .hc
    data.materializeHardcoverTemplate()

    let defaults = HCDefaults(trimWidth: 6, trimHeight: 9)
    let spine = defaults.spineWidth(
      for: 173, interior: data.interiorType, paper: data.paperType)
    XCTAssertEqual(
      try XCTUnwrap(data.templateFrontCoverWidth), defaults.frontWidth, accuracy: 0.0001)
    XCTAssertEqual(
      try XCTUnwrap(data.templateFrontCoverHeight), defaults.frontHeight, accuracy: 0.0001)
    XCTAssertEqual(
      try XCTUnwrap(data.templateFullCoverHeight), defaults.fullHeight, accuracy: 0.0001)
    XCTAssertEqual(try XCTUnwrap(data.templateSpineWidth), spine, accuracy: 0.0001)
    XCTAssertEqual(
      try XCTUnwrap(data.templateFullCoverWidth),
      defaults.frontWidth * 2 + spine + defaults.wrapWidth * 2,
      accuracy: 0.0001)
    XCTAssertEqual(try XCTUnwrap(data.templateHingeWidth), defaults.hingeWidth, accuracy: 0.0001)
    XCTAssertEqual(try XCTUnwrap(data.templateWrapWidth), defaults.wrapWidth, accuracy: 0.0001)

    // The point of filling them: the renderer now has what it needs.
    XCTAssertNoThrow(try computeGeometry(from: data))
  }

  func testMaterializingTheTemplateKeepsPrinterValues() {
    var data = CoverData()
    data.bindingType = .hc
    data.templateFullCoverWidth = 13.996
    data.templateSpineWidth = 0.421

    data.materializeHardcoverTemplate()

    XCTAssertEqual(data.templateFullCoverWidth, 13.996)
    XCTAssertEqual(data.templateSpineWidth, 0.421)
    XCTAssertEqual(data.templateHingeWidth ?? 0, 0.394, accuracy: 0.0001)
  }

  func testMaterializingDoesNothingForPaperback() {
    var data = CoverData()
    data.bindingType = .pb

    data.materializeHardcoverTemplate()

    XCTAssertNil(data.templateFullCoverWidth)
    XCTAssertNil(data.templateSpineWidth)
  }

  func testInteriorChangeClampsAnUnavailablePaper() {
    var data = CoverData()
    data.bindingType = .pb
    data.paperType = .cream
    data.interiorType = .standardColor

    data.clampPaperTypeToAvailable()

    XCTAssertEqual(data.paperType, .white)
    XCTAssertNoThrow(try computeGeometry(from: data))
  }

  func testClampingKeepsAnAvailablePaper() {
    var data = CoverData()
    data.bindingType = .pb
    data.paperType = .cream
    data.interiorType = .blackWhite

    data.clampPaperTypeToAvailable()

    XCTAssertEqual(data.paperType, .cream)
  }

  func testHardcoverDoesNotOfferGroundwood() {
    var data = CoverData()
    data.bindingType = .hc
    XCTAssertFalse(data.availablePaperTypes.contains(.groundwood))
    XCTAssertTrue(data.availablePaperTypes.contains(.cream))
  }

  func testTurningOffThePresetSeedsCustomDimensions() throws {
    var data = CoverData()
    data.bindingType = .pb
    data.trimSize = .sixX9

    data.setUsesPresetTrim(false)

    XCTAssertEqual(data.trimSize, .custom)
    XCTAssertFalse(data.platformPreset)
    XCTAssertEqual(data.customTrimWidthInches, 6, accuracy: 0.0001)
    XCTAssertEqual(data.customTrimHeightInches, 9, accuracy: 0.0001)
    XCTAssertEqual(try computeGeometry(from: data).frontWidthInches, 6, accuracy: 0.0001)
  }

  func testTurningThePresetBackOnSnapsToTheNearest() {
    var data = CoverData()
    data.bindingType = .pb
    data.setUsesPresetTrim(false)

    data.setUsesPresetTrim(true)

    XCTAssertEqual(data.trimSize, .sixX9)
    XCTAssertTrue(data.platformPreset)
  }

  func testCustomDimensionsSnapToTheMatchingPreset() {
    var data = CoverData()
    data.bindingType = .pb
    data.trimSize = .custom
    data.customTrimWidthInches = 5.5
    data.customTrimHeightInches = 8.5

    data.setUsesPresetTrim(true)

    XCTAssertEqual(data.trimSize, .five5X8_5)
  }

  func testHardcoversDoNotSnapToAPaperbackTrim() {
    var data = CoverData()
    data.bindingType = .hc
    data.trimSize = .custom
    data.customTrimWidthInches = 5.0
    data.customTrimHeightInches = 8.0

    data.setUsesPresetTrim(true)

    XCTAssertNotEqual(data.trimSize, .fiveX8, "5×8 is not offered as a hardcover preset")
  }

  func testPageCountAppliesToTheActiveBinding() {
    var data = CoverData()
    data.bindingType = .pb
    data.applyPageCount(173)

    XCTAssertEqual(data.pbPageCount, 173)
    XCTAssertEqual(data.pageCount, 173)
    XCTAssertEqual(data.resolvedPageCount(), 173)

    data.bindingType = .hc
    data.applyPageCount(150)

    XCTAssertEqual(data.hcPageCount, 150)
    XCTAssertEqual(data.pbPageCount, 173, "the other binding keeps its own count")
    XCTAssertEqual(data.resolvedPageCount(), 150)
  }

  func testRecomputingTheTemplateFollowsThePageCount() throws {
    var data = CoverData()
    data.bindingType = .hc
    data.hcPageCount = 200
    data.materializeHardcoverTemplate()
    let spineFor200 = try XCTUnwrap(data.templateSpineWidth)

    // Materializing never overwrites: a printer's template has to survive a page edit.
    data.hcPageCount = 300
    data.materializeHardcoverTemplate()
    XCTAssertEqual(data.templateSpineWidth, spineFor200)

    // Recomputing is the explicit "the page count changed, cut it again" action.
    data.recomputeHardcoverTemplate()
    XCTAssertEqual(
      try XCTUnwrap(data.templateSpineWidth),
      data.hardcoverDefaults.spineWidth(
        for: 300, interior: data.interiorType, paper: data.paperType),
      accuracy: 0.0001)
  }

  // MARK: - Error cases

  func testGeometryThrowsForZeroCustomTrimWidth() {
    var data = CoverData()
    data.bindingType = .pb
    data.trimSize = .custom
    data.customTrimWidthInches = 0
    data.customTrimHeightInches = 9

    XCTAssertThrowsError(try computeGeometry(from: data)) { error in
      guard let gErr = error as? GeometryError,
        case .customTrimMustBePositive = gErr
      else {
        XCTFail("Expected GeometryError.customTrimMustBePositive, got \(error)")
        return
      }
    }
  }

  func testGeometryThrowsForMissingHardcoverTemplate() {
    var data = CoverData()
    data.bindingType = .hc

    XCTAssertThrowsError(try computeGeometry(from: data)) { error in
      guard let gErr = error as? GeometryError,
        case .hardcoverMissingTemplate = gErr
      else {
        XCTFail("Expected GeometryError.hardcoverMissingTemplate, got \(error)")
        return
      }
    }
  }

  func testGeometryThrowsForUnknownSpineMultiplierCombination() {
    var data = CoverData()
    data.bindingType = .pb
    data.trimSize = .sixX9
    data.interiorType = .standardColor
    data.paperType = .cream  // no multiplier for standardColor + cream

    XCTAssertThrowsError(try computeGeometry(from: data)) { error in
      guard let gErr = error as? GeometryError,
        case .noSpineMultiplier = gErr
      else {
        XCTFail("Expected GeometryError.noSpineMultiplier, got \(error)")
        return
      }
    }
  }

  // MARK: - DPI helper

  func testPxHelperRoundsCorrectly() {
    XCTAssertEqual(CoverGeometry.px(1.0), 300)
    XCTAssertEqual(CoverGeometry.px(0.5), 150)
    XCTAssertEqual(CoverGeometry.px(0.125), 38)  // 37.5 rounds to 38
    XCTAssertEqual(CoverGeometry.px(6.0), 1800)
    XCTAssertEqual(CoverGeometry.px(9.0), 2700)
  }
}
