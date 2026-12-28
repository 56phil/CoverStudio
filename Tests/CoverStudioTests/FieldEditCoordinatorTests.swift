import XCTest

@testable import CoverStudio

/// The text fields keep a draft until the field loses focus, so Save, Export, Reload
/// and Close have to be able to commit every mounted draft first.
final class FieldEditCoordinatorTests: XCTestCase {
    func testCommitAllCallsEveryRegisteredField() {
        let coordinator = FieldEditCoordinator()
        var commits = 0
        let first = coordinator.register { commits += 1 }
        _ = coordinator.register { commits += 1 }

        coordinator.commitAll()
        XCTAssertEqual(commits, 2)

        coordinator.unregister(first)
        coordinator.commitAll()
        XCTAssertEqual(commits, 3, "an unmounted field must not be committed again")
    }
}
