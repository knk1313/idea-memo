import SwiftUI
import MacSettingsUI

enum MemoFilter {
    /// 本文に検索の語を含むメモ
    static func matching(_ memos: [Memo], query: String) -> [Memo] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return memos }
        return memos.filter { $0.body.localizedCaseInsensitiveContains(q) }
    }

    /// 一覧に並べるメモ。編集中のメモは、本文から検索の語を消しても外さない
    static func listed(_ memos: [Memo], query: String, editing id: Memo.ID?) -> [Memo] {
        let hits = Set(matching(memos, query: query).map(\.id))
        return memos.filter { hits.contains($0.id) || $0.id == id }
    }
}

struct IdeaListView: View {
    @ObservedObject var store: IdeaStore
    @State private var query = ""
    @State private var selection: Memo.ID?
    @State private var editing = false
    /// 左のチェックで選んだメモ
    @State private var checked = Set<Memo.ID>()
    /// 削除の確認待ちのメモ
    @State private var pendingDelete: [Memo] = []

    private var filtered: [Memo] { MemoFilter.matching(store.memos, query: query) }

    private var listed: [Memo] {
        MemoFilter.listed(store.memos, query: query, editing: editing ? selection : nil)
    }

    private var deleteTitle: String {
        pendingDelete.count == 1
            ? "「\(pendingDelete[0].title)」を削除しますか？"
            : "\(pendingDelete.count)件のメモを削除しますか？"
    }

    var body: some View {
        HSplitView {
            VStack(spacing: 0) {
                SearchField(placeholder: "検索", text: $query)
                    .padding(10)
                List(listed, selection: $selection) { memo in
                    MemoRow(memo: memo, isChecked: checked.contains(memo.id)) {
                        if checked.contains(memo.id) { checked.remove(memo.id) } else { checked.insert(memo.id) }
                    }
                    .tag(memo.id)
                    .contextMenu {
                        Button("本文をコピー") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(memo.body, forType: .string)
                        }
                        Button("Finderで表示") {
                            NSWorkspace.shared.activateFileViewerSelecting([store.url(of: memo)])
                        }
                        Divider()
                        Button("削除…", role: .destructive) { pendingDelete = [memo] }
                    }
                }
                .listStyle(.sidebar)
                .onDeleteCommand(perform: requestDeleteFromKeyboard)

                if !checked.isEmpty {
                    SettingsCard {
                        SettingsRow(title: "\(checked.count)件を選択中") {
                            Button(checked.count == filtered.count ? "選択を解除" : "すべて選択") {
                                if checked.count == filtered.count { checked.removeAll() }
                                else { checked = Set(filtered.map(\.id)) }
                            }
                            .buttonStyle(.settings)
                            Button("削除") {
                                pendingDelete = store.memos.filter { checked.contains($0.id) }
                            }
                            .buttonStyle(.settingsDestructive)
                        }
                    }
                    .padding(.horizontal, 10).padding(.top, 8)
                }

                SettingsCard {
                    SettingsRow(icon: "folder", title: displayPath(store.rootURL), truncation: .middle) {
                        Button("変更…") {
                            NotificationCenter.default.post(name: .changeStorage, object: nil)
                        }
                        .buttonStyle(.settings)
                    }
                    .help(store.rootURL.path)
                }
                .padding(10)
            }
            .frame(minWidth: 240, idealWidth: 290, maxWidth: 400)

            Group {
                if let id = selection, let memo = store.memos.first(where: { $0.id == id }) {
                    MemoDetailView(store: store, memo: memo, editing: $editing,
                                   onDelete: { pendingDelete = [memo] }).id(memo.id)
                } else {
                    ContentUnavailableView(store.memos.isEmpty ? "まだメモがありません" : "メモを選んでください",
                                           systemImage: "lightbulb",
                                           description: Text("⌃⌥Space か ⌘N でどこからでも書けます"))
                }
            }
            .frame(minWidth: 400, maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 700, minHeight: 480)
        .onAppear { fixSelection(in: filtered) }
        .onChange(of: store.memos) {
            checked.formIntersection(store.memos.map(\.id))
            fixSelection(in: listed)
        }
        .onChange(of: query) { fixSelection(in: filtered) }
        .onReceive(NotificationCenter.default.publisher(for: .toggleEditMode)) { _ in
            if selection != nil { editing.toggle() }
        }
        .confirmationDialog(deleteTitle,
                            isPresented: Binding(get: { !pendingDelete.isEmpty },
                                                 set: { if !$0 { pendingDelete = [] } })) {
            Button("ゴミ箱に移動", role: .destructive) {
                editing = false
                deletePending()
            }
            Button("キャンセル", role: .cancel) { pendingDelete = [] }
        } message: {
            Text("mdファイルはゴミ箱に移るので、あとからFinderで戻せます。")
        }
    }

    /// Delete キー：チェックがあればそれらを、なければ開いているメモを消す
    private func requestDeleteFromKeyboard() {
        if !checked.isEmpty {
            pendingDelete = store.memos.filter { checked.contains($0.id) }
        } else if let m = store.memos.first(where: { $0.id == selection }) {
            pendingDelete = [m]
        }
    }

