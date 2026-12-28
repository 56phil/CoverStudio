import XCTest

@testable import CoverStudio

final class FieldDraftTests: XCTestCase {
    func testTheModelOnlySeesOneWritePerEdit() {
        var draft = FieldDraft(text: "Old")

        draft.beginEditing()
        draft.edit("O")
        draft.edit("Ol")
        draft.edit("Old title")

        XCTAssertEqual(draft.commit(), "Old title")
        XCTAssertNil(draft.commit(), "a second commit with nothing new must not write")
    }

    func testCommittingAnUnchangedFieldWritesNothing() {
        var draft = FieldDraft(text: "Same")
        draft.beginEditing()
        draft.edit("Same ")
        draft.edit("Same")
        XCTAssertNil(draft.commit())
    }

    /// Undo, a reload, or a binding switch replaces the model text; the field follows it.
    func testTheFieldFollowsTheModelWhenItChangesUnderneath() {
        var draft = FieldDraft(text: "Paperback")
        draft.beginEditing()
        draft.syncFromModel("Hardcover")

        XCTAssertEqual(draft.draft, "Hardcover")
        XCTAssertNil(draft.commit(), "following the model is not an edit")

        draft.edit("Hardcover, edited")
        XCTAssertEqual(draft.commit(), "Hardcover, edited")
    }

    func testFocusingAgainStartsFromTheModel() {
        var draft = FieldDraft(text: "A")
        draft.beginEditing()
        draft.edit("abandoned")
        draft.syncFromModel("A")
        draft.beginEditing()

        XCTAssertEqual(draft.draft, "A")
    }
}
