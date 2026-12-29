import AppKit
import CoreGraphics
import CoreImage
import ImageIO

struct CoverRenderer {

 let data: CoverData
 let geometry: CoverGeometry
 let sourceURL: URL?

 /// Reports back-cover text that did not fit its allotted height.
 ///
 /// The back-cover text blocks stop at a computed `max_y` and draw silently, so
 /// copy that is too long is cut rather than reported — a paragraph simply does
 /// not appear. That was survivable while the sizes were fixed constants. Once
 /// the size is a control the author can turn up, silent truncation becomes an
 /// easy mistake to make and an invisible one to spot, so the renderer records
 /// what it had to clip instead.
 ///
 /// A reference type because the drawing methods are not `mutating`: the
 /// renderer is used as a constant, and the report has to survive `let`.
 ///
 /// `@unchecked Sendable` with a lock rather than a plain class, because a
 /// render runs on a background queue while the result is read afterwards on the
 /// main thread. The lock makes that sharing defined instead of incidental.
 final class Diagnostics: @unchecked Sendable {
  struct ClippedText {
   let block: String
   let renderedHeightPx: CGFloat
   let availableHeightPx: CGFloat
   var overflowPx: CGFloat { renderedHeightPx - availableHeightPx }
  }

  private let lock = NSLock()
  private var _clippedText: [ClippedText] = []

  var clippedText: [ClippedText] {
   lock.lock()
   defer { lock.unlock() }
   return _clippedText
  }

  func recordClipped(block: String, rendered: CGFloat, available: CGFloat) {
   lock.lock()
   defer { lock.unlock() }
   _clippedText.append(
    ClippedText(block: block, renderedHeightPx: rendered, availableHeightPx: available))
  }

  var hasClipping: Bool {
   lock.lock()
   defer { lock.unlock() }
   return !_clippedText.isEmpty
  }
 }

 let diagnostics = Diagnostics()

 /// Source images decoded for this render. The spine-colour sample and the front art
 /// used to decode the same file twice; a renderer is built per render, so the cache
 /// lives and dies with it.
 let images = ImageSourceCache()

 private static let fallbackSpineColor = NSColor(
  red: 18 / 255, green: 43 / 255, blue: 34 / 255, alpha: 1)

 init(data: CoverData, geometry: CoverGeometry, sourceURL: URL? = nil) {
  self.data = data
  self.geometry = geometry
  self.sourceURL = sourceURL
 }

 // ── Spine Color Derivation ──────────────────────

 /// Decoded source images for one render, keyed by resolved path.
 final class ImageSourceCache: @unchecked Sendable {
  private let lock = NSLock()
  private var images: [String: CGImage?] = [:]

  func image(atPath path: String) -> CGImage? {
   lock.lock()
   if let cached = images[path] {
    lock.unlock()
    return cached
   }
   lock.unlock()

   let decoded: CGImage?
   if let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil) {
    decoded = CGImageSourceCreateImageAtIndex(source, 0, nil)
   } else {
    decoded = nil
   }

