import CoreGraphics

/// The front-cover image an ebook edition ships with.
///
/// KDP publishes a size *range* (1.33–2.2 tall), not a size, so a shelf assembled
/// from books that each picked their own crop reads as a mistake. The corpus
/// settled on one frame for every title: 1600 × 2400 px, 3:2, which is exact for
/// a 6 × 9 trim and needs no resampling to look right on a store page.
///
/// The art is the book's own front panel — the same render the paperback wrap
/// prints — fitted inside that frame and filled out to it with the spine colour,
/// which is the flat band the design already carries next to the front. Nothing
/// is cropped out of the panel: a 5 × 8 panel is 0.625 wide against the frame's
/// 0.667, so the band widens; a panel wider than the frame pads top and bottom
/// instead. A crop would have cut titles that run close to the edge.
enum EbookCover {
  /// Frame every ebook cover in the corpus is built to.
  static let width = 1600
  static let height = 2400

  /// Fit `front` inside the frame, centred, on a `fill` ground.
  ///
  /// Returns a bitmap of exactly `width × height`. Integer rounding of the
  /// scaled panel can leave a single pixel of ground on the long edges; it is
  /// the same colour as the band, so it cannot be seen.
  static func fit(front: CGImage, fill: CGColor) -> CGImage? {
    let sourceWidth = CGFloat(front.width)
    let sourceHeight = CGFloat(front.height)
    guard sourceWidth > 0, sourceHeight > 0 else { return nil }

    let scale = min(CGFloat(width) / sourceWidth, CGFloat(height) / sourceHeight)
    let fittedWidth = (sourceWidth * scale).rounded()
    let fittedHeight = (sourceHeight * scale).rounded()

    guard
      let ctx = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
      )
    else { return nil }

    ctx.setFillColor(fill)
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    ctx.interpolationQuality = .high
    ctx.draw(
      front,
      in: CGRect(
        x: ((CGFloat(width) - fittedWidth) / 2).rounded(),
        y: ((CGFloat(height) - fittedHeight) / 2).rounded(),
        width: fittedWidth,
        height: fittedHeight
      )
    )
    return ctx.makeImage()
  }
}
