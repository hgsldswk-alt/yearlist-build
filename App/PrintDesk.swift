import SwiftUI
import UIKit
import YearCore

struct ShareBatch: Identifiable {
    let id = UUID()
    let urls: [URL]
}

struct SystemShare: UIViewControllerRepresentable {
    let batch: ShareBatch
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: batch.urls, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

struct PrintDesk: View {
    @EnvironmentObject private var shelf: Shelf
    @State private var options = PrintOptions()
    @State private var rendered: PrintOptions?
    @State private var pages: [PrintPage] = []
    @State private var current = 0
    @State private var issue: String?
    @State private var share: ShareBatch?
    @State private var proof = false
    @State private var retry = 0
    @State private var title = ""
    @State private var advanced = false
    private var ready: Bool { rendered == options && pages.indices.contains(current) }
    private var disclosure: String {
        let picked = shelf.book.numbered
        let photos = options.photos ? picked.filter { $0.item.photo != nil }.count : 0
        let notes = options.notes ? picked.filter { !$0.item.note.isEmpty }.count : 0
        return L("将分享 \(photos) 张照片、\(notes) 条附注",
                 "Includes \(photos) photos and \(notes) notes",
                 "写真 \(photos) 枚・メモ \(notes) 件を含む")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline) {
                    Text(shelf.book.rangeLabel).font(.headline.monospacedDigit())
                    Spacer()
                    Text(L("每页最多", "Up to per page", "1枚の上限")).font(.caption).foregroundStyle(Ink.quiet)
                }
                Picker(L("每页条数", "Items per page", "1枚の件数"), selection: $options.perPage) {
                    ForEach([10, 20, 40, 100], id: \.self) { limit in Text(String(limit)).tag(limit) }
                }.pickerStyle(.segmented).accessibilityIdentifier("print.size")
                privacy
                Text(L("包含所选年份的全部已选经历。文字较长时会提前分页。",
                       "All picked memories from the selected years. Long entries may start a new page.",
                       "選択した年のチェック済み記録がすべて入ります。長文は早めに改ページします。"))
                    .font(.footnote).foregroundStyle(Ink.quiet)
                preview
            }.padding(18).frame(maxWidth: 640).frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .page(L("回顾长图", "Review poster", "振り返り画像"))
        .toolbar { SheetClose() }
        .safeAreaInset(edge: .bottom) {
            shareBar
        }
        .navigationDestination(isPresented: $proof) {
            ProofDesk(pages: pages, current: $current)
        }
        .sheet(item: $share) { SystemShare(batch: $0) }
        .task(id: Request(options: options, retry: retry)) {
            if !ready { await render() }
        }
    }

    private var privacy: some View {
        DisclosureGroup(isExpanded: $advanced) {
            VStack(spacing: 13) {
                TextField(L("我做过的事", "Things I did", "やったこと"), text: $title)
                    .textFieldStyle(.roundedBorder).accessibilityIdentifier("print.title")
                    .onChange(of: title) { _, newTitle in
                        let short = String(newTitle.prefix(28))
                        if title != short { title = short }
                        options.headline = short
                    }
                Toggle(L("显示照片", "Show photos", "写真を表示"), isOn: $options.photos)
                    .accessibilityIdentifier("print.photos")
                Toggle(L("显示附注", "Show notes", "メモを表示"), isOn: $options.notes)
                    .accessibilityIdentifier("print.notes")
            }.padding(.top, 12)
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                Label(L("标题与隐私", "Title & privacy", "題名と公開範囲"), systemImage: "slider.horizontal.3")
                    .font(.subheadline.weight(.semibold))
                Text(disclosure).font(.footnote).foregroundStyle(Ink.quiet)
            }
        }.padding(15).paperCard()
    }

    @ViewBuilder private var preview: some View {
        if ready {
            HStack {
                Text("№ " + pages[current].numbers).font(.headline.monospacedDigit())
                    .accessibilityIdentifier("print.range")
                Spacer()
                Text("\(current + 1) / \(pages.count)").monospacedDigit()
                    .accessibilityIdentifier("print.pages")
            }
            Button { proof = true } label: {
                ZStack(alignment: .topTrailing) {
                    PrintedImage(url: pages[current].url, maximum: 2200)
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .foregroundStyle(.white).padding(12).background(.black.opacity(0.65), in: Circle())
                        .padding(8)
                }
            }.buttonStyle(.plain)
                .accessibilityLabel(L("放大校对", "Check details", "拡大表示"))
                .accessibilityIdentifier("print.proof")
        } else if let issue {
            EmptyPaper(title: L("生成失败", "Couldn’t render", "作成できません"), hint: issue)
            Button(L("重试", "Retry", "再試行")) { retry += 1 }.buttonStyle(ActionStyle())
        } else {
            ProgressView(L("正在排版…", "Laying out pages…", "作成中…"))
                .frame(maxWidth: .infinity, minHeight: 150)
        }
    }

    private var shareBar: some View {
        HStack(spacing: 10) {
            if ready && pages.count > 1 {
                PageButtons(current: $current, count: pages.count)
            }
            Button {
                share = ShareBatch(urls: pages.map(\.url))
            } label: {
                Label(L("分享全部", "Share all", "すべて共有"), systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }.buttonStyle(ActionStyle()).disabled(!ready).accessibilityIdentifier("print.share")
        }.frame(maxWidth: 640).padding(12).frame(maxWidth: .infinity).background(.regularMaterial)
    }

    private struct Request: Equatable {
        let options: PrintOptions
        let retry: Int
    }

    @MainActor private func render() async {
        let snapshot = shelf.book, disk = shelf.disk, settings = options
        rendered = nil
        issue = nil
        do {
            try await Task.sleep(nanoseconds: 200_000_000)
            let job = Task.detached(priority: .userInitiated) {
                try Poster.export(book: snapshot, disk: disk, options: settings)
            }
            let exports = try await withTaskCancellationHandler(operation: {
                try await job.value
            }, onCancel: { job.cancel() })
            try Task.checkCancellation()
            current = 0
            pages = exports
            rendered = settings
        } catch {
            if !Task.isCancelled {
                issue = L("请检查照片和剩余空间，也可关闭照片后重试。",
                          "Check photos and storage, or try with photos hidden.",
                          "写真と空き容量を確認するか、写真を非表示にして再試行してください。")
            }
        }
    }
}

