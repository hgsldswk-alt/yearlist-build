import SwiftUI
import PhotosUI
import YearCore

struct GroupMenu: View {
    @EnvironmentObject private var shelf: Shelf
    @Binding var group: String
    var body: some View {
        Menu {
            Picker(L("兴趣", "Interest", "興味"), selection: $group) {
                ForEach(shelf.book.groups, id: \.self) { key in
                    Label(shelf.book.name(key, language), systemImage: Ink.icon(key)).tag(key)
                }
            }
        } label: {
            HStack {
                Label(shelf.book.name(group, language), systemImage: Ink.icon(group)).font(.headline)
                Spacer()
                Image(systemName: "chevron.up.chevron.down").font(.footnote)
            }
            .foregroundStyle(Ink.green).padding(16).paperCard()
        }.accessibilityIdentifier("entry.group")
    }
}

struct EntryEditor: View {
    @EnvironmentObject private var shelf: Shelf
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Memory
    @State private var title: String
    @State private var selection: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var preview: UIImage?
    @State private var loading = false
    @State private var problem: String?
    @State private var confirmRemoval = false
    let fresh: Bool

    init(record: Memory, fresh: Bool) {
        self.fresh = fresh
        _draft = State(initialValue: record)
        _title = State(initialValue: record.label(language))
    }

    private var trimmed: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Caption(String(draft.year) + "   /   " + L("兴趣", "Interest", "興味"))
                GroupMenu(group: $draft.group)
                VStack(alignment: .leading, spacing: 14) {
                    TextField(L("例如，第一次独自旅行", "My first solo trip", "初めての一人旅"),
                              text: $title, axis: .vertical)
                        .lineLimit(1...5).font(.title3.weight(.semibold))
                        .accessibilityIdentifier("entry.title")
                    Divider()
                    TextField(L("记下一点细节（可选）", "A detail to remember (optional)", "ひとこと（任意）"),
                              text: $draft.note, axis: .vertical)
                        .lineLimit(2...8).accessibilityIdentifier("entry.note")
                    Text(L("标题 \(title.count)/80  ·  附注 \(draft.note.count)/160",
                           "Title \(title.count)/80  ·  Note \(draft.note.count)/160",
                           "題名 \(title.count)/80  ·  メモ \(draft.note.count)/160"))
                        .font(.caption.monospacedDigit()).foregroundStyle(overLimit ? Ink.red : Ink.quiet)
                }.padding(16).paperCard()

                Toggle(L("选入回顾", "Include in review", "振り返りに含める"), isOn: $draft.selected)
                    .font(.headline).padding(16).paperCard().accessibilityIdentifier("entry.include")

                if let image = preview {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 300)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .accessibilityLabel(L("已配照片", "Attached photo", "添付写真"))
                        .accessibilityIdentifier("entry.preview")
                }
                HStack {
                    PhotosPicker(selection: $selection, matching: .images) {
                        Label(hasPhoto ? L("更换照片", "Replace photo", "写真を変更") : L("配一张照片", "Add a photo", "写真を追加"),
                              systemImage: "photo.badge.plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(ActionStyle(primary: false))
                    .accessibilityIdentifier("entry.photo")
                    .disabled(loading)
                    if loading { ProgressView() }
                    if hasPhoto {
                        Button(role: .destructive) {
                            photoData = nil
                            preview = nil
                            draft.photo = nil
                            selection = nil
                        } label: {
                            Label(L("移除照片", "Remove photo", "写真を外す"), systemImage: "trash")
                                .labelStyle(.iconOnly).frame(width: 48, height: 48)
                        }.disabled(loading)
                    }
                }
                if let problem { Text(problem).font(.footnote).foregroundStyle(Ink.red) }
                if !fresh && draft.prompt == nil {
                    Button(L("删除这件事", "Delete entry", "この記録を削除"), role: .destructive) {
                        confirmRemoval = true
                    }.frame(minHeight: 48)
                }
                if let i = draft.prompt, title != Catalog.prompts[i].text(language) {
                    Button(L("恢复启发原文", "Reset prompt", "ヒントの原文に戻す")) {
                        title = Catalog.prompts[i].text(language)
                    }.frame(minHeight: 44)
                }
            }.padding(18).frame(maxWidth: 640).frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .page(fresh ? L("写一件事", "New memory", "新しい記録") : L("编辑经历", "Edit memory", "記録を編集"))
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(L("取消", "Cancel", "キャンセル")) { dismiss() }.accessibilityIdentifier("entry.cancel")
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(L("保存", "Save", "保存")) { save() }
                    .disabled(trimmed.isEmpty || overLimit || loading || shelf.locked)
                    .accessibilityIdentifier("entry.save")
            }
        }
        .confirmationDialog(L("删除这件事？", "Delete this memory?", "記録を削除しますか？"),
                            isPresented: $confirmRemoval, titleVisibility: .visible) {
            Button(L("删除", "Delete", "削除"), role: .destructive) {
                if shelf.edit({ book in book.items.removeAll { $0.id == draft.id } }) { dismiss() }
            }
        }
        .onAppear {
            if preview == nil, let id = draft.photo {
                preview = shelf.disk.image(id, pixels: 720)
            }
        }
        .task(id: selection) {
            guard let item = selection else { return }
            loading = true
            problem = nil
            defer { loading = false }
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else { throw BookError.invalid }
                let compressed = try await Task.detached(priority: .userInitiated) { try Disk.jpeg(data) }.value
                try Task.checkCancellation()
                photoData = compressed
                preview = UIImage(data: compressed)
                draft.selected = true
            } catch {
                problem = L("未能载入照片，请重选。", "Couldn’t load photo. Choose another.", "写真を読み込めません。選び直してください。")
                selection = nil
            }
        }
    }

    private var overLimit: Bool { title.count > 80 || draft.note.count > 160 }
    private var hasPhoto: Bool { photoData != nil || draft.photo != nil }

    private func save() {
        var value = draft
        if let i = value.prompt, trimmed == Catalog.prompts[i].text(language) { value.title = "" }
        else { value.title = trimmed }
        if let data = photoData {
            do { value.photo = try shelf.disk.storeImage(data) }
            catch {
                problem = L("照片未保存，请检查空间。", "Photo not saved. Check storage.", "写真を保存できません。空き容量をご確認ください。")
                return
            }
        }
        if shelf.edit({ $0.upsert(value) }) { dismiss() }
    }
}
