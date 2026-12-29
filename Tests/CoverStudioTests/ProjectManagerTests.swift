import AppKit
import Foundation
import XCTest
import Yams

@testable import CoverStudio

final class ProjectManagerTests: XCTestCase {
  private var temporaryRoots: [URL] = []

  override func tearDownWithError() throws {
    for root in temporaryRoots {
      try? FileManager.default.removeItem(at: root)
    }
    temporaryRoots.removeAll()
    try super.tearDownWithError()
  }

  func testLoadsMarkdownFrontmatterWithLegacyHardcoverKeys() throws {
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 1
        binding_type: hc
        trim_size: 6x9
        page_count: 91
        front_cover_image: cover/assets/base.png
        front_text: false
        title: On Proportion
        author_name: Philip Huffman
        hc_front_image_offset_x_inches: 0.18
        hc_front_title_center_x: true
        hc_front_title_center_y: true
        hc_front_subtitle_scale: 1.35
        hc_spine_title_offset_x_inches: 0.025
        back_author_bio_paragraph_gap_points: 10
        author_photo_circular: false
        template_full_cover_width: 13.996
        template_full_cover_height: 10.417
        template_front_cover_width: 6.197
        template_front_cover_height: 9.236
        template_spine_width: 0.421
        template_hinge_width: 0.394
        template_wrap_width: 0.591
        ---

        # Cover Metadata
        """)

    let data = try ProjectManager.load(from: coverURL)

    XCTAssertEqual(data.bindingType, .hc)
    XCTAssertEqual(data.trimSize, .sixX9)
    XCTAssertEqual(data.pbPageCount, 91)
    XCTAssertEqual(data.hcPageCount, 91)
    XCTAssertEqual(data.resolvedPageCount(), 91)
    XCTAssertEqual(data.frontCoverImage, "cover/assets/base.png")
    XCTAssertFalse(data.frontText)
    XCTAssertEqual(data.resolvedImageOffsetX(), 0.18, accuracy: 0.0001)
    XCTAssertTrue(data.resolvedTitleCenterX())
    XCTAssertTrue(data.resolvedTitleCenterY())
    XCTAssertEqual(data.resolvedSubtitleScale(), 1.35, accuracy: 0.0001)
    XCTAssertEqual(data.spineTitleOffsetXInches, 0.025, accuracy: 0.0001)
    XCTAssertEqual(
      data.spineColorExtensionInches, CoverLayoutDefaults.spineColorExtensionInches,
      accuracy: 0.0001)
    XCTAssertEqual(data.authorPhotoScaleInches, 1.18, accuracy: 0.0001)
    XCTAssertEqual(data.authorPhotoShape, .square)
    XCTAssertEqual(data.authorBioParagraphGapPoints, 10, accuracy: 0.0001)
  }

  func testResolvesBookRootAndCoverRelativeAssetPaths() throws {
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 1
        title: Example
        ---
        """)
    let bookRoot = ProjectManager.projectRoot(for: coverURL)
    let assetURL =
      bookRoot
      .appendingPathComponent("cover", isDirectory: true)
      .appendingPathComponent("assets", isDirectory: true)
      .appendingPathComponent("base.png")
    try FileManager.default.createDirectory(
      at: assetURL.deletingLastPathComponent(),
      withIntermediateDirectories: true
    )
    try Data().write(to: assetURL)

