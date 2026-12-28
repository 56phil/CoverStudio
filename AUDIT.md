# CoverStudio — Improvement Audit

Date: 2026-12-28
Scope: `Sources/CoverStudio` (8.2k lines Swift), `Tests/CoverStudioTests`, build scripts, repo hygiene.
Baseline at audit time: `swift build` succeeds; `swift test` runs **100 tests, 0 failures, 3.5 s**.

## Status

Findings **all fixed** in the current working tree.

- `ProjectManager.load` no longer writes. The silent v1→v2 migration is gone; the next
  explicit save stamps `schema_version`. `bindingOverride` / `yamlForcingBinding` were
  removed with it, since `--bind` now means only `data.bindingType = …`.
- Back-cover and spine geometry is stored per binding (`PerBinding`), decoded for both
  bindings, and routed through `bindingType` on read/write. The editor's picker can no
  longer rewrite the other binding's values, and a save while the paperback is shown no
  longer materializes hardcover keys.
- Single-line text is drawn through a flipped, top-down primitive, but every block keeps
  the corpus's bottom anchoring: callers subtract the line height, so existing covers
  render exactly where they were approved. The one change is a clamp — a title large
  enough to start above the trim line is pushed inside instead of being cut by the panel
  clip. (`#3`'s first attempt moved the whole block down a line box; testing on
  `AllMyBooks/fd` showed the subtitle landing on the redaction bars, so it was re-done
  this way. The `fd` render now matches its committed exports: same ink rows, mean pixel
  difference 0.16 from antialiasing.)
- Hardcover template values are materialized from KDP's estimates the moment a document
  becomes hardcover (binding picker, document load, and the CLI's `--bind`/load paths),
  so a paperback project can switch to hardcover and render. Values already present from
  the printer's template are never overwritten.
- File ▸ Open and New resolve the focused window's actions (`DocumentActions` via
  `focusedSceneValue`), so they run the window's own load/reset: saved state, undo
  history, and the remembered cover path all reset. `New` also clears the remembered
  project, which used to make the next launch reopen the old file.
- The fitted front-image copy is refreshed only when its inputs change
  (`FrontImageFitter.Request`: source path, fit mode, panel size, base URL), debounced
  300 ms, and written off the main thread. The cache check reads the image header and
  the fit mode stamped in the PNG instead of decoding the panel, and a mode change now
  rewrites the copy instead of leaving stale pixels in place.
- The Front tab's thumbnail is decoded once per image, downsampled to 320 px through
  `CGImageSource` (`ImageThumbnail`), off the main thread, and keyed by path plus
  modification date (`FrontTab`), instead of re-reading the full-size art in `body`.
- CLI contract gaps: `render --json` emits JSON on a validation failure; `validate`'s
  `ok` matches its exit code under `--strict`; `validate`/`inspect` honor parse
  problems; each command rejects undeclared options; a value option no longer swallows
  the following `--flag`; `--help`/`--version` work after a subcommand; the `cover`
  folder itself is accepted as the cover argument.
