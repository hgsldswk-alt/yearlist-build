import SwiftUI
import UniformTypeIdentifiers
import YearCore

struct ArchiveDesk: View {
    @EnvironmentObject private var shelf: Shelf
    @Environment(\.dismiss) private var dismiss
    @State private var importing = false
    @State private var candidate: Backup?
    @State private var share: ShareBatch?
    @State private var busy = false
    @State private var problem: String?
    @State private var confirming = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if !shelf.locked {
                    Caption(L("当前资料", "This device", "この端末"))
                    summary(shelf.book)
                    Button {
                        export()
                    } label: {
                        Label(L("导出完整备份", "Export backup", "バックアップを書き出す"),
                              systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                    }.buttonStyle(ActionStyle()).accessibilityIdentifier("backup.export")
                }
                Text(L("备份包含所有年份、未选条目、附注和照片副本。JSON 文件未加密，请妥善保管。上限 96 MiB。",
                       "Includes all years, unpicked entries, notes and photos. Keep the unencrypted JSON file private. Limit 96 MiB.",
                       "全年度・未選択の記録・メモ・写真を含みます。暗号化されていないJSONを安全に保管してください。上限96 MiB。"))
                    .font(.footnote).foregroundStyle(Ink.quiet)
                Divider()
                Button {
                    problem = nil
                    importing = true
                } label: {
                    Label(L("选择备份文件", "Choose backup", "ファイルを選択"),
                          systemImage: "square.and.arrow.down").frame(maxWidth: .infinity)
                }.buttonStyle(ActionStyle(primary: false)).accessibilityIdentifier("backup.choose")
                if busy { ProgressView().frame(maxWidth: .infinity) }
                if let problem { Text(problem).foregroundStyle(Ink.red) }
                if let candidate {
                    Caption(L("待恢复的资料", "Backup preview", "復元する記録"))
                    summary(candidate.book)
                    Button(L("替换本机资料…", "Replace local data…", "端末の記録を置き換える…"), role: .destructive) {
                        confirming = true
                    }.frame(minHeight: 48).accessibilityIdentifier("backup.restore")
                }
            }.disabled(busy).padding(18).frame(maxWidth: 620).frame(maxWidth: .infinity)
        }
        .page(L("备份与恢复", "Backup & restore", "バックアップと復元"))
        .toolbar { SheetClose() }
        .sheet(item: $share) { SystemShare(batch: $0) }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { outcome in
            switch outcome {
            case .success(let url): load(url)
            case .failure(let error): problem = error.localizedDescription
            }
        }
        .alert(L("用备份替换所有年份？", "Replace every year with the backup?", "全年度を置き換えますか？"),
               isPresented: $confirming) {
            Button(L("取消", "Cancel", "キャンセル"), role: .cancel) {}
            Button(L("确认恢复", "Restore", "復元"), role: .destructive) {
                if let candidate, shelf.restore(candidate) { dismiss() }
            }
        } message: {
            Text(L("本机现有记录将被替换。建议先保存当前备份。",
                   "This replaces the current records. Save a backup first.",
                   "現在の記録を置き換えます。先にバックアップを保存してください。"))
        }
    }

    private func summary(_ book: Book) -> some View {
        let total = book.items.filter(\.selected).count
        let images = book.media.count
        return VStack(alignment: .leading, spacing: 10) {
            Text(book.years.sorted().map { String($0) }.joined(separator: " · "))
                .font(.system(.title2, design: .serif).bold())
            Text(L("已选 \(total) 件，照片 \(images) 张", "\(total) picked, \(images) photos",
                   "選択 \(total) 件、写真 \(images) 枚")).font(.subheadline)
                .foregroundStyle(Ink.quiet)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(20).paperCard()
    }

    private func export() {
        let snapshot = shelf.book, disk = shelf.disk
        busy = true
        problem = nil
        Task { @MainActor in
            defer { busy = false }
            do {
                let file = try await Task.detached { try disk.package(snapshot) }.value
                share = ShareBatch(urls: [file])
            } catch { problem = failure(error) }
        }
    }

    private func load(_ url: URL) {
        busy = true
        candidate = nil
        Task { @MainActor in
            defer { busy = false }
            do {
                candidate = try await Task.detached { try Disk.unpack(url) }.value
            } catch { problem = failure(error) }
        }
    }

    private func failure(_ error: Error) -> String {
        if let reason = error as? BookError, case .tooLarge = reason {
            return L("文件超过 96 MiB，未更改记录。", "Over 96 MiB. No changes made.", "96 MiBを超えています。変更はありません。")
        }
        return L("无法读取或写入完整备份，请检查文件、照片及可用空间。原记录未变。",
                 "Check the file, its photos and free space. Original unchanged.",
                 "ファイル・写真・空き容量を確認してください。元の記録は変わりません。")
    }
}
