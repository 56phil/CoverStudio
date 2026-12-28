import CoreGraphics
import Foundation
import XCTest

@testable import CoverStudio

/// Tests for the headless command-line interface.
///
/// The CLI shares its rendering path with the GUI, so the value here is not
/// re-testing the renderer. It is pinning the contract a script depends on:
/// which argument forms are accepted, which exit code comes back, and whether
/// a bad option is rejected rather than quietly ignored.
final class CLITests: XCTestCase {
    private var temporaryDirectory: URL?

    override func setUpWithError() throws {
        temporaryDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("CLITests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: temporaryDirectory!, withIntermediateDirectories: true)
        try super.setUpWithError()
    }

    override func tearDownWithError() throws {
        if let dir = temporaryDirectory {
            try? FileManager.default.removeItem(at: dir)
        }
        try super.tearDownWithError()
    }

    // MARK: - Dispatch

    func testNoArgumentsHandsControlToTheGui() {
        XCTAssertNil(
            CLI.main(arguments: []),
            "No arguments must fall through to the GUI, not print usage")
    }

    func testMacOSLaunchFlagHandsControlToTheGui() {
        // macOS passes -psn_... when a bundle is opened from Finder. Treating it
        // as an unknown command would make the app unlaunchable from the Finder.
        XCTAssertNil(CLI.main(arguments: ["-psn_0_123456"]))
    }

    func testVersionAndHelpSucceed() {
        XCTAssertEqual(CLI.main(arguments: ["version"]), CLIExit.ok)
        XCTAssertEqual(CLI.main(arguments: ["--version"]), 0)
        XCTAssertEqual(CLI.main(arguments: ["help"]), CLIExit.ok)
    }

    /// `--version` and the app bundle disagreeing is not hypothetical: the bundle
    /// reached 0.1.13 while the CLI still printed a hardcoded 0.1.0, because a
    /// second copy of the number lived in a plist nothing read and a third defaulted
    /// inside package-release.sh. This runs the real reader, scripts/version.sh,
    /// which build-app.sh and package-release.sh both call, and asserts it agrees
    /// with the constant the binary prints. Renaming or requoting that declaration
    /// fails here instead of silently stamping a wrong version into the bundle.
    func testTheVersionReaderAgreesWithTheBinary() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // CoverStudioTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // repo root

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [root.appendingPathComponent("scripts/version.sh").path]
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        let output = String(
            decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self
        )
        .trimmingCharacters(in: .whitespacesAndNewlines)
        process.waitUntilExit()

        XCTAssertEqual(
            process.terminationStatus, 0,
            "version.sh must find the declaration in CLI.swift")
        XCTAssertEqual(
            output, coverStudioVersion,
            "the version stamped into the bundle must be the one --version prints")
        XCTAssertEqual(
            output.split(separator: ".").count, 3,
            "CFBundleShortVersionString wants three dot-separated numbers")

        // The build scripts must delegate rather than carry their own copy, which is
        // what let the numbers diverge in the first place.
        for script in ["build-app.sh", "scripts/package-release.sh"] {
            let text = try String(contentsOf: root.appendingPathComponent(script), encoding: .utf8)
            XCTAssertTrue(
                text.contains("version.sh"),
                "\(script) should get the version from scripts/version.sh, not a literal of its own"
            )
            XCTAssertFalse(
                text.contains("VERSION:-0."),
                "\(script) still has a hardcoded version default")
            XCTAssertFalse(
                text.contains("VERSION:-\"0."),
                "\(script) still has a hardcoded version default")
        }
    }

    func testUnknownCommandIsAUsageError() {
        XCTAssertEqual(CLI.main(arguments: ["frobnicate"]), CLIExit.usage)
    }

    // MARK: - Argument parser

    func testFlagsAndValuesAreSeparated() {
        let parsed = Parsed(["--out-pdf", "/tmp/a.pdf", "--json", "--cover", "/tmp/c.md"])
        XCTAssertEqual(parsed?.value("out-pdf"), "/tmp/a.pdf")
        XCTAssertEqual(parsed?.value("cover"), "/tmp/c.md")
        XCTAssertEqual(parsed?.flag("json"), true)
        XCTAssertEqual(parsed?.flag("strict"), false)
    }

