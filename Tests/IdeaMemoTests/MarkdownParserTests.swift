import XCTest
@testable import IdeaMemo

/// プレビューで、コードブロックの始まりと終わりを正しく見分けるかを確かめる
final class MarkdownParserTests: XCTestCase {
    func testCodeClosedOnTheSameLineDoesNotSwallowTheRest() {
        XCTAssertEqual(MarkdownParser.parse("```npm test```\n- [ ] 結果を見る"), [
            .paragraph("```npm test```"),
            .listItem(indent: 0, marker: .task(false), text: "結果を見る", line: 1),
        ])
    }

    func testCodeBlockIsStillRead() {
        XCTAssertEqual(MarkdownParser.parse("```swift\nlet a = 1\n```\n終わり"), [
            .code(lang: "swift", text: "let a = 1"),
            .paragraph("終わり"),
        ])
        XCTAssertEqual(MarkdownParser.parse("```\n- [ ] コードの中\n```"), [
            .code(lang: "", text: "- [ ] コードの中"),
        ])
    }

    func testUnclosedCodeBlockRunsToTheEnd() {
        XCTAssertEqual(MarkdownParser.parse("```sh\nls"), [.code(lang: "sh", text: "ls")])
    }
}
