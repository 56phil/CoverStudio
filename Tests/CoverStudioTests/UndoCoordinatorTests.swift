import XCTest

@testable import CoverStudio

/// Text fields write to the model on every keystroke (so the preview follows typing),
/// but a burst of those writes must undo as one step.
final class UndoCoordinatorTests: XCTestCase {
    private func data(_ blurb: String) -> CoverData {
        var data = CoverData()
        data.blurb = blurb
        return data
    }

    private func makeCoordinator(_ manager: UndoManager) -> (UndoCoordinator, () -> CoverData?) {
        let coordinator = UndoCoordinator()
        coordinator.undoManager = manager
        var applied: CoverData?
        coordinator.apply = { applied = $0 }
        return (coordinator, { applied })
    }

    func testABurstFlushesAsOneStepThatRestoresItsStart() {
        let manager = UndoManager()
        let (coordinator, applied) = makeCoordinator(manager)
        var current = data("a")

        for next in ["ab", "abc", "abcd"] {
            let old = current
            current = data(next)
            coordinator.register(old: old, new: current)
        }
        coordinator.flushPendingEdit()

        XCTAssertTrue(manager.canUndo)
        manager.undo()
        XCTAssertEqual(applied()?.blurb, "a", "one undo must cross the whole burst")
        XCTAssertFalse(manager.canUndo)
    }

    func testTwoBurstsAreTwoUndoSteps() {
        let manager = UndoManager()
        let (coordinator, applied) = makeCoordinator(manager)

        coordinator.register(old: data("a"), new: data("ab"))
        coordinator.flushPendingEdit()
        // UndoManager folds registrations made in one event into one group, so let an
        // event pass — as it would between two typing bursts.
        RunLoop.current.run(until: Date().addingTimeInterval(0.02))
        coordinator.register(old: data("ab"), new: data("abc"))
        coordinator.flushPendingEdit()

        manager.undo()
        XCTAssertEqual(applied()?.blurb, "ab")
        manager.undo()
        XCTAssertEqual(applied()?.blurb, "a")
    }

    func testAnUnchangedBurstRecordsNothing() {
        let manager = UndoManager()
        let (coordinator, _) = makeCoordinator(manager)

        coordinator.register(old: data("same"), new: data("same"))
        coordinator.flushPendingEdit()

        XCTAssertFalse(manager.canUndo)
    }

    func testRedoIsAvailableImmediatelyAfterUndo() {
        let manager = UndoManager()
        let (coordinator, applied) = makeCoordinator(manager)

        coordinator.register(old: data("a"), new: data("ab"))
        coordinator.flushPendingEdit()
        manager.undo()
        manager.redo()

        XCTAssertEqual(applied()?.blurb, "ab")
    }

    func testRemoveAllActionsDropsThePendingBurst() {
        let manager = UndoManager()
        let (coordinator, _) = makeCoordinator(manager)

        coordinator.register(old: data("a"), new: data("ab"))
        coordinator.removeAllActions()
        coordinator.flushPendingEdit()

        XCTAssertFalse(manager.canUndo, "a burst from the old document must not come back")
    }

    /// The timer, not just the explicit flush, ends a burst — this is what makes undo
    /// available after the user simply stops typing.
    func testAPauseRecordsTheBurst() {
        let manager = UndoManager()
        let (coordinator, _) = makeCoordinator(manager)
        coordinator.register(old: data("a"), new: data("ab"))

        let quiet = expectation(description: "coalescing window elapsed")
        DispatchQueue.main.asyncAfter(deadline: .now() + UndoCoordinator.coalescingWindow + 0.3) {
            quiet.fulfill()
        }
        wait(for: [quiet], timeout: UndoCoordinator.coalescingWindow + 5)

        XCTAssertTrue(manager.canUndo)
    }
}
