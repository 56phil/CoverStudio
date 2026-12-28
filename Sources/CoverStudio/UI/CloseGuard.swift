import AppKit
import SwiftUI

/// Asks every window whether it may close, so unsaved edits are not lost to the close
/// button or to ⌘Q. SwiftUI has no close hook, so a window-delegate proxy intercepts
/// `windowShouldClose` and forwards everything else to the delegate SwiftUI installed.
final class CloseGuardRegistry {
    static let shared = CloseGuardRegistry()

    private var guards: [UUID: () -> Bool] = [:]

    func add(_ shouldClose: @escaping () -> Bool) -> UUID {
        let token = UUID()
        guards[token] = shouldClose
        return token
    }

    func remove(_ token: UUID) {
        guards.removeValue(forKey: token)
    }

    /// True when every registered window allowed the close.
    func confirmAll() -> Bool {
        for shouldClose in guards.values where !shouldClose() {
            return false
        }
        return true
    }
}

/// Backs the application's quit path.
final class CoverStudioAppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminate(
        _ sender: NSApplication
    ) -> NSApplication.TerminateReply {
        CloseGuardRegistry.shared.confirmAll() ? .terminateNow : .terminateCancel
    }
}

struct WindowCloseGuard: NSViewRepresentable {
    /// Asked before the window closes; false keeps it open.
    let shouldClose: () -> Bool

    func makeCoordinator() -> Coordinator {
        let coordinator = Coordinator()
        coordinator.shouldClose = shouldClose
        return coordinator
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let coordinator = context.coordinator
        coordinator.shouldClose = shouldClose
        // The view has no window until it joins the hierarchy.
        DispatchQueue.main.async { [weak view] in
            guard let window = view?.window else { return }
            coordinator.install(on: window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.shouldClose = shouldClose
        // SwiftUI can reset the window's delegate; take it back when that happens.
        if let window = nsView.window,
            context.coordinator.window !== window || window.delegate !== context.coordinator
        {
            context.coordinator.install(on: window)
        }
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.uninstall()
    }

    final class Coordinator: NSObject, NSWindowDelegate {
        var shouldClose: () -> Bool = { true }
        private(set) weak var window: NSWindow?
        private weak var forwarding: NSWindowDelegate?
        private var token: UUID?

        func install(on window: NSWindow) {
            if self.window === window, token != nil, window.delegate === self { return }
            uninstall()
            self.window = window
            forwarding = window.delegate
            window.delegate = self
            token = CloseGuardRegistry.shared.add { [weak self] in self?.confirm() ?? true }
        }

        func confirm() -> Bool {
            guard shouldClose() else { return false }
            guard let window, let forwarding else { return true }
            return forwarding.windowShouldClose?(window) ?? true
        }

        func windowShouldClose(_ sender: NSWindow) -> Bool {
            confirm()
        }

        func uninstall() {
            if let token {
                CloseGuardRegistry.shared.remove(token)
            }
            token = nil
            if let window, window.delegate === self {
                window.delegate = forwarding
            }
            window = nil
            forwarding = nil
        }

        // SwiftUI's own delegate keeps receiving everything this proxy does not handle.
        override func responds(to selector: Selector!) -> Bool {
            if super.responds(to: selector) { return true }
            return forwarding?.responds(to: selector) ?? false
        }

        override func forwardingTarget(for selector: Selector!) -> Any? {
            if forwarding?.responds(to: selector) == true { return forwarding }
            return super.forwardingTarget(for: selector)
        }
    }
}