    func testBooleanFlagsDoNotConsumeTheNextArgument() {
        // A flag followed by a positional must leave the positional intact;
        // otherwise `--json /path/to/book` would swallow the cover path.
        let parsed = Parsed(["--json", "/tmp/book"])
        XCTAssertEqual(parsed?.flag("json"), true)
        XCTAssertEqual(parsed?.coverArgument, "/tmp/book")
    }

    func testPositionalIsUsedWhenNoCoverFlagIsGiven() {
        let parsed = Parsed(["/tmp/book", "--out-png", "/tmp/a.png"])
        XCTAssertEqual(parsed?.coverArgument, "/tmp/book")
    }

    func testCoverFlagWinsOverPositional() {
        let parsed = Parsed(["/tmp/positional", "--cover", "/tmp/explicit"])
        XCTAssertEqual(parsed?.coverArgument, "/tmp/explicit")
    }

    func testValueOptionWithoutAValueIsReported() {
        let parsed = Parsed(["--out-pdf"])
        XCTAssertNotNil(parsed?.problem, "A value option with no value must be an error")
    }

    func testLastRepeatedOptionWins() {
        let parsed = Parsed(["--out-pdf", "/tmp/first.pdf", "--out-pdf", "/tmp/second.pdf"])
        XCTAssertEqual(parsed?.value("out-pdf"), "/tmp/second.pdf")
    }

    func testDanglingValueOptionIsReportedWithoutConsumingTheNextOption() {
        // `--out-png --json` used to write a file literally named `--json`.
        let parsed = Parsed(["--out-png", "--json"], allowed: ["out-png", "json"])
        XCTAssertNotNil(parsed?.problem)
        XCTAssertEqual(parsed?.flag("json"), true)
    }

    func testAnUndeclaredOptionIsReported() {
        let parsed = Parsed(["--stiry"], allowed: ["strict"])
        XCTAssertEqual(parsed?.problem, "Unknown option --stiry.")
    }

    // MARK: - Option validation

    func testInvalidNumericOptionsAreRejected() throws {
        let project = try makeProject()

        // A silently-ignored --dpi would write a file at the wrong resolution
        // while reporting success. Each of these must be a usage error.
        for arguments in [
            ["--dpi", "abc"], ["--dpi", "0"], ["--dpi", "-300"],
            ["--front-quality", "abc"], ["--front-quality", "5"], ["--front-quality", "0"],
            ["--front-format", "tiff"], ["--bind", "zz"],
        ] {
            XCTAssertEqual(
                CLI.main(
                    arguments: ["render", project.path] + arguments + [
                        "--out-png", "/tmp/none.png",
                    ]),
                CLIExit.usage,
                "render \(arguments.joined(separator: " ")) must be rejected")
        }
    }

    func testRenderWithoutAnOutputTargetIsAUsageError() throws {
        let project = try makeProject()
        XCTAssertEqual(CLI.main(arguments: ["render", project.path]), CLIExit.usage)
    }

    func testMissingCoverIsAFailureNotAUsageError() {
        XCTAssertEqual(
            CLI.main(arguments: ["inspect", "/tmp/definitely-not-a-cover-\(UUID().uuidString)"]),
            CLIExit.failure)
    }

