import AppKit
import XCTest

@testable import CoverStudio

final class CloseGuardTests: XCTestCase {
    func testEveryGuardMustAgree() {
        let registry = CloseGuardRegistry()
        _ = registry.add { true }
        let refusing = registry.add { false }

        XCTAssertFalse(registry.confirmAll())

        registry.remove(refusing)
        XCTAssertTrue(registry.confirmAll())
    }

    /// The proxy answers the close with the window's guard and puts SwiftUI's own
    /// delegate back when it is torn down.
    func testProxyRefusesTheCloseAndRestoresTheDelegate() {
        _ = NSApplication.shared
        let window = makeWindow()
        let original = RecordingDelegate(closes: true)
        window.delegate = original

        let coordinator = WindowCloseGuard(shouldClose: { false }).makeCoordinator()
        coordinator.install(on: window)

        XCTAssertFalse(
            window.delegate?.windowShouldClose?(window) ?? true,
            "An unsaved document must keep the window open")
        XCTAssertFalse(CloseGuardRegistry.shared.confirmAll(), "Quit must ask the same question")

        coordinator.uninstall()

        XCTAssertTrue(window.delegate === original)
    }

    func testTheOriginalDelegateStillDecidesWhenTheGuardAllows() {
        _ = NSApplication.shared
        let window = makeWindow()
        let original = RecordingDelegate(closes: false)
        window.delegate = original

        let coordinator = WindowCloseGuard(shouldClose: { true }).makeCoordinator()
        coordinator.install(on: window)

        XCTAssertFalse(
            window.delegate?.windowShouldClose?(window) ?? true,
            "A delegate that refuses the close must still be heard")
        coordinator.uninstall()
    }

    private func makeWindow() -> NSWindow {
        NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 200),
            styleMask: [.titled], backing: .buffered, defer: true)
    }

    private final class RecordingDelegate: NSObject, NSWindowDelegate {
        let closes: Bool
        init(closes: Bool) { self.closes = closes }
        func windowShouldClose(_ sender: NSWindow) -> Bool { closes }
    }
}