struct PageButtons: View {
    @Binding var current: Int
    let count: Int
    var body: some View {
        HStack(spacing: 4) {
            Button { current -= 1 } label: {
                Image(systemName: "chevron.left").frame(width: 44, height: 48).contentShape(Rectangle())
            }
            .disabled(current <= 0).accessibilityLabel(L("上一张", "Previous", "前へ"))
            .accessibilityIdentifier("page.prev")
            Button { current += 1 } label: {
                Image(systemName: "chevron.right").frame(width: 44, height: 48).contentShape(Rectangle())
            }
            .disabled(current + 1 >= count).accessibilityLabel(L("下一张", "Next", "次へ"))
            .accessibilityIdentifier("page.next")
        }
    }
}

struct PrintedImage: View {
    let url: URL
    let maximum: Int
    @State private var picture: UIImage?
    var body: some View {
        Group {
            if let picture { Image(uiImage: picture).resizable().scaledToFit() }
            else { ProgressView().frame(maxWidth: .infinity, minHeight: 220) }
        }
        .task(id: url) {
            picture = nil
            if let data = try? Data(contentsOf: url) {
                picture = Disk.thumbnail(data, pixels: maximum)
            }
        }
    }
}

struct ProofDesk: View {
    @Environment(\.dismiss) private var dismiss
    let pages: [PrintPage]
    @Binding var current: Int
    @State private var zoom = false
    @State private var share: ShareBatch?

    var body: some View {
        GeometryReader { proxy in
            if pages.indices.contains(current) {
                ScrollView([.horizontal, .vertical]) {
                    PrintedImage(url: pages[current].url, maximum: 14000)
                        .frame(width: proxy.size.width * (zoom ? 2 : 1))
                        .onTapGesture(count: 2) { zoom.toggle() }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(pages[current].numbers)
                        .accessibilityIdentifier("proof.image")
                }.id(current)
            }
        }
        .page(L("校对", "Check details", "拡大表示"))
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { dismiss() } label: {
                    Label(L("返回", "Back", "戻る"), systemImage: "chevron.left")
                }.accessibilityIdentifier("proof.back")
            }
        }
        .safeAreaInset(edge: .bottom) {
            HStack {
                PageButtons(current: $current, count: pages.count)
                Spacer()
                Text("\(current + 1) / \(pages.count)").font(.footnote.monospacedDigit())
                Spacer()
                Button { zoom.toggle() } label: {
                    Label(L("缩放", "Zoom", "拡大・縮小"), systemImage: zoom ? "minus.magnifyingglass" : "plus.magnifyingglass")
                        .labelStyle(.iconOnly).frame(width: 44, height: 48)
                }
                Button {
                    if pages.indices.contains(current) { share = ShareBatch(urls: [pages[current].url]) }
                } label: {
                    Label(L("分享这张", "Share page", "この画像を共有"), systemImage: "square.and.arrow.up")
                        .labelStyle(.iconOnly).frame(width: 44, height: 48)
                }.accessibilityIdentifier("proof.share")
            }.padding(.horizontal, 12).background(.regularMaterial)
        }
        .sheet(item: $share) { SystemShare(batch: $0) }
    }
}