    func testProjectDirectoryWithoutCoverFileIsAFailure() throws {
        let empty = temporaryDirectory!.appendingPathComponent("empty-project", isDirectory: true)
        try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)
        XCTAssertEqual(CLI.main(arguments: ["inspect", empty.path]), CLIExit.failure)
    }

    func testTheCoverFolderItselfIsAccepted() throws {
        // `book/cover` holds cover.md; refusing it sent the user hunting for the
        // book root for no reason.
        let project = try makeProject()
        let coverFolder = project.appendingPathComponent("cover", isDirectory: true)
        XCTAssertEqual(CLI.main(arguments: ["validate", coverFolder.path]), CLIExit.ok)
    }

    func testAnUnknownOptionIsAUsageError() throws {
        // A misspelled option used to be parsed as a value and ignored, so the run
        // succeeded while doing something other than what was asked.
        let project = try makeProject()
        XCTAssertEqual(
            CLI.main(arguments: ["validate", project.path, "--stiry"]), CLIExit.usage)
    }

    func testDanglingValueOptionDoesNotSwallowTheNextFlag() throws {
        let project = try makeProject()
        let result = capturingStdout {
            CLI.main(arguments: ["render", project.path, "--out-png", "--json"])
        }

        XCTAssertEqual(result.code, CLIExit.usage)
        XCTAssertTrue(result.output.isEmpty, "A usage error must not emit JSON")
    }

    func testRenderFailureWithJSONStaysJSON() throws {
        // A script that asked for --json must get JSON back even when the cover is
        // rejected, or its parser dies exactly when it matters.
        let project = try makeProject(frontCoverImage: "cover/assets/missing.png")
        let output = temporaryDirectory!.appendingPathComponent("never.png")

        let result = capturingStdout {
            CLI.main(arguments: ["render", project.path, "--out-png", output.path, "--json"])
        }

        XCTAssertEqual(result.code, CLIExit.invalidCover)
        let payload = try XCTUnwrap(
            try JSONSerialization.jsonObject(with: Data(result.output.utf8)) as? [String: Any],
            "Expected a JSON document on stdout, got: \(result.output)")
        XCTAssertEqual(payload["ok"] as? Bool, false)
        XCTAssertFalse((payload["issues"] as? [Any] ?? []).isEmpty)
    }

    func testStrictValidateJSONMatchesItsExitCode() throws {
        // A warning-only cover fails --strict; the payload must say so too, or a
        // script gating on `ok` and one gating on the exit code disagree.
        let project = try makeProject(blurb: "")
        let result = capturingStdout {
            CLI.main(arguments: ["validate", project.path, "--strict", "--json"])
        }

        XCTAssertEqual(result.code, CLIExit.invalidCover)
        let payload = try XCTUnwrap(
            try JSONSerialization.jsonObject(with: Data(result.output.utf8)) as? [String: Any])
        XCTAssertEqual(payload["ok"] as? Bool, false)
    }

    func testHelpAfterASubcommandPrintsUsage() {
        let result = capturingStdout { CLI.main(arguments: ["render", "--help"]) }

        XCTAssertEqual(result.code, CLIExit.ok)
        XCTAssertTrue(result.output.contains("Exit codes"))
    }

    // MARK: - Render

    func testRenderWritesAPDFAtTheComputedPhysicalSize() throws {
        let project = try makeProject()
        let output = temporaryDirectory!.appendingPathComponent("out/cover.pdf")

        XCTAssertEqual(
            CLI.main(arguments: ["render", project.path, "--out-pdf", output.path]),
            CLIExit.ok)
        XCTAssertTrue(FileManager.default.fileExists(atPath: output.path))

        let geometry = try computeGeometry(
            from: ProjectManager.load(
                from: try ProjectManager.resolveCoverFile(in: project)))
        let pageSize = try pdfPageSize(at: output)
        XCTAssertEqual(pageSize.width, geometry.totalWidthInches * 72, accuracy: 0.5)
        XCTAssertEqual(pageSize.height, geometry.totalHeightInches * 72, accuracy: 0.5)
    }

    func testRenderWritesAFrontCropNarrowerThanTheFullCover() throws {
        let project = try makeProject()
        let full = temporaryDirectory!.appendingPathComponent("full.png")
        let front = temporaryDirectory!.appendingPathComponent("front.jpg")

        XCTAssertEqual(
            CLI.main(arguments: [
                "render", project.path, "--out-png", full.path, "--out-front", front.path,
            ]),
            CLIExit.ok)

        let fullSize = try pixelSize(at: full)
        let frontSize = try pixelSize(at: front)
        XCTAssertLessThan(
            frontSize.width, fullSize.width,
            "The front crop must be narrower than the wraparound cover")

        // The crop is the trim-sized panel, not the bleed-inclusive wrap, so its
        // height is the trim height rather than the full cover height.
        let geometry = try computeGeometry(
            from: ProjectManager.load(
                from: try ProjectManager.resolveCoverFile(in: project)))
        XCTAssertEqual(frontSize.height, Int((geometry.frontHeightInches * 300).rounded()))
    }

    /// Every ebook cover in the corpus is the same frame, so a shelf does not
    /// mix shapes. The command that matters to a build script is this one, and
    /// the number that matters is exact.
    func testRenderWritesAnEbookCoverAtTheCorpusSize() throws {
        let project = try makeProject()
        let kindle = temporaryDirectory!.appendingPathComponent("kindle.jpg")

        XCTAssertEqual(
            CLI.main(arguments: ["render", project.path, "--out-kindle", kindle.path]),
            CLIExit.ok)

        let size = try pixelSize(at: kindle)
        XCTAssertEqual(size.width, 1600)
        XCTAssertEqual(size.height, 2400)
    }

    /// A 5 × 8 front panel is 0.625 wide against the frame's 0.667, so the panel
    /// cannot fill 3:2 without being stretched or cropped. It is padded instead,
    /// with the spine colour the design already prints beside the front — the
    /// corner of the export is that colour, not artwork.
    func testEbookCoverPadsANarrowPanelWithTheSpineColour() throws {
        let project = try makeProject(trim: "fiveX8")
        let kindle = temporaryDirectory!.appendingPathComponent("kindle.jpg")

        XCTAssertEqual(
            CLI.main(arguments: ["render", project.path, "--out-kindle", kindle.path]),
            CLIExit.ok)

        let corner = try pixelColor(at: kindle, x: 3, y: 3)
        assertColor(corner, isNear: (0x12, 0x2b, 0x22), "spine colour")
    }

    /// The export names are a contract with the book builds, which look in
    /// `cover/` for a named file: the ebook cover has to sit beside the wraps,
    /// not carry a suffix one of them does not.
    func testExportNamingPutsKindleInTheBindingPrefixSlot() {
        XCTAssertEqual(ExportNaming.ebook(base: "cover"), "kindle-cover.jpg")
        XCTAssertEqual(ExportNaming.ebook(base: "unstuck"), "kindle-unstuck.jpg")
    }

    func testRenderHonorsDPIInTheOutputMetadata() throws {
        let project = try makeProject()
        let output = temporaryDirectory!.appendingPathComponent("dpi.png")

        XCTAssertEqual(
            CLI.main(arguments: ["render", project.path, "--out-png", output.path, "--dpi", "150"]),
            CLIExit.ok)

        let source = try XCTUnwrap(CGImageSourceCreateWithURL(output as CFURL, nil))
        let properties = try XCTUnwrap(
            CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        XCTAssertEqual(properties[kCGImagePropertyDPIWidth] as? Int, 150)
    }

    func testReadOnlyCommandsDoNotRewriteAnOlderSchemaFile() throws {
        // Loading used to migrate a v1 file in place, so validate, inspect, and
        // render each rewrote cover.md -- re-sorting its keys and materializing
        // every default -- although the tool promises it never saves the project.
        let project = try makeProject(schemaVersion: 1)
        let coverFile = try ProjectManager.resolveCoverFile(in: project)
        let before = try Data(contentsOf: coverFile)
        let output = temporaryDirectory!.appendingPathComponent("older.png")

        XCTAssertEqual(CLI.main(arguments: ["validate", project.path]), CLIExit.ok)
        XCTAssertEqual(CLI.main(arguments: ["inspect", project.path]), CLIExit.ok)
        XCTAssertEqual(
            CLI.main(arguments: ["render", project.path, "--out-png", output.path]),
            CLIExit.ok)

        XCTAssertEqual(
            try Data(contentsOf: coverFile), before,
            "A read-only command must not rewrite an older-schema cover.md")
    }

    func testBindingARunToHardcoverFillsTheTemplate() throws {
        // A paperback project has no hardcover template. Binding the run to hc used
        // to fail with "hardcover missing template", although the editor shows KDP's
        // estimates for those fields.
        let project = try makeProject()
        let output = temporaryDirectory!.appendingPathComponent("hc.png")

        XCTAssertEqual(CLI.main(arguments: ["inspect", project.path, "--bind", "hc"]), CLIExit.ok)
        XCTAssertEqual(
            CLI.main(arguments: [
                "render", project.path, "--bind", "hc", "--out-png", output.path,
            ]),
            CLIExit.ok)
        XCTAssertTrue(FileManager.default.fileExists(atPath: output.path))
    }

    func testValidateCanCheckTheOtherBinding() throws {
        // Groundwood is offered for a paperback and not for a hardcover, so the same
        // file passes as pb and fails as hc.
        let project = try makeProject(paper: "groundwood")

        XCTAssertEqual(CLI.main(arguments: ["validate", project.path]), CLIExit.ok)
        XCTAssertEqual(
            CLI.main(arguments: ["validate", project.path, "--bind", "hc"]),
            CLIExit.invalidCover)
    }

    func testPagesFromReadsTheInteriorPDF() throws {
        // The spine is computed from the page count, so a script should be able to take
        // it from the typeset interior rather than transcribing it.
        let project = try makeProject()
        let pdf = temporaryDirectory!.appendingPathComponent("interior.pdf")
        try writePDF(pages: 30, to: pdf)

        let result = capturingStdout {
            CLI.main(arguments: ["inspect", project.path, "--pages-from", pdf.path])
        }

        XCTAssertEqual(result.code, CLIExit.ok)
        XCTAssertTrue(result.output.contains("pages: 30"), result.output)
    }

    func testAnUnreadablePagesFileIsAFailure() throws {
        let project = try makeProject()
        XCTAssertEqual(
            CLI.main(arguments: [
                "inspect", project.path, "--pages-from",
                "/tmp/missing-\(UUID().uuidString).pdf",
            ]),
            CLIExit.failure)
    }

    func testRecomputeTemplateFollowsTheNewPageCount() throws {
        // The fixture carries a template spine cut for 173 pages; measuring a 300-page
        // interior should leave it alone until the run says to re-cut it.
        let project = try makeProject(extra: "template_spine_width: 0.5786")
        let pdf = temporaryDirectory!.appendingPathComponent("interior.pdf")
        try writePDF(pages: 300, to: pdf)

        let stale = capturingStdout {
            CLI.main(arguments: ["inspect", project.path, "--bind", "hc", "--pages-from", pdf.path])
        }
        XCTAssertEqual(stale.code, CLIExit.ok)
        XCTAssertTrue(stale.output.contains("spine_inches: 0.5786"), stale.output)

        let fresh = capturingStdout {
            CLI.main(arguments: [
                "inspect", project.path, "--bind", "hc", "--pages-from", pdf.path,
                "--recompute-template",
            ])
        }
        XCTAssertEqual(fresh.code, CLIExit.ok)
        XCTAssertTrue(fresh.output.contains("spine_inches: 0.8646"), fresh.output)
    }

    func testRenderDoesNotModifyTheProjectFile() throws {
        // The CLI must be safe to run in CI and from a hook: it may not rewrite
        // the author's cover.md as a side effect of rendering.
        let project = try makeProject()
        let coverFile = try ProjectManager.resolveCoverFile(in: project)
        let before = try Data(contentsOf: coverFile)

        XCTAssertEqual(
            CLI.main(arguments: [
                "render", project.path, "--out-png",
                temporaryDirectory!.appendingPathComponent("a.png").path,
            ]),
            CLIExit.ok)

        XCTAssertEqual(try Data(contentsOf: coverFile), before)
    }

    func testRenderRefusesACoverWithValidationErrors() throws {
        let project = try makeProject(frontCoverImage: "cover/assets/missing.png")
        let output = temporaryDirectory!.appendingPathComponent("never.png")

        XCTAssertEqual(
            CLI.main(arguments: ["render", project.path, "--out-png", output.path]),
            CLIExit.invalidCover)
        XCTAssertFalse(
            FileManager.default.fileExists(atPath: output.path),
            "A cover with validation errors must not produce output unless --force is passed")
    }

    func testForceRendersDespiteValidationErrors() throws {
        let project = try makeProject(frontCoverImage: "cover/assets/missing.png")
        let output = temporaryDirectory!.appendingPathComponent("forced.png")

        XCTAssertEqual(
            CLI.main(arguments: ["render", project.path, "--out-png", output.path, "--force"]),
            CLIExit.ok)
        XCTAssertTrue(FileManager.default.fileExists(atPath: output.path))
    }

    // MARK: - Validate

    func testValidateReportsOKForAHealthyCover() throws {
        let project = try makeProject()
        XCTAssertEqual(CLI.main(arguments: ["validate", project.path]), CLIExit.ok)
    }

    func testValidateFailsOnAMissingFrontImage() throws {
        let project = try makeProject(frontCoverImage: "cover/assets/absent.png")
        XCTAssertEqual(CLI.main(arguments: ["validate", project.path]), CLIExit.invalidCover)
    }

    // MARK: - Back-cover font sizes

    func testUnsetFontSizesAreTheDefaults() {
        // 0 means "unset". The defaults must be the sizes the renderer used
        // before the size was configurable, so an older cover.md is unaffected.
        let data = CoverData()
        XCTAssertEqual(
            data.resolvedBlurbFontSizePoints(),
            CoverLayoutDefaults.backBlurbFontSizePoints)
        XCTAssertEqual(
            data.resolvedQuoteFontSizePoints(),
            CoverLayoutDefaults.backQuoteFontSizePoints)
        XCTAssertEqual(
            data.resolvedAuthorBioFontSizePoints(),
            CoverLayoutDefaults.backAuthorBioFontSizePoints)
    }

    func testDefaultsRemainTheHistoricalRenderedSizes() {
        // The literals are the contract, not the constants. The renderer
        // hardcoded 43/38/32 before the size was configurable, so these defaults
        // are what makes an unset cover.md render byte-identically to before.
        // Comparing a constant to itself would pass whatever the value became;
        // this fails the moment someone changes it and silently moves every
        // existing cover.
        XCTAssertEqual(CoverLayoutDefaults.backBlurbFontSizePoints, 43)
        XCTAssertEqual(CoverLayoutDefaults.backQuoteFontSizePoints, 38)
        XCTAssertEqual(CoverLayoutDefaults.backAuthorBioFontSizePoints, 32)
    }

    func testFontSizeIsResolvedPerBinding() {
        var data = CoverData()
        data.bindingType = .pb
        data.blurbFontSizePoints = 40
        data.hcBlurbFontSizePoints = 60
        XCTAssertEqual(data.resolvedBlurbFontSizePoints(), 40)

        data.bindingType = .hc
        XCTAssertEqual(data.resolvedBlurbFontSizePoints(), 60)

        // An unset hardcover size falls back to the default rather than to the
        // paperback's value: the two bindings are independent.
        data.hcBlurbFontSizePoints = 0
        XCTAssertEqual(
            data.resolvedBlurbFontSizePoints(),
            CoverLayoutDefaults.backBlurbFontSizePoints)
    }

    func testFontSizesSurviveARoundTripThroughMarkdown() throws {
        let project = try makeProject()
        let coverFile = try ProjectManager.resolveCoverFile(in: project)

        var data = try ProjectManager.load(from: coverFile)
        data.blurbFontSizePoints = 51
        data.hcQuoteFontSizePoints = 33
        data.authorBioFontSizePoints = 27
        try ProjectManager.save(data, to: coverFile)

        let reloaded = try ProjectManager.load(from: coverFile)
        XCTAssertEqual(reloaded.blurbFontSizePoints, 51)
        XCTAssertEqual(reloaded.hcQuoteFontSizePoints, 33)
        XCTAssertEqual(reloaded.authorBioFontSizePoints, 27)
    }

    func testChangingTheBlurbSizeChangesTheRenderedCover() throws {
        let project = try makeProject(blurb: longBlurb)
        let coverFile = try ProjectManager.resolveCoverFile(in: project)

        let before = temporaryDirectory!.appendingPathComponent("before.png")
        XCTAssertEqual(
            CLI.main(arguments: ["render", project.path, "--out-png", before.path]), CLIExit.ok)

        var data = try ProjectManager.load(from: coverFile)
        data.blurbFontSizePoints = 70
        try ProjectManager.save(data, to: coverFile)

        let after = temporaryDirectory!.appendingPathComponent("after.png")
        XCTAssertEqual(
            CLI.main(arguments: ["render", project.path, "--out-png", after.path]), CLIExit.ok)

        XCTAssertNotEqual(
            try Data(contentsOf: before), try Data(contentsOf: after),
            "Raising the blurb font size must change the rendered cover")
    }

    func testOversizedBlurbIsReportedAsClipped() throws {
        // The back-cover blocks stop at a computed height and draw silently, so
        // too-long copy is cut rather than reported. With the size now a control,
        // turning it up must not truncate the copy invisibly.
        let project = try makeProject(blurb: longBlurb)
        let coverFile = try ProjectManager.resolveCoverFile(in: project)

        var data = try ProjectManager.load(from: coverFile)
        data.blurbFontSizePoints = 120
        try ProjectManager.save(data, to: coverFile)

        let geometry = try computeGeometry(from: try ProjectManager.load(from: coverFile))
        let renderer = CoverRenderer(
            data: try ProjectManager.load(from: coverFile), geometry: geometry, sourceURL: coverFile
        )
        _ = renderer.renderFullCover(includeGuides: false)

        XCTAssertTrue(renderer.diagnostics.hasClipping, "An oversized blurb must be reported")
        XCTAssertEqual(renderer.diagnostics.clippedText.first?.block, "blurb")
        XCTAssertGreaterThan(renderer.diagnostics.clippedText.first?.overflowPx ?? 0, 0)
    }

    func testDefaultSizedBlurbIsNotReportedAsClipped() throws {
        // The counterpart guard: the check must not fire on copy that fits, or
        // the warning becomes noise the author learns to ignore.
        let project = try makeProject(blurb: longBlurb)
        let coverFile = try ProjectManager.resolveCoverFile(in: project)
        let data = try ProjectManager.load(from: coverFile)
        let geometry = try computeGeometry(from: data)

        let renderer = CoverRenderer(data: data, geometry: geometry, sourceURL: coverFile)
        _ = renderer.renderFullCover(includeGuides: false)

        XCTAssertFalse(renderer.diagnostics.hasClipping)
        XCTAssertTrue(renderer.diagnostics.clippedText.isEmpty)
    }

    func testNegativeFontSizeIsAValidationError() {
        var data = CoverData()
        data.blurbFontSizePoints = -10
        let errors = Validation.validate(data).filter { $0.severity == .error }
        XCTAssertTrue(
            errors.contains { $0.field == "blurb_font_size_points" },
            "A negative font size must be a validation error")
    }

    // MARK: - Fixtures

    /// Longer than the default-size blurb area holds at a large font size, but
    /// comfortably inside it at the default size.
    private let longBlurb = """
        This is a deliberately long back-cover description used to exercise the \
        font-size controls. It runs to several sentences so that increasing the \
        size pushes the text past the height the back panel reserves for it, \
        which is the condition the clipping check exists to catch. At the default \
        size this copy fits, and the cover renders without any warning at all.
        """

    /// Build a minimal but valid project: a cover.md plus its front image.
    private func makeProject(
        frontCoverImage: String = "cover/assets/base.png",
        blurb: String = "A short blurb for the fixture.",
        trim: String = "fiveX8",
        schemaVersion: Int = 2,
        paper: String = "white",
        extra: String = ""
    ) throws -> URL {
        let root = temporaryDirectory!.appendingPathComponent(
            "book-\(UUID().uuidString)", isDirectory: true)
        let coverDirectory = root.appendingPathComponent("cover", isDirectory: true)
        let assets = coverDirectory.appendingPathComponent("assets", isDirectory: true)
        try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)

        try writePNG(to: assets.appendingPathComponent("base.png"), width: 1200, height: 1800)

        let frontmatter = """
            ---
            schema_version: \(schemaVersion)
            binding_type: pb
            interior_type: black_white
            paper_type: \(paper)
            trim_size: \(trim)
            pb_page_count: 173
            page_count: 173
            spine_color: '#122b22'
            front_cover_image: \(frontCoverImage)
            title: Test Title
            author_name: Test Author
            blurb: \(blurb)
            \(extra)
            ---

            """

        try frontmatter.write(
            to: coverDirectory.appendingPathComponent("cover.md"),
            atomically: true,
            encoding: .utf8)
        return root
    }

    private func writePNG(to url: URL, width: Int, height: Int) throws {
        let context = try XCTUnwrap(
            CGContext(
                data: nil, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 0.1, green: 0.2, blue: 0.3, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try XCTUnwrap(context.makeImage())
        try CoverExporter.exportPNG(image: image, to: url)
    }

    /// A PDF with the given number of (blank) pages, standing in for a typeset interior.
    private func writePDF(pages: Int, to url: URL) throws {
        var box = CGRect(x: 0, y: 0, width: 300, height: 400)
        let consumer = try XCTUnwrap(CGDataConsumer(url: url as CFURL))
        let context = try XCTUnwrap(CGContext(consumer: consumer, mediaBox: &box, nil))
        for _ in 0..<pages {
            context.beginPDFPage(nil)
            context.endPDFPage()
        }
        context.closePDF()
    }

    // MARK: - Readers

    /// Run a command with stdout captured. The CLI's contract with a script is what
    /// it prints, so these tests read the stream, not only the exit code.
    private func capturingStdout(_ body: () -> Int32?) -> (code: Int32?, output: String) {
        let pipe = Pipe()
        let saved = dup(STDOUT_FILENO)
        fflush(stdout)
        dup2(pipe.fileHandleForWriting.fileDescriptor, STDOUT_FILENO)
        let code = body()
        fflush(stdout)
        dup2(saved, STDOUT_FILENO)
        close(saved)
        pipe.fileHandleForWriting.closeFile()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return (code, String(decoding: data, as: UTF8.self))
    }

    private func pixelSize(at url: URL) throws -> (width: Int, height: Int) {
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        let properties = try XCTUnwrap(
            CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        return (
            try XCTUnwrap(properties[kCGImagePropertyPixelWidth] as? Int),
            try XCTUnwrap(properties[kCGImagePropertyPixelHeight] as? Int)
        )
    }

    /// Read one pixel's RGB. The source is a JPEG, so a channel can move a
    /// little under compression; callers compare with a tolerance.
    private func pixelColor(at url: URL, x: Int, y: Int) throws -> (Int, Int, Int) {
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        let width = image.width
        let height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        try pixels.withUnsafeMutableBytes { buffer in
            let context = try XCTUnwrap(
                CGContext(
                    data: buffer.baseAddress, width: width, height: height,
                    bitsPerComponent: 8, bytesPerRow: width * 4,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        let index = ((height - 1 - y) * width + x) * 4
        return (Int(pixels[index]), Int(pixels[index + 1]), Int(pixels[index + 2]))
    }

    private func assertColor(
        _ actual: (Int, Int, Int),
        isNear expected: (Int, Int, Int),
        _ what: String,
        tolerance: Int = 8,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let close =
            abs(actual.0 - expected.0) <= tolerance
            && abs(actual.1 - expected.1) <= tolerance
            && abs(actual.2 - expected.2) <= tolerance
        XCTAssertTrue(
            close, "expected \(what) \(expected), got \(actual)", file: file, line: line)
    }

    /// Read the MediaBox width/height in points from the PDF's first page.
    private func pdfPageSize(at url: URL) throws -> (width: Double, height: Double) {
        let text = String(decoding: try Data(contentsOf: url), as: UTF8.self)
        guard let range = text.range(of: "/MediaBox") else {
            throw XCTSkip("MediaBox not found in PDF header")
        }
        let tail = text[range.upperBound...].prefix(60)
        let numbers =
            tail
            .split(whereSeparator: { !"0123456789.-".contains($0) })
            .compactMap { Double($0) }
        guard numbers.count >= 4 else {
            throw XCTSkip("Could not parse MediaBox: \(tail)")
        }
        return (numbers[2] - numbers[0], numbers[3] - numbers[1])
    }
}
