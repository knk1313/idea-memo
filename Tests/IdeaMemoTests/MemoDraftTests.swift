import XCTest
@testable import IdeaMemo

/// ほかのエディタで直した内容を、編集欄に残った古い文で上書きしないかを確かめる
@MainActor
final class MemoDraftTests: XCTestCase {
    func testDraftFollowsFileWhenNothingIsUnsaved() {
        XCTAssertEqual(MemoDraft.merged(draft: "元", old: "元", new: "外で直した", editing: true), "外で直した")
        XCTAssertEqual(MemoDraft.merged(draft: "元", old: "元", new: "外で直した", editing: false), "外で直した")
    }

    func testUnsavedTypingIsKept() {
        XCTAssertEqual(MemoDraft.merged(draft: "書きかけ", old: "元", new: "外で直した", editing: true), "書きかけ")
    }

    func testOwnSaveDoesNotChangeDraft() {
        XCTAssertEqual(MemoDraft.merged(draft: "書いた文", old: "元", new: "書いた文", editing: true), "書いた文")
        XCTAssertEqual(MemoDraft.merged(draft: "書いた文の続き", old: "元", new: "書いた文", editing: true), "書いた文の続き")
    }

    func testExternalEditSurvivesLeavingTheEditor() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("IdeaMemoTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = IdeaStore(root: root)
        let memo = try XCTUnwrap(try store.add("元"))
        try "外で直した".write(to: store.url(of: memo), atomically: true, encoding: .utf8)
        store.reload()

        let new = try XCTUnwrap(store.memos.first?.body)
        try store.update(memo.id, body: MemoDraft.merged(draft: memo.body, old: memo.body, new: new, editing: true))
        XCTAssertEqual(try String(contentsOf: store.url(of: memo), encoding: .utf8), "外で直した")
    }
}