    XCTAssertEqual(
      ProjectManager.resolveImagePath("cover/assets/base.png", relativeTo: coverURL),
      assetURL.path
    )
    XCTAssertEqual(
      ProjectManager.resolveImagePath("assets/base.png", relativeTo: coverURL),
      assetURL.path
    )
  }

  func testResolveCoverFileReturnsExistingMarkdown() throws {
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 1
        title: Existing Book
        ---
        """)
    let bookRoot = ProjectManager.projectRoot(for: coverURL)

    let resolved = try ProjectManager.resolveCoverFile(in: bookRoot)

    XCTAssertEqual(resolved, coverURL)
  }

  func testResolveCoverFileScaffoldsWhenNoCoverFolderExists() throws {
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("CoverStudioTests-\(UUID().uuidString)", isDirectory: true)
    temporaryRoots.append(root)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)

    let resolved = try ProjectManager.resolveCoverFile(in: root)

    XCTAssertEqual(
      resolved,
      root.appendingPathComponent("cover", isDirectory: true).appendingPathComponent("cover.md")
    )
    XCTAssertTrue(FileManager.default.fileExists(atPath: resolved.path))

    let data = try ProjectManager.load(from: resolved)
    XCTAssertEqual(data.schemaVersion, currentSchemaVersion)
    XCTAssertEqual(data.bindingType, .pb)
    XCTAssertEqual(data.trimSize, .sixX9)
    XCTAssertEqual(data.title, "")

    // Scaffold must be a loadable Markdown file with YAML frontmatter.
    let contents = try String(contentsOf: resolved, encoding: .utf8)
    XCTAssertTrue(contents.hasPrefix("---\n"))
    XCTAssertTrue(contents.contains("schema_version: 2"))
  }

  func testExportDirectoryCreatesTheProjectCoverFolder() throws {
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("CoverStudioTests-\(UUID().uuidString)", isDirectory: true)
    temporaryRoots.append(root)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)

    let directory = try ProjectManager.exportDirectory(in: root)

    XCTAssertEqual(directory, root.appendingPathComponent("cover", isDirectory: true))
    var isDirectory: ObjCBool = false
    XCTAssertTrue(
      FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory))
    XCTAssertTrue(isDirectory.boolValue)
  }

  func testExportDirectoryKeepsExistingCoverFolderAndItsContents() throws {
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 1
        title: Existing Book
        ---
        """)
    let bookRoot = ProjectManager.projectRoot(for: coverURL)

    let directory = try ProjectManager.exportDirectory(in: bookRoot)

    XCTAssertEqual(directory, bookRoot.appendingPathComponent("cover", isDirectory: true))
    XCTAssertTrue(FileManager.default.fileExists(atPath: coverURL.path))
  }

  func testSavingMarkdownPreservesBodyAndUnknownGeneratorKeys() throws {
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 1
        title: Old Title
        kindle_write_latest: true
        layouts: ""
        ---

        # Cover Metadata

        Edit the YAML frontmatter directly.
        """)

    var data = try ProjectManager.load(from: coverURL)
    data.title = "New Title"
    data.frontText = false
    try ProjectManager.save(data, to: coverURL)

    let saved = try String(contentsOf: coverURL, encoding: .utf8)
    XCTAssertTrue(saved.contains("title: New Title"))
    XCTAssertTrue(saved.contains("front_text: false"))
    XCTAssertTrue(saved.contains("kindle_write_latest: true"))
    XCTAssertTrue(saved.contains("layouts: ''") || saved.contains("layouts: \"\""))
    XCTAssertTrue(saved.contains("# Cover Metadata"))
    XCTAssertTrue(saved.contains("Edit the YAML frontmatter directly."))
  }

  func testSavingMarkdownUpdatesBindingSpecificFrontKeys() throws {
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 1
        binding_type: hc
        title: On Proportion
        hc_front_image_offset_x_inches: 0.18
        hc_front_title_offset_x_inches: -0.3
        hc_front_subtitle_offset_y_inches: 0
        hc_front_author_offset_y_inches: -0.25
        pb_front_title_offset_x_inches: 0.05
        ---
        """)

    var data = try ProjectManager.load(from: coverURL)
    data.hcFrontImageOffsetXInches = 0.22
    data.hcFrontTitleOffsetXInches = -0.35
    data.hcFrontTitleCenterX = true
    data.hcFrontTitleCenterY = true
    data.hcFrontSubtitleOffsetYInches = 0.08
    data.hcFrontSubtitleCenterX = true
    data.hcFrontSubtitleScale = 1.4
    data.hcFrontAuthorOffsetYInches = -0.3
    data.hcFrontAuthorCenterY = true
    try ProjectManager.save(data, to: coverURL)

    let saved = try savedFrontmatterMap(from: coverURL)
    XCTAssertEqual(
      try numericValue(saved, "hc_front_image_offset_x_inches"), 0.22, accuracy: 0.0001)
    XCTAssertEqual(
      try numericValue(saved, "hc_front_title_offset_x_inches"), -0.35, accuracy: 0.0001)
    XCTAssertEqual(saved["hc_front_title_center_x"] as? Bool, true)
    XCTAssertEqual(saved["hc_front_title_center_y"] as? Bool, true)
    XCTAssertEqual(
      try numericValue(saved, "hc_front_subtitle_offset_y_inches"), 0.08, accuracy: 0.0001)
    XCTAssertEqual(saved["hc_front_subtitle_center_x"] as? Bool, true)
    XCTAssertEqual(try numericValue(saved, "hc_front_subtitle_scale"), 1.4, accuracy: 0.0001)
    XCTAssertEqual(
      try numericValue(saved, "hc_front_author_offset_y_inches"), -0.3, accuracy: 0.0001)
    XCTAssertEqual(saved["hc_front_author_center_y"] as? Bool, true)
    XCTAssertEqual(
      try numericValue(saved, "pb_front_title_offset_x_inches"), 0.05, accuracy: 0.0001)
  }

  // The percentage is the key that lets one cover.md serve two trims, so it has to
  // survive a save round-trip and win over the fixed inches once it is set.
  func testSpineBandPercentPersistsThroughSaveAndLoad() throws {
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 1
        binding_type: pb
        trim_size: 6x9
        page_count: 206
        spine_color: "#6C1715"
        spine_color_extension_inches: 0.5
        ---
        """)

    var data = try ProjectManager.load(from: coverURL)
    XCTAssertEqual(data.spineColorExtensionPercent, 0, accuracy: 0.0001)
    XCTAssertEqual(
      data.resolvedSpineColorExtensionInches(frontWidthInches: 5), 0.5, accuracy: 0.0001)

    data.spineColorExtensionPercent = 8.07
    try ProjectManager.save(data, to: coverURL)

    let saved = try savedFrontmatterMap(from: coverURL)
    XCTAssertEqual(
      try numericValue(saved, "spine_color_extension_percent"), 8.07, accuracy: 0.0001)

    let reloaded = try ProjectManager.load(from: coverURL)
    XCTAssertEqual(
      reloaded.resolvedSpineColorExtensionInches(frontWidthInches: 5), 0.4035, accuracy: 0.0001)
  }

  func testPageCountIsBindingSpecific() throws {
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 1
        binding_type: hc
        page_count: 91
        pb_page_count: 130
        hc_page_count: 91
        template_full_cover_width: 13.996
        template_full_cover_height: 10.417
        template_front_cover_width: 6.197
        template_front_cover_height: 9.236
        template_spine_width: 0.421
        template_hinge_width: 0.394
        template_wrap_width: 0.591
        ---
        """)

    var data = try ProjectManager.load(from: coverURL)
    XCTAssertEqual(data.resolvedPageCount(), 91)

    data.hcPageCount = 95
    try ProjectManager.save(data, to: coverURL)

    let saved = try savedFrontmatterMap(from: coverURL)
    XCTAssertEqual(try numericValue(saved, "page_count"), 95, accuracy: 0.0001)
    XCTAssertEqual(try numericValue(saved, "pb_page_count"), 130, accuracy: 0.0001)
    XCTAssertEqual(try numericValue(saved, "hc_page_count"), 95, accuracy: 0.0001)
  }

  func testSavingMarkdownPreservesBackTextWidths() throws {
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 1
        title: Width Test
        blurb_width_inches: 4.25
        author_bio_width_inches: 3.5
        ---
        """)

    var data = try ProjectManager.load(from: coverURL)
    XCTAssertEqual(data.blurbWidthInches, 4.25, accuracy: 0.0001)
    XCTAssertEqual(data.authorBioWidthInches, 3.5, accuracy: 0.0001)

    data.blurbWidthInches = 4.0
    data.authorBioWidthInches = 3.25
    try ProjectManager.save(data, to: coverURL)

    let saved = try savedFrontmatterMap(from: coverURL)
    XCTAssertEqual(try numericValue(saved, "blurb_width_inches"), 4.0, accuracy: 0.0001)
    XCTAssertEqual(try numericValue(saved, "author_bio_width_inches"), 3.25, accuracy: 0.0001)
  }

  func testBlankBindingSpecificBackKeysFallBackToCanonicalValues() throws {
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 1
        binding_type: hc
        title: Back Cover
        blurb_offset_x_inches: 0.4
        blurb_width_inches: 3.75
        hc_back_blurb_offset_x_inches: ""
        hc_back_blurb_width_inches: ""
        quote_offset_y_inches: 0.2
        hc_back_quote_offset_y_inches: ""
        author_bio_offset_y_inches: -1.5
        author_bio_width_inches: 3.25
        hc_back_author_bio_offset_y_inches: ""
        hc_back_author_bio_width_inches: ""
        author_photo_offset_x_inches: -0.25
        hc_back_author_image_offset_x_inches: ""
        ---
        """)

    let data = try ProjectManager.load(from: coverURL)

    XCTAssertEqual(data.blurbOffsetXInches, 0.4, accuracy: 0.0001)
    XCTAssertEqual(data.blurbWidthInches, 3.75, accuracy: 0.0001)
    XCTAssertEqual(data.quoteOffsetYInches, 0.2, accuracy: 0.0001)
    XCTAssertEqual(data.authorBioOffsetYInches, -1.5, accuracy: 0.0001)
    XCTAssertEqual(data.authorBioWidthInches, 3.25, accuracy: 0.0001)
    XCTAssertEqual(data.authorPhotoOffsetXInches, -0.25, accuracy: 0.0001)
  }

  func testHardcoverBlurbAndBioDefaultToCanonicalValuesWhenAbsent() throws {
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 1
        binding_type: hc
        title: Legacy Back Cover
        blurb: Shared blurb.
        author_bio: Shared bio.
        ---
        """)

    let data = try ProjectManager.load(from: coverURL)

    XCTAssertEqual(data.blurb, "Shared blurb.")
    XCTAssertEqual(data.hcBlurb, "Shared blurb.")
    XCTAssertEqual(data.authorBio, "Shared bio.")
    XCTAssertEqual(data.hcAuthorBio, "Shared bio.")
    XCTAssertEqual(data.resolvedBlurb(), "Shared blurb.")
    XCTAssertEqual(data.resolvedAuthorBio(), "Shared bio.")
  }

  func testHardcoverBlurbAndBioPersistIndependentlyOfPaperback() throws {
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 1
        binding_type: hc
        title: Split Back Copy
        blurb: Paperback blurb.
        hc_blurb: Hardcover blurb.
        author_bio: Paperback bio.
        hc_author_bio: Hardcover bio.
        ---
        """)

    var data = try ProjectManager.load(from: coverURL)

    XCTAssertEqual(data.resolvedBlurb(), "Hardcover blurb.")
    XCTAssertEqual(data.resolvedAuthorBio(), "Hardcover bio.")
    data.bindingType = .pb
    XCTAssertEqual(data.resolvedBlurb(), "Paperback blurb.")
    XCTAssertEqual(data.resolvedAuthorBio(), "Paperback bio.")

    data.hcBlurb = "Revised hardcover blurb."
    data.hcAuthorBio = "Revised hardcover bio."
    try ProjectManager.save(data, to: coverURL)

    let reloaded = try ProjectManager.load(from: coverURL)
    XCTAssertEqual(reloaded.blurb, "Paperback blurb.")
    XCTAssertEqual(reloaded.hcBlurb, "Revised hardcover blurb.")
    XCTAssertEqual(reloaded.authorBio, "Paperback bio.")
    XCTAssertEqual(reloaded.hcAuthorBio, "Revised hardcover bio.")
  }

  func testSavingHardcoverUpdatesBindingSpecificBackKeys() throws {
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 1
        binding_type: hc
        title: Back Cover
        hc_back_blurb_offset_x_inches: 0
        hc_back_blurb_width_inches: 0
        hc_back_quote_offset_y_inches: 0
        hc_back_author_bio_offset_y_inches: 0
        hc_back_author_bio_width_inches: 0
        hc_back_author_image_offset_y_inches: 0
        ---
        """)

    var data = try ProjectManager.load(from: coverURL)
    data.blurbOffsetXInches = 0.3
    data.blurbWidthInches = 4.1
    data.quoteOffsetYInches = 0.45
    data.authorBioOffsetYInches = -1.2
    data.authorBioWidthInches = 3.4
    data.authorPhotoOffsetYInches = 0.6
    data.authorPhotoShape = .raw
    try ProjectManager.save(data, to: coverURL)

    let saved = try savedFrontmatterMap(from: coverURL)
    XCTAssertEqual(try numericValue(saved, "hc_back_blurb_offset_x_inches"), 0.3, accuracy: 0.0001)
    XCTAssertEqual(try numericValue(saved, "hc_back_blurb_width_inches"), 4.1, accuracy: 0.0001)
    XCTAssertEqual(try numericValue(saved, "hc_back_quote_offset_y_inches"), 0.45, accuracy: 0.0001)
    XCTAssertEqual(
      try numericValue(saved, "hc_back_author_bio_offset_y_inches"), -1.2, accuracy: 0.0001)
    XCTAssertEqual(
      try numericValue(saved, "hc_back_author_bio_width_inches"), 3.4, accuracy: 0.0001)
    XCTAssertEqual(
      try numericValue(saved, "hc_back_author_image_offset_y_inches"), 0.6, accuracy: 0.0001)
    XCTAssertEqual(saved["author_photo_shape"] as? String, "raw")
  }

  func testSwitchingBindingKeepsBothBindingsBackGeometry() throws {
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 2
        binding_type: pb
        blurb_offset_x_inches: 0.9
        blurb_width_inches: 4.5
        pb_back_blurb_offset_x_inches: 0.9
        pb_back_blurb_width_inches: 4.5
        hc_back_blurb_offset_x_inches: 2.2
        hc_back_blurb_width_inches: 3.1
        ---
        """)

    var data = try ProjectManager.load(from: coverURL)
    XCTAssertEqual(data.blurbOffsetXInches, 0.9, accuracy: 0.0001)

    // The editor's binding picker writes this directly. It must not leave the
    // hardcover showing the paperback's geometry.
    data.bindingType = .hc
    XCTAssertEqual(data.blurbOffsetXInches, 2.2, accuracy: 0.0001)
    XCTAssertEqual(data.blurbWidthInches, 3.1, accuracy: 0.0001)

    // An edit made while the hardcover is shown belongs to the hardcover only.
    data.blurbOffsetYInches = 0.35
    try ProjectManager.save(data, to: coverURL)

    let saved = try savedFrontmatterMap(from: coverURL)
    XCTAssertEqual(try numericValue(saved, "pb_back_blurb_offset_x_inches"), 0.9, accuracy: 0.0001)
    XCTAssertEqual(try numericValue(saved, "hc_back_blurb_offset_x_inches"), 2.2, accuracy: 0.0001)
    XCTAssertEqual(try numericValue(saved, "hc_back_blurb_offset_y_inches"), 0.35, accuracy: 0.0001)

    var reloaded = try ProjectManager.load(from: coverURL)
    reloaded.bindingType = .pb
    XCTAssertEqual(reloaded.blurbOffsetXInches, 0.9, accuracy: 0.0001)
    XCTAssertEqual(reloaded.blurbOffsetYInches, 0, accuracy: 0.0001)
  }

  func testSavingAPaperbackDoesNotMaterializeHardcoverGeometry() throws {
    // The hardcover follows the paperback until it is given a value. A save while
    // the paperback is shown must not freeze that inheritance by writing the
    // paperback's numbers into the hc_ keys.
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 2
        binding_type: pb
        blurb_offset_x_inches: 0.9
        blurb_width_inches: 4.5
        ---
        """)

    var data = try ProjectManager.load(from: coverURL)
    data.blurbOffsetYInches = 0.2
    try ProjectManager.save(data, to: coverURL)

    let saved = try savedFrontmatterMap(from: coverURL)
    XCTAssertNil(
      saved["hc_back_blurb_offset_x_inches"],
      "The hardcover has no value of its own, so no hc key should be written")
    XCTAssertNil(saved["hc_back_blurb_width_inches"])

    var reloaded = try ProjectManager.load(from: coverURL)
    reloaded.bindingType = .hc
    XCTAssertEqual(reloaded.blurbOffsetXInches, 0.9, accuracy: 0.0001)
    XCTAssertEqual(reloaded.blurbWidthInches, 4.5, accuracy: 0.0001)
  }

  func testQuotedBooleansAreHonored() throws {
    // A quoted "false" is a String to YAML. The strict Bool decode used to fail and
    // fall back to the default, so a precomposed cover got text drawn over it.
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 2
        front_text: "false"
        spine_text: "no"
        ---
        """)

    let data = try ProjectManager.load(from: coverURL)

    XCTAssertFalse(data.frontText)
    XCTAssertFalse(data.spineText)
  }

  func testHardcoverFrontOffsetsFollowCanonicalKeysWhenAbsent() throws {
    // A hand-written hardcover cover.md uses the canonical front keys. Reading only
    // hc_front_* left every offset at 0 and every scale at 1.
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 2
        binding_type: hc
        front_title_offset_y_inches: 0.3
        front_title_scale: 1.2
        front_title_center_x: true
        ---
        """)

    let data = try ProjectManager.load(from: coverURL)

    XCTAssertEqual(data.resolvedOffsetY(), 0.3, accuracy: 0.0001)
    XCTAssertEqual(data.resolvedTitleScale(), 1.2, accuracy: 0.0001)
    XCTAssertTrue(data.resolvedTitleCenterX())
  }

  func testSavingDoesNotMaterializeTheHardcoverCopies() throws {
    // The hc_* keys mean "the hardcover has its own value". Writing the paperback's
    // numbers into them on a save froze the inheritance permanently.
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 2
        binding_type: pb
        blurb: Shared blurb.
        author_bio: Shared bio.
        front_title_offset_y_inches: 0.25
        ---
        """)

    var data = try ProjectManager.load(from: coverURL)
    data.title = "Edited"
    try ProjectManager.save(data, to: coverURL)

    let saved = try savedFrontmatterMap(from: coverURL)
    XCTAssertNil(saved["hc_blurb"])
    XCTAssertNil(saved["hc_author_bio"])
    XCTAssertNil(saved["hc_front_title_offset_y_inches"])

    // The inheritance itself still works.
    XCTAssertEqual(data.hcBlurb, "Shared blurb.")
    XCTAssertEqual(data.hcFrontTitleOffsetYInches, 0.25, accuracy: 0.0001)
  }

  func testSavingPreservesKeysTheModelDoesNotKnow() throws {
    // Other tools write keys this version does not read; the help and README promise
    // they survive a save. `fd` carries several.
    let coverURL = try makeCoverFile(
      contents: """
        ---
        schema_version: 2
        binding_type: pb
        title: Kept
        kdp_spine_width: 0.6056
        spine_text_color: '#F2EDD8'
        front_gradient_top_alpha: 0.5
        ---
        """)

    var data = try ProjectManager.load(from: coverURL)
    data.title = "Edited"
    try ProjectManager.save(data, to: coverURL)

    let saved = try savedFrontmatterMap(from: coverURL)
    XCTAssertEqual(try numericValue(saved, "kdp_spine_width"), 0.6056, accuracy: 0.0001)
    XCTAssertEqual(try numericValue(saved, "front_gradient_top_alpha"), 0.5, accuracy: 0.0001)
    XCTAssertEqual(saved["spine_text_color"] as? String, "#F2EDD8")
  }

  func testResetDefaultLocationsRestoresAllLayoutOffsetsAndSizes() {
    var data = CoverData()
    data.frontCoverImageOffsetXInches = 0.12
    data.frontTitleOffsetYInches = -0.2
    data.frontSubtitleOffsetYInches = 0.3
    data.frontSubtitleScale = 1.6
    data.frontAuthorOffsetXInches = 0.1
    data.hcFrontTitleOffsetXInches = 0.4
    data.hcFrontSubtitleScale = 0.7
    data.hcFrontAuthorOffsetYInches = -0.15
    data.spineTextOffsetInches = 0.05
    data.spineColorExtensionInches = 0.7
    data.spineTitleOffsetYInches = 0.25
    data.blurbOffsetYInches = 0.5
    data.quoteAttributionOffsetXInches = -0.1
    data.authorBioOffsetYInches = -0.25
    data.authorBioParagraphGapPoints = 14.0
    data.authorPhotoScaleInches = 2.0
    data.authorPhotoOffsetXInches = 0.3

    data.applyDefaultLocations()

    XCTAssertEqual(data.frontCoverImageOffsetXInches, 0.0, accuracy: 0.0001)
    XCTAssertEqual(data.frontTitleOffsetYInches, 0.0, accuracy: 0.0001)
    XCTAssertEqual(data.frontSubtitleOffsetYInches, 0.0, accuracy: 0.0001)
    XCTAssertEqual(data.frontSubtitleScale, 1.0, accuracy: 0.0001)
    XCTAssertEqual(data.frontAuthorOffsetXInches, 0.0, accuracy: 0.0001)
    XCTAssertEqual(data.hcFrontTitleOffsetXInches, 0.0, accuracy: 0.0001)
    XCTAssertEqual(data.hcFrontSubtitleScale, 1.0, accuracy: 0.0001)
    XCTAssertEqual(data.hcFrontAuthorOffsetYInches, 0.0, accuracy: 0.0001)
    XCTAssertEqual(data.spineTextOffsetInches, 0.0, accuracy: 0.0001)
    XCTAssertEqual(
      data.spineColorExtensionInches, CoverLayoutDefaults.spineColorExtensionInches,
      accuracy: 0.0001)
    XCTAssertEqual(data.spineTitleOffsetYInches, 0.0, accuracy: 0.0001)
    XCTAssertEqual(data.blurbOffsetYInches, 0.0, accuracy: 0.0001)
    XCTAssertEqual(data.quoteAttributionOffsetXInches, 0.0, accuracy: 0.0001)
    XCTAssertEqual(data.authorBioOffsetYInches, 0.0, accuracy: 0.0001)
    XCTAssertEqual(
      data.authorBioParagraphGapPoints, CoverLayoutDefaults.backAuthorBioParagraphGapPoints,
      accuracy: 0.0001)
    XCTAssertEqual(
      data.authorPhotoScaleInches, CoverLayoutDefaults.backAuthorPhotoSizeInches, accuracy: 0.0001)
    XCTAssertEqual(data.authorPhotoOffsetXInches, 0.0, accuracy: 0.0001)
    XCTAssertEqual(data.authorPhotoOffsetYInches, 0.0, accuracy: 0.0001)
  }

  func testBackBarcodeZoneBottomIsQuarterInchAboveTrimBottom() throws {
    var data = CoverData()
    data.bindingType = .pb
    data.trimSize = .sixX9
    data.pageCount = 200

    let geometry = try computeGeometry(from: data)

    XCTAssertEqual(
      geometry.trimBottom - geometry.backBarcodeZoneBottom,
      CoverGeometry.px(CoverLayoutDefaults.backBarcodeBottomMarginInches)
    )
  }

  func testRendererUsesConfiguredTitleColor() throws {
    var data = CoverData()
    data.bindingType = .pb
    data.trimSize = .sixX9
    data.pageCount = 200
    data.frontText = true
    data.title = "TEST"
    data.colorTitle = "#ff0000"

    let geometry = try computeGeometry(from: data)
    let renderer = CoverRenderer(data: data, geometry: geometry)
    guard let image = renderer.renderFullCover(includeGuides: false) else {
      XCTFail("Expected rendered cover image")
      return
    }

    let frontLeft = geometry.effectiveFrontLeft
    let frontRight = geometry.effectiveFrontRight
    let sampleRect = CGRect(
      x: frontLeft,
      y: 0,
      width: frontRight - frontLeft,
      height: image.height
    )

    let pixels = try pixels(in: sampleRect, from: image)
    XCTAssertTrue(
      pixels.contains { pixel in pixel.red > 180 && pixel.green < 80 && pixel.blue < 80 },
      "Rendered title should contain pixels matching the configured red title color."
    )
  }

  func testRendererUsesTitleColorForAllFrontText() throws {
    var data = CoverData()
    data.bindingType = .pb
    data.trimSize = .sixX9
    data.pageCount = 200
    data.frontText = true
    data.title = "TITLE"
    data.subtitle = "SUBTITLE"
    data.authorName = "AUTHOR"
    data.colorTitle = "#0000ff"
    data.colorBody = "#ff0000"

    let geometry = try computeGeometry(from: data)
    let image = try XCTUnwrap(
      CoverRenderer(data: data, geometry: geometry).renderFullCover(includeGuides: false))

    let frontRect = CGRect(
      x: CGFloat(geometry.effectiveFrontLeft), y: 0,
      width: CGFloat(geometry.frontWidth), height: CGFloat(image.height))
    let frontPixels = try pixels(in: frontRect, from: image)

    XCTAssertTrue(
      frontPixels.contains { $0.blue > 180 && $0.red < 80 && $0.green < 80 },
      "Front text should use the configured title color.")
    // The subtitle used to have its own accent color (#eec448). Any pixel that
    // yellow on the front panel means a text element escaped the title color.
    XCTAssertFalse(
      frontPixels.contains { $0.red > 150 && $0.green > 120 && $0.blue < 120 },
      "Subtitle must share the title color, not a separate accent color.")
  }

  func testRendererUsesBodyColorForAllBackAndSpineText() throws {
    var data = CoverData()
    data.bindingType = .pb
    data.trimSize = .sixX9
    data.pageCount = 200
    data.title = "TITLE"
    data.authorName = "AUTHOR"
    data.spineColor = "#000000"
    data.quote = "QUOTE"
    data.quoteAttribution = "AUTHOR"
    data.authorBio = "BIO"
    data.colorTitle = "#0000ff"
    data.colorBody = "#ff0000"

    let geometry = try computeGeometry(from: data)
    let image = try XCTUnwrap(
      CoverRenderer(data: data, geometry: geometry).renderFullCover(includeGuides: false))

    let backRect = CGRect(
      x: 0, y: 0, width: CGFloat(geometry.spineLeft), height: CGFloat(image.height))
    let backPixels = try pixels(in: backRect, from: image)
    XCTAssertTrue(
      backPixels.contains { $0.red > 180 && $0.green < 80 && $0.blue < 80 },
      "Back-cover text should use the body color.")

    let spineRect = CGRect(
      x: CGFloat(geometry.spineLeft), y: 0,
      width: CGFloat(geometry.spineRight - geometry.spineLeft), height: CGFloat(image.height))
    let spinePixels = try pixels(in: spineRect, from: image)
    XCTAssertTrue(
      spinePixels.contains { $0.red > 180 && $0.green < 80 && $0.blue < 80 },
      "Spine text should use the body color.")
    XCTAssertFalse(
      spinePixels.contains { $0.blue > 180 && $0.red < 80 && $0.green < 80 },
      "Spine text must not use the front title color.")
  }

  func testRendererUsesPerBoxTitleColor() throws {
    var data = CoverData()
    data.bindingType = .pb
    data.trimSize = .sixX9
    data.pageCount = 200
    data.frontText = true
    data.title = "TEST"
    data.colorTitle = "#0000ff"
    data.frontTitleColor = "#ff0000"

    let geometry = try computeGeometry(from: data)
    let image = try XCTUnwrap(
      CoverRenderer(data: data, geometry: geometry).renderFullCover(includeGuides: false))

    let frontRect = CGRect(
      x: CGFloat(geometry.effectiveFrontLeft), y: 0,
      width: CGFloat(geometry.frontWidth), height: CGFloat(image.height))
    let frontPixels = try pixels(in: frontRect, from: image)

    XCTAssertTrue(
      frontPixels.contains { $0.red > 180 && $0.green < 80 && $0.blue < 80 },
      "The title must use its own color when it has one.")
    XCTAssertFalse(
      frontPixels.contains { $0.blue > 180 && $0.red < 80 && $0.green < 80 },
      "The title must not fall back to the shared color once it has its own.")
  }

  func testRendererUsesPerBoxBlurbFont() throws {
    func render(_ font: String) throws -> Data {
      var data = CoverData()
      data.bindingType = .pb
      data.trimSize = .sixX9
      data.pageCount = 200
      data.blurb = "BLURB TEXT"
      data.blurbFont = font

      let geometry = try computeGeometry(from: data)
      let image = try XCTUnwrap(
        CoverRenderer(data: data, geometry: geometry).renderFullCover(includeGuides: false))
      return try XCTUnwrap(image.dataProvider?.data) as Data
    }

    XCTAssertNotEqual(
      try render("Times-Roman"), try render("Arial"),
      "The blurb must draw with its own face, not a hardcoded one.")
  }

  func testRendererUsesAttributionFontSize() throws {
    func render(_ size: Double) throws -> Data {
      var data = CoverData()
      data.bindingType = .pb
      data.trimSize = .sixX9
      data.pageCount = 200
      data.quote = "A QUOTE"
      data.quoteAttribution = "AN ATTRIBUTION"
      data.quoteAttributionFontSizePoints = size

      let geometry = try computeGeometry(from: data)
      let image = try XCTUnwrap(
        CoverRenderer(data: data, geometry: geometry).renderFullCover(includeGuides: false))
      return try XCTUnwrap(image.dataProvider?.data) as Data
    }

    XCTAssertNotEqual(
      try render(30), try render(16),
      "The attribution must draw at its own size, not a hardcoded one.")
  }

  func testRendererFrontCropUsesFullFrontPanel() throws {
    var data = CoverData()
    data.bindingType = .hc
    data.trimSize = .sixX9
    data.templateFullCoverWidth = 13.996
    data.templateFullCoverHeight = 10.417
    data.templateFrontCoverWidth = 6.197
    data.templateFrontCoverHeight = 9.236
    data.templateSpineWidth = 0.421
    data.templateHingeWidth = 0.394
    data.templateWrapWidth = 0.591

    let geometry = try computeGeometry(from: data)
    let renderer = CoverRenderer(data: data, geometry: geometry)
    guard let crop = renderer.renderFrontCrop() else {
      XCTFail("Expected front crop image")
      return
    }

    XCTAssertEqual(crop.width, geometry.totalWidth - geometry.spineRight)
    XCTAssertEqual(crop.height, geometry.frontHeight)
  }

  private func makeCoverFile(contents: String) throws -> URL {
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("CoverStudioTests-\(UUID().uuidString)", isDirectory: true)
    temporaryRoots.append(root)

    let coverDirectory = root.appendingPathComponent("cover", isDirectory: true)
    try FileManager.default.createDirectory(at: coverDirectory, withIntermediateDirectories: true)
    let coverURL = coverDirectory.appendingPathComponent("cover.md")
    try contents.write(to: coverURL, atomically: true, encoding: .utf8)
    return coverURL
  }

  private func savedFrontmatterMap(from url: URL) throws -> [String: Any] {
    let saved = try String(contentsOf: url, encoding: .utf8)
    let bodyStart = saved.index(saved.startIndex, offsetBy: 4)
    guard saved.hasPrefix("---\n"),
      let closingRange = saved[bodyStart...].range(of: "\n---"),
      let map = try Yams.load(yaml: String(saved[bodyStart..<closingRange.lowerBound]))
        as? [String: Any]
    else {
      XCTFail("Saved Markdown frontmatter could not be parsed")
      return [:]
    }
    return map
  }

  private func numericValue(_ map: [String: Any], _ key: String) throws -> Double {
    if let value = map[key] as? Double { return value }
    if let value = map[key] as? Int { return Double(value) }
    if let value = map[key] as? String, let number = Double(value) { return number }
    XCTFail("Missing numeric value for \(key)")
    return .nan
  }

  private struct Pixel {
    let red: UInt8
    let green: UInt8
    let blue: UInt8
  }

  private func pixels(in rect: CGRect, from image: CGImage) throws -> [Pixel] {
    guard let cropped = image.cropping(to: rect.integral) else {
      XCTFail("Could not crop rendered image")
      return []
    }

    let width = cropped.width
    let height = cropped.height
    var bytes = [UInt8](repeating: 0, count: width * height * 4)
    guard
      let context = CGContext(
        data: &bytes,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
          | CGBitmapInfo.byteOrder32Big.rawValue
      )
    else {
      XCTFail("Could not allocate bitmap context")
      return []
    }

    context.draw(cropped, in: CGRect(x: 0, y: 0, width: width, height: height))
    return stride(from: 0, to: bytes.count, by: 4).map { offset in
      Pixel(red: bytes[offset], green: bytes[offset + 1], blue: bytes[offset + 2])
    }
  }
}
