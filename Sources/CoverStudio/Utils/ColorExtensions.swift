import AppKit

extension NSColor {
    /// Parses `#rrggbb` or `rrggbb`.
    ///
    /// Anything else becomes black: a cover must still draw, and `Validation` reports
    /// a malformed colour before it gets here. The old parser accepted any digit count,
    /// so `#1234` silently became a different colour and `#GGGGGG` became black with no
    /// diagnostic at all.
    convenience init(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespaces).uppercased()
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let rgb = UInt64(value, radix: 16) else {
            self.init(red: 0, green: 0, blue: 0, alpha: 1)
            return
        }
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1.0
        )
    }

    var hexString: String {
        guard let rgb = usingColorSpace(.sRGB) else { return "#000000" }
        func channel(_ component: CGFloat) -> Int {
            Int((min(max(component, 0), 1) * 255).rounded())
        }
        return String(
            format: "#%02x%02x%02x",
            channel(rgb.redComponent), channel(rgb.greenComponent), channel(rgb.blueComponent))
    }
}
