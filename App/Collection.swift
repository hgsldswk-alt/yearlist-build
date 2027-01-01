import SwiftUI
import YearCore

struct NumberWall: View {
    @EnvironmentObject private var shelf: Shelf
    @Environment(\.dismiss) private var dismiss
    @State private var current = 0
    @State private var edit: Memory?
    @State private var photos = true

    var body: some View {
        let rows = shelf.book.numbered
        let count = max(1, (rows.count + 99) / 100)
        let index = min(current, count - 1)
        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(shelf.book.rangeLabel).font(.headline)
                        Text(L("点编号可修订原记录", "Tap a number to edit", "番号を押して編集"))
                            .font(.footnote).foregroundStyle(Ink.quiet)
                    }
                    Spacer()
                    Button { photos.toggle() } label: {
                        Image(systemName: photos ? "photo.fill" : "photo")
                            .frame(width: 44, height: 44).background(Ink.wash, in: Circle())
                    }.accessibilityLabel(L("切换照片", "Toggle photos", "写真を切替"))
                }
                if rows.isEmpty {
                    EmptyPaper(title: L("第一格留给你", "Your first square", "最初のひとマス"),
                               hint: L("例如「读完一本长篇小说」。回到清单勾选，编号就会亮起。",
                                       "Try “Finished a long novel”. Tick an item to fill the first square.",
                                       "例「長編小説を読み切った」。チェックすると番号がつきます。"))
                    Button(L("返回清单", "Back to list", "リストへ")) { dismiss() }.buttonStyle(ActionStyle())
                }
                if count > 1 {
                    HStack {
                        Text("\(index + 1) / \(count)").monospacedDigit()
                            .accessibilityIdentifier("wall.pages")
                        Spacer()
                        PageButtons(current: $current, count: count)
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 48, maximum: 76), spacing: 6)], spacing: 6) {
                    ForEach(0..<100, id: \.self) { offset in
                        let i = index * 100 + offset
                        if rows.indices.contains(i) {
                            tile(rows[i])
                        } else {
                            Text(String(format: "%03d", i + 1)).font(.caption.monospacedDigit())
                                .foregroundStyle(Ink.quiet).frame(maxWidth: .infinity).frame(height: 54)
                                .background(Ink.leaf, in: RoundedRectangle(cornerRadius: 10))
                                .accessibilityHidden(true)
                        }
                    }
                }
            }.padding(18).frame(maxWidth: 740).frame(maxWidth: .infinity)
        }
        .page(L("百件编号墙", "Number wall", "100の記録"))
        .toolbar { SheetClose() }
        .onChange(of: count) { _, n in current = min(current, n - 1) }
        .sheet(item: $edit) { item in
            NavigationStack { EntryEditor(record: item, fresh: false) }
        }
    }

    private func tile(_ row: Numbered) -> some View {
        Button { edit = row.item } label: {
            ZStack {
                if photos, let id = row.item.photo {
                    PhotoTile(id: id, side: 48)
                    Color.black.opacity(0.44)
                } else {
                    Ink.solid
                }
                Text(row.serial).font(.footnote.monospacedDigit().bold()).foregroundStyle(.white)
            }.frame(height: 54).clipShape(RoundedRectangle(cornerRadius: 10))
        }.buttonStyle(.plain)
            .accessibilityLabel(row.serial + " " + row.item.label(language))
            .accessibilityIdentifier("wall." + row.serial)
    }
}

struct IdeaLibrary: View {
    @EnvironmentObject private var shelf: Shelf
    @State private var text = ""
    @State private var edit: Memory?
    @State private var unused = false
    var body: some View {
        let book = shelf.book
        let rows = book.visible.filter { item in
            (!unused || !item.selected) && (text.isEmpty ||
                item.label(language).localizedCaseInsensitiveContains(text) ||
                item.note.localizedCaseInsensitiveContains(text) ||
                book.name(item.group, language).localizedCaseInsensitiveContains(text))
        }
        let order = Dictionary(uniqueKeysWithValues: book.numbered.map { ($0.id, $0.serial) })
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                Toggle(L("只看还没选的", "Unpicked only", "未選択のみ"), isOn: $unused)
                    .font(.subheadline).padding(.vertical, 12)
                Caption(L("\(rows.count) 条结果", "\(rows.count) results", "\(rows.count) 件"))
                    .accessibilityIdentifier("find.count").padding(.bottom, 12)
                if rows.isEmpty {
                    EmptyPaper(title: L("没找到这件事", "No match", "該当なし"),
                               hint: L("试试「书」或「旅行」，也可以回首页自建。",
                                       "Try “book” or “travel”, or add an entry on the main page.",
                                       "「本」「旅」を試すか、ホームで追加してください。"))
                }
                ForEach(rows) { row in
                    RecordLine(record: row, serial: order[row.id]) {
                        shelf.edit { $0.toggle(row.id) }
                    } revise: {
                        edit = row
                    }
                }
            }.padding(.horizontal, 18).padding(.bottom, 24).frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
        .searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: L("经历、兴趣或附注", "Memory, interest or note", "記録・興味・メモ"))
        .scrollDismissesKeyboard(.interactively)
        .page(L("灵感与查找", "Explore & find", "ヒントと検索"))
        .toolbar { SheetClose() }
        .sheet(item: $edit) { row in NavigationStack { EntryEditor(record: row, fresh: false) } }
    }
}

struct PasteDesk: View {
    @EnvironmentObject private var shelf: Shelf
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var group: String
    init(defaultGroup: String) {
        _group = State(initialValue: defaultGroup.isEmpty ? "g0" : defaultGroup)
    }
    private var lines: [String] { Book.lines(text) }
    private var invalid: Bool { lines.contains { $0.count > 80 } }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                Caption(String(shelf.book.active) + "   /   " +
                        L("每行一件，跳过空行，保留同名记录。", "One per line. Blanks skipped, repeats kept.",
                          "1行に1件。空行を除き、同じ名前も残します。"))
                GroupMenu(group: $group)
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $text).scrollContentBackground(.hidden)
                        .frame(minHeight: 220).accessibilityIdentifier("batch.text")
                    if text.isEmpty {
                        Text(L("第一次露营\n学会滑雪", "First camping trip\nLearned to ski", "初めてのキャンプ\nスキーを覚えた"))
                            .foregroundStyle(Ink.quiet).padding(.vertical, 8).padding(.horizontal, 5)
                            .allowsHitTesting(false)
                    }
                }.padding(12).paperCard()
                Text(L("将选入 \(lines.count) 件", "\(lines.count) entries to include", "\(lines.count) 件を選択"))
                    .font(.headline).accessibilityIdentifier("batch.count")
                if invalid {
                    Text(L("每行最多 80 字，请缩短过长的行。", "Shorten lines over 80 characters.",
                           "1行80文字以内にしてください。")).foregroundStyle(Ink.red)
                }
                ForEach(Array(lines.prefix(6).enumerated()), id: \.offset) { pair in
                    Text("\(pair.offset + 1)   " + pair.element).font(.subheadline).foregroundStyle(Ink.quiet)
                }
            }.padding(18).frame(maxWidth: 640).frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .page(L("批量添加", "Paste a list", "まとめて追加"))
        .toolbar {
            SheetClose()
            ToolbarItem(placement: .confirmationAction) {
                Button(L("加入", "Add", "追加")) {
                    if shelf.edit({ $0.appendLines(lines, group: group) }) { dismiss() }
                }.disabled(lines.isEmpty || invalid || shelf.locked).accessibilityIdentifier("batch.add")
            }
        }
    }
}