   lock.lock()
   images[path] = decoded
   lock.unlock()
   return decoded
  }
 }

 func deriveSpineColor(from imagePath: String) -> NSColor {
  guard let cgImage = images.image(atPath: imagePath) else {
   return Self.fallbackSpineColor
  }
  let thumbSize = 40
  guard
   let thumbCtx = CGContext(
    data: nil, width: thumbSize, height: thumbSize,
    bitsPerComponent: 8, bytesPerRow: thumbSize * 4,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
   )
  else { return Self.fallbackSpineColor }
  thumbCtx.draw(cgImage, in: CGRect(x: 0, y: 0, width: thumbSize, height: thumbSize))
  guard let thumbData = thumbCtx.data else { return Self.fallbackSpineColor }
  let pixels = thumbData.bindMemory(to: UInt8.self, capacity: thumbSize * thumbSize * 4)
  var seen: [String: (count: Int, color: (Int, Int, Int))] = [:]
  for i in stride(from: 0, to: thumbSize * thumbSize * 4, by: 4) {
   let r = Int(pixels[i])
   let g = Int(pixels[i + 1])
   let b = Int(pixels[i + 2])
   let key = "\(r/8),\(g/8),\(b/8)"
   if let existing = seen[key] {
    seen[key] = (existing.count + 1, existing.color)
   } else {
    seen[key] = (1, (r, g, b))
   }
  }
  struct Scored { let r: Int, g: Int, b: Int, score: Double }
  var scored: [Scored] = []
  for (_, entry) in seen {
   let (r, g, b) = entry.color
   let brightness = Double(r + g + b) / 3
   let saturation = Double(max(r, g, b) - min(r, g, b))
   let score = Double(entry.count) * (1 + saturation / 255) * (1.35 - abs(brightness - 95) / 255)
   scored.append(Scored(r: r, g: g, b: b, score: score))
  }
  scored.sort { $0.score > $1.score }
  let winner = scored.first ?? Scored(r: 18, g: 43, b: 34, score: 0)
  let dr = max(8, min(90, Int(Double(winner.r) * 0.45)))
  let dg = max(8, min(90, Int(Double(winner.g) * 0.45)))
  let db = max(8, min(90, Int(Double(winner.b) * 0.45)))
  return NSColor(
   red: CGFloat(dr) / 255, green: CGFloat(dg) / 255, blue: CGFloat(db) / 255, alpha: 1)
 }

 func resolveSpineColor() -> NSColor {
  let v = data.spineColor.trimmingCharacters(in: .whitespaces)
  if v.isEmpty || v.lowercased() == "auto" {
   if data.frontCoverImage.isEmpty { return Self.fallbackSpineColor }
   return deriveSpineColor(from: resolvedAssetPath(data.frontCoverImage))
  }
  return NSColor(hex: v)
 }

 private func resolvedAssetPath(_ path: String) -> String {
  ProjectManager.resolveImagePath(path, relativeTo: sourceURL)
 }

 // ── Master Render ──────────────────────────────────

 func renderFullCover(includeGuides: Bool = true) -> CGImage? {
  let totalW = geometry.totalWidth
  let totalH = geometry.totalHeight
  guard
   let ctx = CGContext(
    data: nil, width: totalW, height: totalH, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
   )
  else { return nil }

  // Fill background (CoreGraphics bottom-left origin, y=0 is bottom)
  ctx.setFillColor(NSColor(red: 24 / 255, green: 31 / 255, blue: 29 / 255, alpha: 1).cgColor)
  ctx.fill(CGRect(x: 0, y: 0, width: totalW, height: totalH))

  let spineColor = resolveSpineColor()
  drawBack(ctx: ctx, spineColor: spineColor)
  drawFront(ctx: ctx, spineColor: spineColor)
  drawSpine(ctx: ctx, spineColor: spineColor)
  if includeGuides { drawGuides(ctx: ctx) }
  return ctx.makeImage()
 }

 // Convert Pillow-style top-down y to CoreGraphics bottom-up y
 private func cgY(_ pillowY: Int) -> CGFloat {
  CGFloat(geometry.totalHeight - pillowY)
 }
 private func cgYf(_ pillowY: CGFloat) -> CGFloat {
  CGFloat(geometry.totalHeight) - pillowY
 }

 /// A text box's face: a name or font-file path resolved the same way for every box,
 /// falling back to the face the renderer used before per-box fonts existed.
 private func textFont(_ name: String, fallback: String) -> String {
  FontResolver.postScriptName(for: name, relativeTo: sourceURL) ?? fallback
 }

 // ── Back Cover ─────────────────────────────────────

 private func drawBack(ctx: CGContext, spineColor: NSColor) {
  let g = geometry
  let totalH = CGFloat(g.totalHeight)

  let backBox: CGRect =
   g.effectiveBackLeft < g.spineLeft
   ? CGRect(x: 0, y: 0, width: CGFloat(g.spineLeft), height: totalH)
   : CGRect(
    x: CGFloat(g.spineRight), y: 0, width: CGFloat(g.totalWidth - g.spineRight), height: totalH)
  ctx.setFillColor(spineColor.cgColor)
  ctx.fill(backBox)

  let safeX = CGFloat(g.effectiveBackLeft + g.safe)
  let maxW = CGFloat(g.frontWidth - g.safe * 2)

  // Blurb — starts at top of safe area, flows down (Pillow y increases downward, CG y decreases upward)
  let blurb = data.resolvedBlurb().trimmingCharacters(in: .whitespaces)
  var blurbPillowBottom =
   CGFloat(g.trimTop) + CGFloat(CoverGeometry.px(CoverLayoutDefaults.backBlurbTopInches))
  if !blurb.isEmpty {
   let bx = safeX + CGFloat(data.blurbOffsetXInches) * CGFloat(geometry.dpi)
   let byPillow =
    CGFloat(g.trimTop) + CGFloat(CoverGeometry.px(CoverLayoutDefaults.backBlurbTopInches))
    + CGFloat(data.blurbOffsetYInches) * CGFloat(geometry.dpi)
   let maxYPillow = CGFloat(g.trimBottom - g.safe) - 80
   let blurbMaxWidth =
    data.blurbWidthInches > 0
    ? CGFloat(CoverGeometry.px(data.blurbWidthInches))
    : maxW
   blurbPillowBottom = drawWrappedTextBlock(
    ctx: ctx, text: blurb, x: bx,
    pillowTop: byPillow,
    font: CTFontCreateWithName(
     textFont(data.resolvedBlurbFont(), fallback: "Arial") as CFString,
     CGFloat(data.resolvedBlurbFontSizePoints()), nil),
    color: NSColor(hex: data.resolvedBlurbColor()), maxWidth: min(maxW, blurbMaxWidth),
    lineSpacing: 6, paragraphSpacing: 20, maxPillowBottom: maxYPillow, blockName: "blurb")
  }

  // Quote — centered below blurb
  let quote = data.quote.trimmingCharacters(in: .whitespaces)
  if !quote.isEmpty {
   let quoteFontName = textFont(data.resolvedQuoteFont(), fallback: "Arial")
   let qcx =
    CGFloat(g.effectiveBackLeft) + CGFloat(g.frontWidth) / 2 + CGFloat(data.quoteOffsetXInches)
    * CGFloat(geometry.dpi)
   let configuredQuoteSize = data.resolvedQuoteFontSizePoints()
   let font = CTFontCreateWithName(
    quoteFontName as CFString,
    fitFontSize(
     text: "\u{201C}\(quote)\u{201D}", maxWidth: maxW,
     maxSize: Int(configuredQuoteSize.rounded()),
     // A quote wider than the panel shrinks until it fits, but never below the
     // configured size: asking for 20pt and getting 14pt back would be the
     // control ignoring the setting.
     minSize: Int(
      min(configuredQuoteSize, CoverLayoutDefaults.backQuoteMinFontSizePoints).rounded()),
     fontName: quoteFontName),
    nil)
   let color = NSColor(hex: data.resolvedQuoteColor())
   let quoteText = "\u{201C}\(quote)\u{201D}"
   let quotePillowAnchor =
    blurbPillowBottom + CGFloat(CoverGeometry.px(CoverLayoutDefaults.backQuoteGapInches)) + CGFloat(
     data.quoteOffsetYInches) * CGFloat(geometry.dpi)
   _ = drawCenteredText(
    ctx: ctx, text: quoteText, font: font, color: color, centerX: qcx,
    pillowY: quotePillowAnchor - lineHeight(text: quoteText, font: font),
    canvasHeight: CGFloat(geometry.totalHeight), shadow: false)

   let attr = data.quoteAttribution.trimmingCharacters(in: .whitespaces)
   if !attr.isEmpty {
    let atext = attr.hasPrefix("-") ? attr : "- \(attr)"
    let attrFontName = textFont(data.resolvedQuoteAttributionFont(), fallback: "Arial")
    let configuredAttrSize = data.resolvedQuoteAttributionFontSizePoints()
    let afont = CTFontCreateWithName(
     attrFontName as CFString,
     fitFontSize(
      text: atext, maxWidth: maxW,
      maxSize: Int(configuredAttrSize.rounded()),
      minSize: Int(min(configuredAttrSize, 12).rounded()),
      fontName: attrFontName),
     nil)
    let acolor = NSColor(hex: data.resolvedQuoteAttributionColor())
    let ax = qcx + CGFloat(data.quoteAttributionOffsetXInches) * CGFloat(geometry.dpi)
    let attributionPillowAnchor =
     quotePillowAnchor
     + CGFloat(CoverGeometry.px(CoverLayoutDefaults.backQuoteAttributionGapInches))
     + CGFloat(data.quoteAttributionOffsetYInches) * CGFloat(geometry.dpi)
    _ = drawCenteredText(
     ctx: ctx, text: atext, font: afont, color: acolor, centerX: ax,
     pillowY: attributionPillowAnchor - lineHeight(text: atext, font: afont),
     canvasHeight: CGFloat(geometry.totalHeight), shadow: false)
   }
  }

  // Author photo — bottom aligned with the barcode zone baseline
  let photoSize = CGFloat(CoverGeometry.px(data.authorPhotoScaleInches))
  let photoGap: CGFloat = 72
  let photoPath = data.authorPhoto.trimmingCharacters(in: .whitespaces)
  // Load first: the bio must only give up room to a photo that will actually draw.
  // A stale path or a zero scale used to shrink the bio for an empty slot.
  let photo: NSImage? =
   photoPath.isEmpty || photoSize <= 0
   ? nil
   : NSImage(contentsOfFile: resolvedAssetPath(photoPath))
  let photoPillowY =
   CGFloat(g.backBarcodeZoneBottom) - photoSize + CGFloat(data.authorPhotoOffsetYInches)
   * CGFloat(geometry.dpi)

  if let photo {
   let ppx = safeX + CGFloat(data.authorPhotoOffsetXInches) * CGFloat(geometry.dpi)
   let photoCGY = cgYf(photoPillowY)
   let rect = CGRect(x: ppx, y: photoCGY, width: photoSize, height: photoSize)
   if let cg = photo.cgImage(forProposedRect: nil, context: nil, hints: nil) {
    switch data.authorPhotoShape {
    case .circle, .square:
     let sz = min(cg.width, cg.height)
     let maxShiftX = CGFloat(cg.width - sz) / 2
     let maxShiftY = CGFloat(cg.height - sz) / 2
     let sx = min(max(maxShiftX * (1 + CGFloat(data.authorPhotoCropOffsetX)), 0), maxShiftX * 2)
     let sy = min(max(maxShiftY * (1 + CGFloat(data.authorPhotoCropOffsetY)), 0), maxShiftY * 2)
     if let cropped = cg.cropping(to: CGRect(x: sx, y: sy, width: CGFloat(sz), height: CGFloat(sz)))
     {
      ctx.saveGState()
      if data.authorPhotoShape == .circle {
       let clip = CGPath(
        roundedRect: rect, cornerWidth: photoSize / 2, cornerHeight: photoSize / 2, transform: nil)
       ctx.addPath(clip)
       ctx.clip()
      }
      ctx.draw(cropped, in: rect)
      ctx.restoreGState()
     }
    case .raw:
     let aspect = CGFloat(cg.width) / CGFloat(cg.height)
     let rawRect: CGRect
     if aspect >= 1 {
      let height = photoSize / aspect
      rawRect = CGRect(x: rect.minX, y: rect.midY - height / 2, width: photoSize, height: height)
     } else {
      let width = photoSize * aspect
      rawRect = CGRect(x: rect.midX - width / 2, y: rect.minY, width: width, height: photoSize)
     }
     ctx.draw(cg, in: rawRect)
    }
   }
  }

  // Author bio
  let bio = data.resolvedAuthorBio().trimmingCharacters(in: .whitespaces)
  if !bio.isEmpty {
   let bfont = CTFontCreateWithName(
    textFont(data.resolvedAuthorBioFont(), fallback: "Arial") as CFString,
    CGFloat(data.resolvedAuthorBioFontSizePoints()), nil)
   let bcolor = NSColor(hex: data.resolvedAuthorBioColor())
   let bx = safeX + CGFloat(data.authorBioOffsetXInches) * CGFloat(geometry.dpi)

   // bioStartPillow = trimBottom - 2.5in + offsetY, flows down
   let bioStartPillow =
    CGFloat(g.trimBottom) - CGFloat(CoverGeometry.px(CoverLayoutDefaults.backAuthorBioBottomInches))
    + CGFloat(data.authorBioOffsetYInches) * CGFloat(geometry.dpi)
   // maxYPillow = trimBottom - safe (unless photo blocks it)
   let bioBasePillow = CGFloat(g.trimBottom - g.safe)
   let bioMaxPillow =
    photo == nil
    ? bioBasePillow
    : photoPillowY - photoGap
   let bioMaxWidth =
    data.authorBioWidthInches > 0
    ? CGFloat(CoverGeometry.px(data.authorBioWidthInches))
    : maxW

   _ = drawWrappedTextBlock(
    ctx: ctx, text: bio, x: bx,
    pillowTop: bioStartPillow,
    font: bfont, color: bcolor, maxWidth: min(maxW, bioMaxWidth),
    lineSpacing: 5, paragraphSpacing: data.authorBioParagraphGapPoints,
    maxPillowBottom: bioMaxPillow, blockName: "author bio")
  }
 }

 // ── Front Cover ────────────────────────────────────

 private func drawFront(ctx: CGContext, spineColor: NSColor) {
  let g = geometry
  if !data.frontCoverImage.isEmpty { drawFrontImage(ctx: ctx, spineColor: spineColor) }
  guard data.frontText else { return }

  let maxW = CGFloat(g.frontWidth - g.safe * 2)
  let centerX = CGFloat(g.effectiveFrontLeft) + CGFloat(g.frontWidth) / 2
  let centerPillowY = CGFloat(g.trimTop) + CGFloat(g.frontHeight) / 2
  let titleColor = NSColor(hex: data.resolvedFrontTitleColor())
  let frontTextRect = CGRect(
   x: CGFloat(g.effectiveFrontLeft),
   y: cgYf(CGFloat(g.trimBottom)),
   width: CGFloat(g.frontWidth),
   height: CGFloat(g.frontHeight)
  )

  ctx.saveGState()
  ctx.clip(to: frontTextRect)
  // Title — Pillow: y = trimTop + 0.72in + offsetY
  let titleText = data.title.uppercased()
  if !titleText.isEmpty {
   let fontName = textFont(data.resolvedFrontTitleFont(), fallback: "Arial Black")
   let scale = data.resolvedTitleScale()
   let fontSize = fitFontSize(
    text: titleText, maxWidth: maxW,
    maxSize: Int(178 * scale), minSize: 14, fontName: fontName)
   let font = CTFontCreateWithName(fontName as CFString, fontSize, nil)
   let tx =
    data.resolvedTitleCenterX()
    ? centerX
    : centerX + CGFloat(data.resolvedOffsetX()) * CGFloat(geometry.dpi)
   let titleHeight = lineHeight(text: titleText, font: font)
   let titleAnchor =
    data.resolvedTitleCenterY()
    ? centerPillowY
    : CGFloat(g.trimTop) + CGFloat(CoverGeometry.px(CoverLayoutDefaults.frontTitleTopInches))
     + CGFloat(data.resolvedOffsetY()) * CGFloat(geometry.dpi)
   // Bottom-anchored, which is how every approved cover in the corpus was composed:
   // `frontTitleTopInches` marks the bottom of the line box. The clamp is the one
   // change from that behavior — a title big enough to cross the trim line is pushed
   // inside instead of being cut by the panel clip.
   let titlePillowTop = max(titleAnchor - titleHeight, CGFloat(g.trimTop))
   _ = drawCenteredText(
    ctx: ctx, text: titleText, font: font, color: titleColor, centerX: tx, pillowY: titlePillowTop,
    canvasHeight: CGFloat(geometry.totalHeight), shadow: true
   )

   // Subtitle — below title
   let subtitle = data.subtitle.trimmingCharacters(in: .whitespaces)
   if !subtitle.isEmpty {
    let subtitleScale = data.resolvedSubtitleScale()
    let maxSubtitleSize = max(10, Int(42 * subtitleScale))
    let subtitleFontName = textFont(data.resolvedFrontSubtitleFont(), fallback: "Arial")
    let sfont = CTFontCreateWithName(
     subtitleFontName as CFString,
     fitFontSize(
      text: subtitle, maxWidth: maxW, maxSize: maxSubtitleSize, minSize: 10,
      fontName: subtitleFontName), nil
    )
    let scolor = NSColor(hex: data.resolvedFrontSubtitleColor())
    let sx =
     data.resolvedSubtitleCenterX()
     ? centerX
     : centerX + CGFloat(data.resolvedSubtitleOffsetX()) * CGFloat(geometry.dpi)
    let subtitleHeight = lineHeight(text: subtitle, font: sfont)
    let subtitleAnchor =
     data.resolvedSubtitleCenterY()
     ? centerPillowY
     : titleAnchor + CGFloat(CoverGeometry.px(CoverLayoutDefaults.frontSubtitleGapInches))
      + CGFloat(data.resolvedSubtitleOffsetY()) * CGFloat(geometry.dpi)
    _ = drawCenteredText(
     ctx: ctx, text: subtitle, font: sfont, color: scolor, centerX: sx,
     pillowY: subtitleAnchor - subtitleHeight, canvasHeight: CGFloat(geometry.totalHeight),
     shadow: false)
   }
  }

  // Author — Pillow: y = trimBottom - 0.57in + offsetY
  let authorText = data.authorName.uppercased()
  if !authorText.isEmpty {
   let fontName = textFont(data.resolvedFrontAuthorFont(), fallback: "Arial")
   let scale = data.resolvedAuthorScale()
   let fontSize = fitFontSize(
    text: authorText, maxWidth: maxW,
    maxSize: Int(48 * scale), minSize: 12, fontName: fontName)
   let font = CTFontCreateWithName(fontName as CFString, fontSize, nil)
   let ax =
    data.resolvedAuthorCenterX()
    ? centerX
    : centerX + CGFloat(data.resolvedAuthorOffsetX()) * CGFloat(geometry.dpi)
   let authorHeight = lineHeight(text: authorText, font: font)
   let authorAnchor =
    data.resolvedAuthorCenterY()
    ? centerPillowY
    : CGFloat(g.trimBottom) - CGFloat(CoverGeometry.px(CoverLayoutDefaults.frontAuthorBottomInches))
     + CGFloat(data.resolvedAuthorOffsetY()) * CGFloat(geometry.dpi)
   _ = drawCenteredText(
    ctx: ctx, text: authorText, font: font, color: NSColor(hex: data.resolvedFrontAuthorColor()),
    centerX: ax,
    pillowY: authorAnchor - authorHeight, canvasHeight: CGFloat(geometry.totalHeight),
    shadow: false)
  }
  ctx.restoreGState()
 }

 private func drawFrontImage(ctx: CGContext, spineColor: NSColor) {
  let assetPath = resolvedAssetPath(data.frontCoverImage)
  guard let cg = images.image(atPath: assetPath) else { return }

  let g = geometry
  let imageRect = CGRect(
   x: CGFloat(g.frontImageLeft),
   y: 0,
   width: CGFloat(g.frontImageWidth),
   height: CGFloat(g.totalHeight)
  )

  ctx.saveGState()
  ctx.clip(to: imageRect)
  let fit = data.frontImageFit.resolved(
   sourceWidth: cg.width, sourceHeight: cg.height,
   panelWidth: Int(imageRect.width), panelHeight: Int(imageRect.height)
  )
  switch fit {
  case .stretch:
   ctx.draw(cg, in: imageRect)
  case .fit:
   // Contain: whole image visible inside the VISIBLE front frame — the front cover
   // region KDP actually shows (effectiveFrontLeft..+frontWidth × trimTop..trimBottom),
   // not the full panel: the HC outer wrap and PB bleed fold away / get cropped, so
   // framing to the panel would truncate the art in KDP's previewer. Letterbox bands
   // use the spine color. `frontImageFitInsetInches` shrinks the frame further.
   let inset = CGFloat(data.frontImageFitInsetInches) * CGFloat(geometry.dpi)
   var frame = CGRect(
    x: CGFloat(g.effectiveFrontLeft),
    y: CGFloat(g.trimTop),
    width: CGFloat(g.frontWidth),
    height: CGFloat(g.frontHeight)
   )
   frame = frame.insetBy(dx: inset, dy: inset).intersection(imageRect)
   ctx.setFillColor(spineColor.cgColor)
   ctx.fill(imageRect)
   let scale = min(frame.width / CGFloat(cg.width), frame.height / CGFloat(cg.height))
   let sw = CGFloat(cg.width) * scale
   let sh = CGFloat(cg.height) * scale
   let ox: CGFloat
   let oy: CGFloat
   if data.frontCoverImageCentered {
    ox = (frame.width - sw) / 2
    oy = (frame.height - sh) / 2
   } else {
    ox = (frame.width - sw) / 2 + CGFloat(data.resolvedImageOffsetX()) * CGFloat(geometry.dpi)
    oy = (frame.height - sh) / 2 + CGFloat(data.resolvedImageOffsetY()) * CGFloat(geometry.dpi)
   }
   ctx.draw(cg, in: CGRect(x: frame.minX + ox, y: frame.minY + oy, width: sw, height: sh))
  default:
   let scale = max(imageRect.width / CGFloat(cg.width), imageRect.height / CGFloat(cg.height))
   let sw = CGFloat(cg.width) * scale
   let sh = CGFloat(cg.height) * scale
   let ox =
    data.frontCoverImageCentered
    ? (sw - imageRect.width) / 2
    : (sw - imageRect.width) / 2 + CGFloat(data.resolvedImageOffsetX()) * CGFloat(geometry.dpi)
   let oy =
    data.frontCoverImageCentered
    ? (sh - imageRect.height) / 2
    : (sh - imageRect.height) / 2 + CGFloat(data.resolvedImageOffsetY()) * CGFloat(geometry.dpi)
   ctx.draw(cg, in: CGRect(x: imageRect.minX - ox, y: imageRect.minY - oy, width: sw, height: sh))
  }
  ctx.restoreGState()
 }

 // ── Spine ──────────────────────────────────────────

 private func drawSpine(ctx: CGContext, spineColor: NSColor) {
  let g = geometry
  let sc = spineColor
  let ext =
   CGFloat(data.resolvedSpineColorExtensionInches(frontWidthInches: g.frontWidthInches))
   * CGFloat(geometry.dpi)
  let totalH = CGFloat(g.totalHeight)
  ctx.setFillColor(sc.cgColor)
  // The band reaches onto the front cover, which is to the right of the spine in LTR
  // and to the left of it in RTL. Extending right unconditionally widened the back.
  if data.readingDirection == .rtl {
   let left = max(0, CGFloat(g.spineLeft) - ext)
   ctx.fill(
    CGRect(x: left, y: 0, width: CGFloat(g.spineRight) - left, height: totalH))
  } else {
   ctx.fill(
    CGRect(
     x: CGFloat(g.spineLeft), y: 0,
     width: min(CGFloat(g.totalWidth) - CGFloat(g.spineLeft), CGFloat(g.spineWidth) + ext),
     height: totalH))
  }
  guard data.spineText else { return }

  let center =
   CGFloat(g.spineLeft) + CGFloat(g.spineWidth) / 2 + CGFloat(data.spineTextOffsetInches)
   * CGFloat(geometry.dpi)

  let st = data.title.uppercased()
  let sa = data.authorName.uppercased()
  let titlePillow =
   CGFloat(g.trimTop) + CGFloat(CoverGeometry.px(CoverLayoutDefaults.spineTitleTopInches))
   + CGFloat(data.spineTitleOffsetYInches) * CGFloat(geometry.dpi)
  let authorPillow =
   CGFloat(g.trimBottom) - CGFloat(CoverGeometry.px(CoverLayoutDefaults.spineAuthorBottomInches))
   + CGFloat(data.spineAuthorOffsetYInches) * CGFloat(geometry.dpi)
  // The text is centred on its anchor, so each line may use half the distance to its
  // neighbour and to the trim. Without a bound, a long title ran past the top edge of
  // the cover and through the author line, cut only by the bitmap.
  let gapPx = CGFloat(CoverGeometry.px(0.125))
  // Spine copy reads down the book the way the pages turn; an RTL spine runs the
  // other way, so the text is rotated the other way too.
  let spineDegrees: CGFloat = data.readingDirection == .rtl ? 90 : -90
  let titleNeighbour = sa.isEmpty ? CGFloat(g.trimBottom) : authorPillow
  let authorNeighbour = st.isEmpty ? CGFloat(g.trimTop) : titlePillow
  let titleMaxLength =
   2 * max(0, min(titlePillow - CGFloat(g.trimTop), titleNeighbour - titlePillow) - gapPx)
  let authorMaxLength =
   2 * max(0, min(authorPillow - authorNeighbour, CGFloat(g.trimBottom) - authorPillow) - gapPx)

  if !st.isEmpty {
   let fontName = textFont(data.resolvedSpineTitleFont(), fallback: "Arial")
   let size = fitSpineFontSize(
    text: st, maxLength: titleMaxLength, maxSize: 42, minSize: 12, fontName: fontName)
   let font = CTFontCreateWithName(fontName as CFString, size, nil)
   reportSpineOverflow(text: st, font: font, maxLength: titleMaxLength, block: "spine title")
   drawRotatedText(
    ctx: ctx, text: st, font: font, color: NSColor(hex: data.resolvedSpineTitleColor()),
    centerX: center + CGFloat(data.spineTitleOffsetXInches) * CGFloat(geometry.dpi),
    y: cgYf(titlePillow), degrees: spineDegrees)
  }
  if !sa.isEmpty {
   let fontName = textFont(data.resolvedSpineAuthorFont(), fallback: "Arial")
   let size = fitSpineFontSize(
    text: sa, maxLength: authorMaxLength, maxSize: 28, minSize: 10, fontName: fontName)
   let font = CTFontCreateWithName(fontName as CFString, size, nil)
   reportSpineOverflow(text: sa, font: font, maxLength: authorMaxLength, block: "spine author")
   drawRotatedText(
    ctx: ctx, text: sa, font: font, color: NSColor(hex: data.resolvedSpineAuthorColor()),
    centerX: center + CGFloat(data.spineAuthorOffsetXInches) * CGFloat(geometry.dpi),
    y: cgYf(authorPillow), degrees: spineDegrees)
  }
 }

 /// Largest size at which `text` fits `maxLength` when drawn down the spine.
 private func fitSpineFontSize(
  text: String, maxLength: CGFloat, maxSize: Int, minSize: Int, fontName: String
 ) -> CGFloat {
  guard maxLength > 0 else { return CGFloat(minSize) }
  for size in stride(from: maxSize, through: minSize, by: -2) {
   let font = CTFontCreateWithName(fontName as CFString, CGFloat(size), nil)
   if attributedText(text, font: font, color: .black).size().width <= maxLength {
    return CGFloat(size)
   }
  }
  return CGFloat(minSize)
 }

 /// Spine copy that does not fit even at the smallest size is reported, the way the
 /// back-cover blocks report being cut.
 private func reportSpineOverflow(
  text: String, font: CTFont, maxLength: CGFloat, block: String
 ) {
  let width = attributedText(text, font: font, color: .black).size().width
  guard width > maxLength else { return }
  diagnostics.recordClipped(block: block, rendered: width, available: maxLength)
 }

 // ── Guides ─────────────────────────────────────────

 private func drawGuides(ctx: CGContext) {
  let g = geometry
  let totalH = CGFloat(g.totalHeight)
  ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
  ctx.setLineWidth(2)
  let xo = CGFloat(data.guideXOffsetInches) * CGFloat(geometry.dpi)
  for x in [
   CGFloat(g.effectiveBackLeft), CGFloat(g.effectiveBackRight),
   CGFloat(g.spineLeft), CGFloat(g.spineRight),
   CGFloat(g.effectiveFrontLeft), CGFloat(g.effectiveFrontRight),
  ] {
   let xp = min(max(x + xo, 0), CGFloat(g.totalWidth))
   ctx.move(to: CGPoint(x: xp, y: 0))
   ctx.addLine(to: CGPoint(x: xp, y: totalH))
  }
  // Horizontal: Pillow trimTop → CG y = totalH - trimTop
  let trimTopCG = cgY(g.trimTop)
  let trimBottomCG = cgY(g.trimBottom)
  ctx.move(to: CGPoint(x: 0, y: trimTopCG))
  ctx.addLine(to: CGPoint(x: CGFloat(g.totalWidth), y: trimTopCG))
  ctx.move(to: CGPoint(x: 0, y: trimBottomCG))
  ctx.addLine(to: CGPoint(x: CGFloat(g.totalWidth), y: trimBottomCG))
  ctx.strokePath()
 }

 // ── Drawing Primitives ─────────────────────────────

 /// Draws `text` centred on `centerX` with the top of its line box at `pillowY`,
 /// a top-down coordinate. Callers that anchor a block from its bottom subtract
 /// `lineHeight(text:font:)` to place it, which is how the corpus was composed.
 ///
 /// `canvasHeight` is the bitmap height, needed to flip the context so AppKit's
 /// text drawing runs top-down like every layout value here.
 func drawCenteredText(
  ctx: CGContext, text: String, font: CTFont, color: NSColor,
  centerX: CGFloat, pillowY: CGFloat, canvasHeight: CGFloat, shadow: Bool
 ) -> CGFloat {
  let attr = attributedText(text, font: font, color: color)
  let size = attr.size()
  let x = centerX - size.width / 2
  ctx.saveGState()
  ctx.translateBy(x: 0, y: canvasHeight)
  ctx.scaleBy(x: 1, y: -1)
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
  if shadow {
   let shadowAttr = attributedText(text, font: font, color: .black.withAlphaComponent(0.45))
   shadowAttr.draw(at: CGPoint(x: x + 5, y: pillowY + 5))
  }
  attr.draw(at: CGPoint(x: x, y: pillowY))
  NSGraphicsContext.restoreGraphicsState()
  ctx.restoreGState()
  return pillowY + size.height
 }

 /// The height of one line of `text` in `font`: the box `drawCenteredText` anchors,
 /// and what a block-relative anchor has to subtract to keep a fixed visual gap.
 func lineHeight(text: String, font: CTFont) -> CGFloat {
  attributedText(text, font: font, color: .black).size().height
 }

 private func drawRotatedText(
  ctx: CGContext, text: String, font: CTFont, color: NSColor,
  centerX: CGFloat, y: CGFloat, degrees: CGFloat
 ) {
  let attr = attributedText(text, font: font, color: color)
  let size = attr.size()
  ctx.saveGState()
  ctx.translateBy(x: centerX, y: y)
  ctx.rotate(by: degrees * .pi / 180)
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
  attr.draw(at: CGPoint(x: -size.width / 2, y: -size.height / 2))
  NSGraphicsContext.restoreGraphicsState()
  ctx.restoreGState()
 }

 private func attributedText(_ text: String, font: CTFont, color: NSColor) -> NSAttributedString {
  let fontName = CTFontCopyPostScriptName(font) as String
  let fontSize = CTFontGetSize(font)
  let nsFont = NSFont(name: fontName, size: fontSize) ?? NSFont.systemFont(ofSize: fontSize)
  return NSAttributedString(string: text, attributes: [.font: nsFont, .foregroundColor: color])
 }

 private func attributedParagraphText(
  _ text: String,
  font: CTFont,
  color: NSColor,
  lineSpacing: CGFloat,
  paragraphSpacing: CGFloat
 ) -> NSAttributedString {
  let fontName = CTFontCopyPostScriptName(font) as String
  let fontSize = CTFontGetSize(font)
  let nsFont = NSFont(name: fontName, size: fontSize) ?? NSFont.systemFont(ofSize: fontSize)
  let style = NSMutableParagraphStyle()
  style.lineBreakMode = .byWordWrapping
  style.lineSpacing = lineSpacing
  style.paragraphSpacing = paragraphSpacing
  return NSAttributedString(
   string: text,
   attributes: [.font: nsFont, .foregroundColor: color, .paragraphStyle: style]
  )
 }

 private func drawWrappedTextBlock(
  ctx: CGContext,
  text: String,
  x: CGFloat,
  pillowTop: CGFloat,
  font: CTFont,
  color: NSColor,
  maxWidth: CGFloat,
  lineSpacing: CGFloat,
  paragraphSpacing: CGFloat,
  maxPillowBottom: CGFloat,
  blockName: String? = nil
 ) -> CGFloat {
  let attr = attributedParagraphText(
   text,
   font: font,
   color: color,
   lineSpacing: lineSpacing,
   paragraphSpacing: paragraphSpacing
  )
  let availableHeight = max(0, maxPillowBottom - pillowTop)
  let measureRect = CGRect(x: 0, y: 0, width: maxWidth, height: availableHeight)
  let measured = attr.boundingRect(
   with: measureRect.size,
   options: [.usesLineFragmentOrigin, .usesFontLeading]
  ).integral
  let drawHeight = min(availableHeight, measured.height)
  let pillowRect = CGRect(x: x, y: pillowTop, width: maxWidth, height: drawHeight)

  // `measured` cannot reveal an overflow: it is bounded by the very height we
  // would compare it against, so it always comes back at or under
  // availableHeight however long the text is. The true requirement needs its own
  // measurement with the height left unbounded. (Verified: 8 repeated sentences
  // at 120pt measure 426 in a 500-tall box and 4024 unbounded.)
  //
  // This is measured separately rather than by changing `measured`, so the drawn
  // geometry is exactly what it was before any of this existed.
  let requiredHeight = attr.boundingRect(
   with: CGSize(width: maxWidth, height: CGFloat.greatestFiniteMagnitude),
   options: [.usesLineFragmentOrigin, .usesFontLeading]
  ).integral.height

  // Report even when there is no room at all. A block with zero available height was
  // dropped silently, which is the case the report exists to catch.
  if requiredHeight > 0, requiredHeight > availableHeight {
   diagnostics.recordClipped(
    block: blockName ?? "back-cover text",
    rendered: requiredHeight,
    available: availableHeight)
  }

  ctx.saveGState()
  ctx.translateBy(x: 0, y: CGFloat(geometry.totalHeight))
  ctx.scaleBy(x: 1, y: -1)
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
  attr.draw(with: pillowRect, options: [.usesLineFragmentOrigin, .usesFontLeading])
  NSGraphicsContext.restoreGraphicsState()
  ctx.restoreGState()

  return pillowTop + drawHeight
 }

 private func fitFontSize(
  text: String, maxWidth: CGFloat, maxSize: Int, minSize: Int, fontName: String
 ) -> CGFloat {
  for s in stride(from: maxSize, through: minSize, by: -2) {
   let f = CTFontCreateWithName(fontName as CFString, CGFloat(s), nil)
   if attributedText(text, font: f, color: .black).size().width <= maxWidth { return CGFloat(s) }
  }
  return CGFloat(minSize)
 }

 // ── Front Crop ─────────────────────────────────────

 func renderFrontCrop() -> CGImage? {
  guard let full = renderFullCover(includeGuides: false) else { return nil }
  return renderFrontCrop(of: full)
 }

 /// The front crop of an already-rendered wrap. Rendering the whole cover once and
 /// cropping from it is what keeps an export to a single render pass.
 func renderFrontCrop(of full: CGImage) -> CGImage? {
  let g = geometry
  let cropX: CGFloat
  let cropWidth: CGFloat
  if g.bindingType == .hc {
   if g.readingDirection == .rtl {
    cropX = 0
    cropWidth = CGFloat(g.spineLeft)
   } else {
    cropX = CGFloat(g.spineRight)
    cropWidth = CGFloat(g.totalWidth - g.spineRight)
   }
  } else {
   cropX = CGFloat(g.effectiveFrontLeft)
   cropWidth = CGFloat(g.frontWidth)
  }
  let frontHeight = CGFloat(g.trimBottom - g.trimTop)
  // `CGImage.cropping` measures y from the top of the bitmap, and so does the
  // pillow-space `trimTop`: no conversion belongs here. Both layouts are also
  // vertically symmetric, so a sign error would not show until one stopped being.
  let cropRect = CGRect(
   x: cropX,
   y: CGFloat(g.trimTop),
   width: cropWidth,
   height: frontHeight
  )
  let imageRect = CGRect(x: 0, y: 0, width: full.width, height: full.height)
  return full.cropping(to: cropRect.intersection(imageRect))
 }

 // ── Ebook Front ────────────────────────────────────

 /// The front panel at the one frame an ebook edition is allowed to be, on a
 /// ground of the spine colour. See `EbookCover` for why it pads instead of
 /// cropping: a 5 × 8 panel is narrower than 3:2, and the extra width is the
 /// band the design already prints beside the front.
 ///
 /// The crop is the trim face, not `renderFrontCrop()`, which for a hardcover
 /// runs to the outer edge of the cover and so includes the wrap. A store page
 /// shows the trimmed face or nothing.
 func renderEbookCover() -> CGImage? {
  guard let full = renderFullCover(includeGuides: false) else { return nil }
  return renderEbookCover(of: full)
 }

 /// The ebook cover built from an already-rendered wrap.
 func renderEbookCover(of full: CGImage) -> CGImage? {
  let g = geometry
  let rect = CGRect(
   x: CGFloat(g.effectiveFrontLeft), y: CGFloat(g.trimTop),
   width: CGFloat(g.frontWidth), height: CGFloat(g.trimBottom - g.trimTop)
  )
  let imageRect = CGRect(x: 0, y: 0, width: full.width, height: full.height)
  guard let front = full.cropping(to: rect.intersection(imageRect)) else { return nil }
  return EbookCover.fit(front: front, fill: resolveSpineColor().cgColor)
 }
}