- Model and validation hygiene: quoted YAML booleans are honored (`front_text: "false"`);
  `NSColor(hex:)` requires six digits and `hexString` rounds and clamps; `spine_color` is
  validated; `hc_front_*` falls back to the canonical front keys, and hc text/geometry is
  written only when it is a real override; unreachable "required value" checks removed;
  subtitle and negative scales are reported; the effective spine is cross-checked against
  the page count for both bindings. (The stale `pb_*`/`hc_*` spine-offset copies were
  already fixed with #2.)
- Rendering edge cases: the spine colour band extends toward the front in RTL; a text
  block with zero available height is reported as clipped; the author photo reserves its
  slot only when a photo actually draws.
- Fonts: `validate` reports a configured font that `NSFont(name:)` cannot resolve, since
  the renderer otherwise substitutes a system font without a word. Found on
  `AllMyBooks/fd`: `font_bold: EBGaramond12-AllSC` is a TeX name, so the author line and
  the spine rendered in Helvetica while the committed export had the Garamond.
- Export renders the wrap once. The GUI and the CLI cut the front crop and the ebook
  cover from a single 300 DPI render instead of painting it again per format; on `fd`
  a four-format run went from 0.76 s to 0.57 s, the GUI no longer blocks on three
  renders, and the files are identical (the PDF differs only in its embedded dates).
- Paper and interior: changing Interior or Binding clamps the paper to a combination
  KDP prints (`clampPaperTypeToAvailable`), and `validate` rejects a hand-edited one
  (Standard Color + Cream, hardcover + Groundwood) with a readable message instead of
  the renderer's `noSpineMultiplier` error.
- Spine copy is fitted to the space it has. The title and author are centred on their
  anchors, so each is now sized down until it clears the trim and the other line by
  0.125in; copy that cannot fit even at the minimum (12pt / 10pt) is reported through
  the same `clipped` channel as the back-cover blocks. `fd`'s spine is byte-identical.
- A failed render is visible: the preview keeps the last good cover but overlays a
  "Render error — this is the last cover that rendered" banner with the message. The
  error used to be set and then hidden, because the pane showed the image first.
- Keyboard shortcuts: each window's local monitor holds the coordinator weakly and is
  removed in `dismantleNSView`, and an event is handled only by the window that received
  it. The monitor used to keep the coordinator alive for the life of the process, so two
  open windows handled Cmd+G twice.
- Reload renders again: `resetID` changes now schedule a render, so regenerating
  `base.png` and pressing Reload refreshes the preview even when `cover.md` is unchanged.
- Trim mode: "Use Preset" now moves `trim_size`. Off seeds the custom fields with the
  current size; on snaps to the nearest preset for the binding. It used to hide every
  trim control and change nothing.
- Export runs off the main actor (`ExportRequest`), with the button disabled while it
  runs; the window no longer freezes for the length of a 300 DPI render and write.
- Accessibility: the preview zoom, scale sliders and their fields, the centre toggles,
  and both colour wells have labels.
- `FrontTab`'s seventeen hand-written binding routers collapsed into one
  `routed(_:_:)` helper, so a new binding cannot desynchronise half of them.
- RTL spine copy is rotated the other way, so it reads with the pages.
- The front crop's top-down mapping is documented and pinned by a test that the crop's
  first row is the trim line, not the bleed above it.
- The unused `pb_front_*_centered` coding keys are gone.
- Golden tolerances: the mean is the gate (a 0.08in shift scores 0.96); the
  large-difference fraction was loosened to 1.5%, the part a new macOS changes first.
- The source art is decoded once per render (`ImageSourceCache`); the spine-colour
  sample and the front art used to decode the same file twice.
- Infrastructure: `.github/workflows/ci.yml` builds and tests on `macos-14` with a
  `.build` cache, so the suite runs on every push and pull request. `RendererGoldenTests`
  renders a whole paperback and hardcover cover (guides on, every text block filled) and
  compares a 480 px downsample against committed goldens in `Tests/CoverStudioTests/Goldens`
  with AA-tolerant thresholds that still fail on a 0.08in layout shift; regenerate with
  `COVERSTUDIO_WRITE_GOLDENS=1`. `ExporterTests` now pins the PDF `MediaBox`, and the
  PNG/JPEG pixel size and DPI, at the exporter level.

Regression tests: `testReadOnlyCommandsDoNotRewriteAnOlderSchemaFile`,
`testBindingARunToHardcoverFillsTheTemplate`, `testTheCoverFolderItselfIsAccepted`,
`testAnUnknownOptionIsAUsageError`, `testDanglingValueOptionDoesNotSwallowTheNextFlag`,
`testRenderFailureWithJSONStaysJSON`, `testStrictValidateJSONMatchesItsExitCode`,
`testHelpAfterASubcommandPrintsUsage` (CLITests);
`testSwitchingBindingKeepsBothBindingsBackGeometry`,
`testSavingAPaperbackDoesNotMaterializeHardcoverGeometry`,
`testQuotedBooleansAreHonored`, `testHardcoverFrontOffsetsFollowCanonicalKeysWhenAbsent`,
`testSavingDoesNotMaterializeTheHardcoverCopies` (ProjectManagerTests);
`testSwitchingToHardcoverMaterializesTheTemplate`,
`testMaterializingTheTemplateKeepsPrinterValues`,
`testMaterializingDoesNothingForPaperback`, `testInteriorChangeClampsAnUnavailablePaper`,
`testClampingKeepsAnAvailablePaper`, `testHardcoverDoesNotOfferGroundwood` (GeometryTests);
`testMalformedSpineColorIsAnError`, `testAutoSpineColorIsAccepted`,
`testMalformedHexParsesToBlackInsteadOfASurpriseColor`,
`testHexStringRoundsRatherThanTruncates`, `testNegativeOrZeroSubtitleScaleIsReported`,
`testSpineWidthThatDisagreesWithThePageCountIsReported`,
`testMatchingSpineWidthIsNotReported`,
`testTemplateSpineThatDisagreesWithThePageCountIsReported`, `testMissingFontIsReported`,
`testInstalledFontIsNotReported`, `testUnsetFontsAreNotReported`,
`testPaperTheInteriorCannotUseIsAnError`, `testGroundwoodPaperIsAnErrorForHardcover`
(ValidationTests);
`testOversizedTitleIsClampedInsideTheTrim` (RendererTextTests);
`testSpineBandExtendsTowardTheFrontInBothDirections`,
`testBlockWithNoRoomIsReportedAsClipped`, `testMissingAuthorPhotoDoesNotShrinkTheBio`,
`testLongSpineTitleIsFittedBetweenTheAnchors`, `testSpineTitleThatCannotFitIsReported`
(RendererBackCoverTests);
`testPixelSizeComesFromTheImageHeader`, `testChangingTheFitModeRewritesTheFittedCopy`,
`testACurrentFittedCopyIsNotRewritten`, `testTheFitRequestIgnoresCopyAndTextOffsets`,
`testTheFitRequestChangesWithThePanel` (FrontImageFitterTests);
`testThumbnailIsDownsampledFromAFullSizeImage`, `testMissingFileHasNoThumbnail`
(ImageThumbnailTests);
`testPaperbackCoverMatchesItsGolden`, `testHardcoverCoverMatchesItsGolden`
(RendererGoldenTests);
`testExportPNGKeepsPixelSizeAndDPI`, `testExportJPGKeepsPixelSizeAndDPI`,
`testExportPDFPageBoxIsThePhysicalSize` (ExporterTests);
`testTearDownRemovesTheMonitor`, `testOnlyTheKeyWindowsEventsAreAccepted`
(KeyboardHandlerTests);
`testTurningOffThePresetSeedsCustomDimensions`, `testTurningThePresetBackOnSnapsToTheNearest`,
`testCustomDimensionsSnapToTheMatchingPreset`, `testHardcoversDoNotSnapToAPaperbackTrim`
(GeometryTests); `testFrontCropStartsAtTheTrimLine` (RendererBackCoverTests);
`testEveryFormatIsWrittenFromOneRender`, `testTheBindingPrefixCoversTheWrapExportsOnly`,
`testNoFormatsWritesNothing` (ExportRequestTests).
Suite after the fixes: **163 tests, 0 failures**. Verified against the built binary:
`validate` / `inspect` leave a `schema_version: 1` file byte-identical; the app launches
and stays up; `--json` failures parse with `ok:false`; unknown and dangling options exit
1; `--help` after `render` exits 0; `validate book/cover` exits 0. The golden test was
checked in both directions: a 0.08in title-inset change fails it, the real tree passes.
The CI workflow is YAML-validated and its two commands run green locally; the runner
itself cannot be exercised from here. The preview's error banner is compiled and the
app runs, but the transient state it shows (a good render followed by a failing one)
needs a human in the window to see.

## Test bed: `AllMyBooks/fd`

`/Users/prh/Developer/LaTeX/AllMyBooks/fd` is the reference project for rendering
checks. With the current tree: `validate` exits 0 and reports the three unresolvable
`EBGaramond12-*` font names as warnings; `inspect` prints the hardcover geometry
(14.1816 × 10.418 in, 0.6056 in spine, 4254 × 3125 px); `render` writes the cover whose
ink rows match `cover/hc-cover.png` exactly, mean pixel difference 0.16 (antialiasing),
and the Kindle cover puts *My Whole Story* back on the rule above the redaction bars.
A four-format render (`--out-pdf --out-png --out-front --out-kindle --no-fit`) takes
0.57 s and produces byte-identical images to the per-format renders. The spine fit
leaves `fd` alone: its cover re-renders to zero pixel difference.

## Remaining

**None.** Every finding in this document is fixed in the working tree. The two that
were explicitly deferred here — the inert "Use Preset" toggle and the blocking export —
are closed with `setUsesPresetTrim` and `ExportRequest`, and the rest (accessibility
labels, the duplicated `FrontTab` routers, RTL spine rotation, the crop mapping, the
dead `pb_front_*_centered` keys, the golden tolerances, the per-render image decode) are
in the status list above.

## Findings

The findings below are the audit record; each one is fixed as described in the status
above.

Findings are ordered by impact. Every one cites the code that causes it.

---

## Critical — the project file can be rewritten or corrupted

### 1. `validate` / `inspect` / `render` overwrite `cover.md`

`README.md:116-121` promises "It never saves `cover.md`". But `ProjectManager.load(from:)`
calls `migrateIfNeeded` (`Sources/CoverStudio/Services/ProjectManager.swift:25`, `:42-58`),
which `try?`-saves any file whose `schema_version < 2`.

Proven on a v1 fixture:

```
$ CoverStudio validate /tmp/cs-v1
ERROR  front_cover_image: Front cover image is required.
WARNING  blurb: Back-cover blurb is empty.
exit=2
FILE REWRITTEN BY validate
```

The rewrite is total: keys sorted, every default materialized (127 new lines), floats
emitted as `0e+0`, the fence replaced. On a git-tracked book project, a read-only command
produces a huge accidental diff. The `try?` also hides a failed write.

**Fix:** add a `migrate:` parameter (or a read-only entry point) that the three CLI
commands pass `false`; never swallow the write. Add a v1 fixture to
`testRenderDoesNotModifyTheProjectFile` — `Tests/CoverStudioTests/CLITests.swift` only
exercises v2.

### 2. Switching binding in the GUI destroys the other binding's back/spine geometry

Back-cover and spine offsets/widths are collapsed to a single value at decode time from
the file's `binding_type` (`Sources/CoverStudio/Models/CoverData.swift:690-784`),
`bindingType` is then freely mutable, and `Sources/CoverStudio/UI/SetupTab.swift:97` binds
the picker straight to `$data.bindingType`.

Proven with a temporary test:

```
file: pb offset 0.9 / hc offset 2.2
after data.bindingType = .hc → routed offset 0.9   // should be 2.2
after save+reload            → hc offset 0.9       // 2.2 destroyed
```

`encode` writes the routed value into the active binding's `hc_*` keys
(`CoverData.swift:926-982`). The load comment at `ProjectManager.swift:13-19` documents
this exact failure for `--bind`; the UI path bypasses that fix.

**Fix:** store both bindings the way `hcFront*` already does, decode/encode both, and
expose `resolved…()` accessors so `bindingType` is presentation state only. Interim guard:
reload (with an "unsaved changes" prompt) when the picker changes.

### 3. Front text is anchored at the bottom of its line box, not the documented top inset

`drawCenteredText` draws with `flipped: false` (`Sources/CoverStudio/Engine/Renderer.swift:565-581`)
while callers pass `cgYf(pillowTop)` (`:364`, `:388`, `:412`). CoreText fills upward from
that point, but the function returns `y + size.height`, which is what a top-anchored call
site expects.

Probe (same context setup, 120 pt font, anchor 100 px from the top): ink landed at rows
**0–63**, i.e. above the anchor and clipped by the image edge.

Consequence: the title sits higher than `frontTitleTopInches = 0.72` implies, and **grows
toward the trim edge** as `fitFontSize` enlarges it, where `ctx.clip(to: frontTextRect)`
silently cuts it.

**Fix:** subtract the line height in `drawCenteredText`, then re-tune
`CoverLayoutDefaults` — existing covers are laid out against today's behavior.

---

## Blocks real use

### 4. Switching an existing paperback to hardcover cannot render

`computeGeometry` requires all seven `template*` values
(`Sources/CoverStudio/Engine/Geometry.swift:135-144`), but `SetupTab.swift:167-215` only
*displays* `hcDefaults` via `??` and never stores them; nothing materializes them on
binding change. Validation then emits seven errors and the preview shows a render error,
while the sidebar still shows plausible numbers.

**Fix:** write `hcDefaults` into `data.template*` when the HC section appears or the
binding flips.

### 5. File ▸ Open / New bypass the document lifecycle

`Sources/CoverStudio/CoverStudioApp.swift:19-28` and `:33-50` set `document`/`fileURL`
directly. `ContentView.loadCoverFile` (`UI/ContentView.swift:296-304`) is what clears
undo, resets `savedData`, and persists `savedCoverFilePath`. So a freshly opened document
is immediately dirty, Cmd+Z can paste the previous document's `CoverData` into the new
one, and New-then-Quit reopens the old file.

**Fix:** route both commands into `ContentView`.

---

## Performance

### 6. The fitted PNG is regenerated on every keystroke, and the renderer never reads it

`.onChange(of: document.data)` → `updateFittedImage()` (`UI/ContentView.swift:90`,
`:321-335`) runs synchronously on the main thread. The cache-hit path still fully decodes
the panel PNG just to compare two integers
(`Sources/CoverStudio/Services/FrontImageFitter.swift:61-66`). The only consumer is a
status label (`UI/FrontTab.swift:370`); `Renderer.drawFrontImage` re-opens the source
(`Engine/Renderer.swift:418-423`).

**Fix:** either make the renderer consume the fitted copy, or remove the fitter from the
hot paths. Read dimensions via `CGImageSourceCopyPropertiesAtIndex`, which does not decode.

### 7. Cover thumbnails are decoded inside `body`

`UI/FrontTab.swift:383` calls `resolvedThumbnail()` on every evaluation, i.e. per
keystroke. Cache it keyed by path.

---

## CLI contract gaps

- `render --json` with validation errors prints human text (`CLI.swift:189` passes
  `asJSON: false`), so the documented JSON contract breaks exactly when a script needs it.
- `validate --strict --json` can exit 2 while printing `"ok": true` — `report` derives `ok`
  from errors only (`CLI.swift:312-316`).
- `validate` and `inspect` never check `parsed.problem` (`:302`, `:324`), so
  `validate book --stict` runs non-strict; a dangling value option is silently dropped.
- The parser consumes the next token as a value even when it is another option
  (`:482-488`): `--out-png --json` writes a file named `--json` and drops `--json`.
- `-h` / `--help` / `--version` only work as the *first* argument (`:80-89`);
  `render --help` says a cover is required, `render -h` treats `-h` as the path.
- `resolveCover` (`:388-400`) only probes `<dir>/cover/cover.md`, so passing the `cover`
  directory itself fails although `ProjectManager.projectRoot(for:)` knows that layout.

---

## Model and validation hygiene

- `boolOrTrue` / `boolOrFalse` reject quoted YAML (`front_text: "false"` becomes `true`),
  unlike `boolOrDefault` / `optionalBool` (`CoverData.swift:1044-1051`). A precomposed
  cover then gets text drawn over it.
- `spine_color` is never validated; `NSColor(hex:)` ignores scan failure, so `#6C171` or
  `#GGGGGG` renders black with no error (`Utils/ColorExtensions.swift:4-16`,
  `Models/Validation.swift:98-109`). `hexString` also truncates rather than rounds/clamps.
- `hcBlurb` / `hcAuthorBio` fall back to the paperback text at decode but are always
  written at encode (`CoverData.swift:716`, `:922`), so one save freezes the fallback as an
  explicit override.
- `Validation.swift:17-26` checks enum `rawValue`s for emptiness — unreachable, since decode
  throws first.
- `front_subtitle_scale` / `hc_front_subtitle_scale` can be 0 (invisible subtitle) with no
  warning; the scale check tests `== 0`, not `< 0` (`Validation.swift:141-151`).
- A hardcover file using the canonical `front_title_offset_x_inches` / `front_title_scale`
  keys renders at 0/1: `hcFront*` is only read from `hc_front_*`
  (`CoverData.swift:652-680` vs `:88-155`). The `hardcover:` arguments at `:564-575` are
  dead because the binding is hardcoded `.pb`.
- `spineTitleOffset*` is written only under the canonical key, so the file keeps stale
  `pb_*` / `hc_*` copies after an edit (`CoverData.swift:917-920` vs the merge in
  `ProjectManager.swift:218-222`).
- Spine width silently prefers `custom_spine_width_inches` and never cross-checks it (or an
  HC template's spine) against `page_count × multiplier` (`Geometry.swift:114-115`). That is
  the 109-vs-200-page mismatch that produced an unfittable cover once; a validator warning
  would catch it at `validate` time.

---

## Rendering edge cases

- `Renderer.swift:493-502` always extends the spine colour band to the right, so an RTL
  cover widens onto the back panel.
- `drawWrappedTextBlock` skips the clipping report when `availableHeight == 0`
  (`Renderer.swift:668`), hiding a block that was dropped entirely.
- The author photo reserves its slot whenever the path is non-empty, even if the image fails
  to load or the scale is 0 (`Renderer.swift:254`, `:302-310`), silently shrinking the bio.

---

## Infrastructure

- **No CI.** No `.github/`, and a 100-test / 3.5 s suite makes a GitHub Actions job
  essentially free. That is the cheapest guard against the drift already visible between
  README and behavior (`cover.md` writes, `--json` on failure, exit-code semantics).
- **No golden-image test for the renderer.** Every visual regression above (text anchoring,
  spine band direction, clipping gate) is invisible to the current suite. One 300 DPI golden
  per binding, compared with a small tolerance, would pin them.
- `Tests/CoverStudioTests/ExporterTests.swift:60-67` only checks PDF size and the `%PDF`
  magic; nothing asserts the page `MediaBox` or PNG/JPEG pixel size and DPI at the exporter
  level.

---

## Suggested order

1. #1 and #2 — both silently modify or destroy the user's source of truth.
2. #3 and #4 — visible output correctness and a hard blocker when switching to hardcover.
3. #5, #6 — lifecycle correctness and main-thread I/O.
4. CLI contract gaps, then model/validation hygiene.
5. CI plus a renderer golden test, which makes the rest of this list stay fixed.