    /// 確認した分をゴミ箱へ移す。移せなかったメモは一覧に残るので、理由を知らせる
    private func deletePending() {
        let ids = Set(pendingDelete.map(\.id))
        pendingDelete = []
        do {
            try store.delete(ids)
        } catch {
            let message = error.localizedDescription
            DispatchQueue.main.async {
                let alert = NSAlert()
                alert.alertStyle = .warning
                alert.messageText = "ゴミ箱に移せないメモがありました"
                alert.informativeText = message + "\n移せなかったメモは、一覧に残しています。"
                alert.runModal()
            }
        }
    }

    /// ホームフォルダーを「~」に置き換えた表示用のパス
    private func displayPath(_ url: URL) -> String {
        url.path.replacingOccurrences(of: FileManager.default.homeDirectoryForCurrentUser.path, with: "~")
    }

    private func fixSelection(in memos: [Memo]) {
        if selection == nil || !memos.contains(where: { $0.id == selection }) {
            selection = memos.first?.id
        }
    }
}

private struct MemoRow: View {
    let memo: Memo
    let isChecked: Bool
    let toggle: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            CheckCircle(isOn: isChecked, action: toggle)
                .padding(.top, 1)
            rowContent
        }
    }

    private var rowContent: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(memo.title.isEmpty ? "（無題）" : memo.title)
                .fontWeight(.semibold).lineLimit(1)
            Text(memo.createdAt, format: .relative(presentation: .named))
                .font(.caption).foregroundStyle(.tertiary)
        }
        .padding(.vertical, 3)
    }
}

enum MemoDraft {
    /// ファイルの本文が old から new に変わったあとに、編集欄に出す文を返す。
    /// 編集欄に保存前の変更がなければ new に合わせ、あれば書いた文を残す
    static func merged(draft: String, old: String, new: String, editing: Bool) -> String {
        !editing || draft == old ? new : draft
    }
}

private struct MemoDetailView: View {
    @ObservedObject var store: IdeaStore
    let memo: Memo
    @Binding var editing: Bool
    var onDelete: () -> Void
    @State private var draft = ""
    /// ほかのエディタでの変更を編集欄に入れるたびに変え、入力欄を取り消しの履歴ごと作り直す
    @State private var editorRevision = 0
    @State private var saveTask: Task<Void, Never>?
    /// 保存できなかったときの理由。出ている間、編集中の文は draft に残っている
    @State private var saveError: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                Text(memo.createdAt, format: .dateTime.year().month().day().weekday().hour().minute())
                    .lineLimit(1).fixedSize()
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Picker("", selection: $editing) {
                    Text("プレビュー").tag(false)
                    Text("編集").tag(true)
                }
                .pickerStyle(.segmented).fixedSize()
                .help("⌘E で切り替え")
                Button { NSWorkspace.shared.activateFileViewerSelecting([store.url(of: memo)]) } label: {
                    Image(systemName: "folder")
                }
                .help("Finderで表示")
                Button(action: onDelete) { Image(systemName: "trash") }
                    .help("削除（一覧で Delete キーでも）")
            }
            .buttonStyle(.settingsIcon)
            .padding(.horizontal, 20).padding(.vertical, 10)
            Divider()

            if let saveError {
                Label("保存できませんでした：\(saveError)", systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20).padding(.vertical, 8)
                Divider()
            }

            if editing {
                MemoTextView(text: $draft, font: .systemFont(ofSize: 15), focusToken: 1)
                    .id(editorRevision)
                    .frame(maxWidth: 760)
                    .padding(.horizontal, 20).padding(.vertical, 14)
                    .onChange(of: draft) { scheduleSave() }
            } else {
                ScrollView {
                    // 編集モードと文字の位置・折り返し幅をそろえる。
                    // 内側の余白は、NSTextView の lineFragmentPadding（5）と textContainerInset（高さ2）に合わせる
                    Group {
                        if memo.body.isEmpty {
                            Text("（空のメモ）").foregroundStyle(.secondary)
                                .font(.system(size: 15))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            MarkdownView(source: memo.body) { line in
                                do {
                                    try store.toggleTask(memo.id, line: line)
                                    saveError = nil
                                } catch {
                                    saveError = error.localizedDescription
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 5).padding(.vertical, 2)
                    .frame(maxWidth: 760)
                    .padding(.horizontal, 20).padding(.vertical, 14)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .onAppear { draft = memo.body }
        .onChange(of: memo.body) { old, new in
            let merged = MemoDraft.merged(draft: draft, old: old, new: new, editing: editing)
            guard merged != draft else { return }
            draft = merged
            editorRevision += 1
        }
        .onChange(of: editing) { if !editing { saveNow() } }
        .onDisappear(perform: saveOnLeave)
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(for: .milliseconds(500))
            if !Task.isCancelled { saveNow() }
        }
    }

    /// 保存できなければ、その理由を返す
    @discardableResult
    private func saveNow() -> String? {
        saveTask?.cancel()
        do {
            try store.update(memo.id, body: draft)
        } catch {
            saveError = error.localizedDescription
            return error.localizedDescription
        }
        saveError = nil
        return nil
    }

    /// 画面を離れるときに保存できなければ、書いた文が消えないようクリップボードに移して知らせる
    private func saveOnLeave() {
        guard let message = saveNow() else { return }
        let text = draft
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "メモを保存できませんでした"
            alert.informativeText = message + "\n書いた内容はクリップボードにコピーしました。"
            alert.runModal()
        }
    }
}
