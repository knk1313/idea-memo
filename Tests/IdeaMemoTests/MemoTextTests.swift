import XCTest
@testable import IdeaMemo

/// メモの1行目から、一覧に出すタイトルを作れるかを確かめる
final class MemoTextTests: XCTestCase {
    func testNumbersAndSignsAtTheStartAreKept() {
        XCTAssertEqual(MemoText.title(of: "3.5万円までで椅子を探す"), "3.5万円までで椅子を探す")
        XCTAssertEqual(MemoText.title(of: "2026.12.25 の打ち合わせ"), "2026.12.25 の打ち合わせ")
        XCTAssertEqual(MemoText.title(of: "-5度の日の服"), "-5度の日の服")
        XCTAssertEqual(MemoText.title(of: "**太字**で始まる行"), "**太字**で始まる行")
    }

    func testMarkdownMarksAreRemoved() {
        XCTAssertEqual(MemoText.title(of: "# 買い物"), "買い物")
        XCTAssertEqual(MemoText.title(of: "> 引用"), "引用")
        XCTAssertEqual(MemoText.title(of: "- 牛乳"), "牛乳")
        XCTAssertEqual(MemoText.title(of: "- [ ] 牛乳"), "牛乳")
        XCTAssertEqual(MemoText.title(of: "* [x] 牛乳"), "牛乳")
        XCTAssertEqual(MemoText.title(of: "1. 牛乳"), "牛乳")
    }

    func testLinesWithOnlyMarksAreSkipped() {
        XCTAssertEqual(MemoText.title(of: "#\n-\n- [ ]\n1.\n本題"), "本題")
        XCTAssertEqual(MemoText.title(of: "-"), "")
    }
}
