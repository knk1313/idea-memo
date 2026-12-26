import XCTest
@testable import IdeaMemo

/// 保存に失敗したとき、メモが保存できたことにならないかを確かめる
@MainActor
final class StoreTests: XCTestCase {
    private var root: URL!
    private let fm = FileManager.default

    override func setUp() async throws {
        root = fm.temporaryDirectory.appendingPathComponent("IdeaMemoTests-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? fm.removeItem(at: root)
    }

    /// notes/ の場所に普通のファイルを置き、中に md を書けなくする（root で動かしても失敗する）
    private func blockNotes(_ store: IdeaStore) throws {
        try fm.removeItem(at: store.notesURL)
        try Data("not a folder".utf8).write(to: store.notesURL)
    }

    private func unblockNotes(_ store: IdeaStore) throws {
        try fm.removeItem(at: store.notesURL)
        try fm.createDirectory(at: store.notesURL, withIntermediateDirectories: true)
    }

    func testAddWritesFileAndKeepsItAfterReload() throws {
        let store = IdeaStore(root: root)
        let memo = try XCTUnwrap(try store.add("# 買い物\n- 牛乳"))

        XCTAssertEqual(try String(contentsOf: store.url(of: memo), encoding: .utf8), "# 買い物\n- 牛乳")
        store.reload()
        XCTAssertEqual(store.memos.map(\.id), [memo.id])
        XCTAssertEqual(IdeaStore(root: root).memos.map(\.body), ["# 買い物\n- 牛乳"])
    }

    func testAddThrowsAndDoesNotListMemoWhenWriteFails() throws {
        let store = IdeaStore(root: root)
        try blockNotes(store)

        XCTAssertThrowsError(try store.add("消えてほしくないメモ"))
        XCTAssertTrue(store.memos.isEmpty)

        // 書けるようになっても、保存できなかったメモが index.json に残って幽霊にならない
        try unblockNotes(store)
        store.reload()
        XCTAssertTrue(store.memos.isEmpty)
    }

    func testAddRecreatesNotesFolderDeletedOutside() throws {
        let store = IdeaStore(root: root)
        try fm.removeItem(at: store.notesURL)

        let memo = try XCTUnwrap(try store.add("フォルダが消えていても保存する"))
        XCTAssertTrue(fm.fileExists(atPath: store.url(of: memo).path))
    }

    func testUpdateThrowsAndKeepsOldBodyWhenWriteFails() throws {
        let store = IdeaStore(root: root)
        let memo = try XCTUnwrap(try store.add("元の本文"))
        try blockNotes(store)

        XCTAssertThrowsError(try store.update(memo.id, body: "新しい本文"))
        XCTAssertEqual(store.memos.first?.body, "元の本文")
    }

    func testToggleTaskThrowsWhenWriteFails() throws {
        let store = IdeaStore(root: root)
        let memo = try XCTUnwrap(try store.add("- [ ] やること"))
        try blockNotes(store)

        XCTAssertThrowsError(try store.toggleTask(memo.id, line: 0))
        XCTAssertEqual(store.memos.first?.body, "- [ ] やること")
    }

    func testToggleTaskChangesOnlyTheMarkAtTheStartOfTheLine() throws {
        let store = IdeaStore(root: root)
        let memo = try XCTUnwrap(try store.add("- [x] 記法 [ ] を試す\n  * [ ] 配列 a[x] を直す"))

        try store.toggleTask(memo.id, line: 0)
        try store.toggleTask(memo.id, line: 1)
        XCTAssertEqual(store.memos.first?.body, "- [ ] 記法 [ ] を試す\n  * [x] 配列 a[x] を直す")

        try store.toggleTask(memo.id, line: 0)
        try store.toggleTask(memo.id, line: 1)
        XCTAssertEqual(store.memos.first?.body, "- [x] 記法 [ ] を試す\n  * [ ] 配列 a[x] を直す")
    }

    func testDeleteKeepsMemoThatCouldNotBeMovedToTrash() throws {
        var locked = Set<String>()
        let store = IdeaStore(root: root, trash: { file in
            if locked.contains(file.lastPathComponent) { throw CocoaError(.featureUnsupported) }
            try FileManager.default.removeItem(at: file)
        })
        let kept = try XCTUnwrap(try store.add("ゴミ箱に移せないメモ"))
        let gone = try XCTUnwrap(try store.add("消せるメモ"))
        locked = [kept.file]

        XCTAssertThrowsError(try store.delete([kept.id, gone.id]))
        XCTAssertEqual(store.memos.map(\.id), [kept.id])
        store.reload()
        XCTAssertEqual(store.memos.map(\.id), [kept.id])
    }

    func testDeleteAcceptsMemoAlreadyRemovedOutside() throws {
        let store = IdeaStore(root: root)
        let memo = try XCTUnwrap(try store.add("Finder で先に消したメモ"))
        try fm.removeItem(at: store.url(of: memo))

        XCTAssertNoThrow(try store.delete([memo.id]))
        XCTAssertTrue(store.memos.isEmpty)
    }

    func testLegacyMigrationIsRetriedAfterWriteFails() throws {
        let legacy = root.appendingPathComponent("ideas.json")
        try Data(#"[{"id":"\#(UUID().uuidString)","text":"昔のメモ","createdAt":"2025-01-01T00:00:00Z"}]"#.utf8)
            .write(to: legacy)
        let notes = root.appendingPathComponent("notes")
        try Data("not a folder".utf8).write(to: notes)

        // 書けない間は ideas.json を残し、index.json も作らない
        let failed = IdeaStore(root: root)
        XCTAssertTrue(failed.memos.isEmpty)
        XCTAssertTrue(fm.fileExists(atPath: legacy.path))
        XCTAssertFalse(fm.fileExists(atPath: failed.indexURL.path))

        // 書けるようになった次の起動で移せる
        try fm.removeItem(at: notes)
        let retried = IdeaStore(root: root)
        XCTAssertEqual(retried.memos.map(\.body), ["昔のメモ"])
        XCTAssertFalse(fm.fileExists(atPath: legacy.path))
    }
}
