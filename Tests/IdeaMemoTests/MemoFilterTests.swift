import XCTest
@testable import IdeaMemo

/// 検索しながら編集しているメモが、途中で別のメモに入れ替わらないかを確かめる
final class MemoFilterTests: XCTestCase {
    private func memo(_ body: String) -> Memo {
        Memo(file: "\(body).md", title: body, createdAt: Date(), updatedAt: Date(), body: body)
    }

    func testMatchingFindsMemosByBody() {
        let memos = [memo("牛乳を買う"), memo("Swift のメモ"), memo("牛乳プリン")]
        XCTAssertEqual(MemoFilter.matching(memos, query: " 牛乳 ").map(\.body), ["牛乳を買う", "牛乳プリン"])
        XCTAssertEqual(MemoFilter.matching(memos, query: "swift").map(\.body), ["Swift のメモ"])
        XCTAssertEqual(MemoFilter.matching(memos, query: " ").count, 3)
    }

    func testMemoBeingEditedStaysListedAfterTheWordIsDeleted() {
        let edited = memo("豆乳を買う")
        let memos = [memo("牛乳プリン"), edited, memo("別のメモ")]
        XCTAssertEqual(MemoFilter.listed(memos, query: "牛乳", editing: edited.id).map(\.body), ["牛乳プリン", "豆乳を買う"])
        XCTAssertEqual(MemoFilter.listed(memos, query: "牛乳", editing: nil).map(\.body), ["牛乳プリン"])
    }
}
