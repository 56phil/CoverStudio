import AppKit
import XCTest

@testable import CoverStudio

final class KeyboardHandlerTests: XCTestCase {
    /// AppKit keeps a local monitor's closure alive, so the handler must remove its
    /// monitor explicitly; the coordinator used to be retained by that closure and
    /// `deinit` never ran.
    func testTearDownRemovesTheMonitor() {
        let coordinator = KeyboardHandler.Coordinator()
        coordinator.monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { $0 }
        XCTAssertNotNil(coordinator.monitor)

        coordinator.tearDown()

        XCTAssertNil(coordinator.monitor)
    }

    /// Two windows install two monitors. Only the one whose window received the key
    /// may act, or Cmd+G toggled the guides once per open window.
    func testOnlyTheKeyWindowsEventsAreAccepted() {
        _ = NSApplication.shared
        let window = makeWindow()
        let otherWindow = makeWindow()
        let view = NSView()
        window.contentView = view

        let coordinator = KeyboardHandler.Coordinator()
        coordinator.view = view

        XCTAssertTrue(coordinator.accepts(window))
        XCTAssertFalse(coordinator.accepts(otherWindow))
        XCTAssertFalse(coordinator.accepts(nil))
    }

    private func makeWindow() -> NSWindow {
        NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 200),
            styleMask: [.titled], backing: .buffered, defer: true)
    }
}
