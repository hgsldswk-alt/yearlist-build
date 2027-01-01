import SwiftUI
import YearCore

@main
struct YearListApp: App {
    @StateObject private var shelf = Shelf()
    var body: some Scene {
        WindowGroup {
            Desk().environmentObject(shelf).tint(Ink.green)
                .preferredColorScheme(testMode)
        }
    }
    private var testMode: ColorScheme? {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-YearListDark") { return .dark }
        #endif
        return nil
    }
}

enum Destination: Identifiable {
    case editor(Memory, Bool), years, wall, batch, export, library, groups, backup
    var id: String {
        switch self {
        case .editor(let m, _): return m.id.uuidString
        case .years: return "years"
        case .wall: return "wall"
        case .batch: return "batch"
        case .export: return "export"
        case .library: return "library"
        case .groups: return "groups"
        case .backup: return "backup"
        }
    }
}

struct Desk: View {
    @EnvironmentObject private var shelf: Shelf
    @State private var route: Destination?
    @State private var group = ""
    @State private var onlyPicked = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var heightClass
    private var book: Book { shelf.book }

    var body: some View {
        let rows = book.visible
        let chosen = book.numbered
        let order = Dictionary(uniqueKeysWithValues: chosen.map { ($0.id, $0.serial) })
        let visible = rows.filter { (group.isEmpty || $0.group == group) && (!onlyPicked || $0.selected) }
        let sections = Dictionary(grouping: visible, by: \.group)
        return NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    summary(chosen.count)
                    if shelf.locked {
                        Button(L("恢复备份", "Restore backup", "バックアップを復元")) { route = .backup }
                            .buttonStyle(ActionStyle())
                    }
                    filters(chosen.count)
                    if visible.isEmpty {
                        EmptyPaper(title: L("这一页还空着", "A fresh page", "まだ空白のページです"),
                                   hint: L("例如「第一次露营」。从灵感中挑一件，或写下自己的经历。",
                                           "Try “My first camping trip”. Pick a prompt or write your own.",
                                           "例えば「初めてのキャンプ」。ヒントから選ぶか、自分で書きましょう。"))
                        Button(L("看看灵感", "Browse ideas", "ヒントを見る")) {
                            onlyPicked = false
                            group = ""
                        }.buttonStyle(ActionStyle(primary: false)).padding(.top, 12)
                    }
                    ForEach(book.groups, id: \.self) { key in
                        if let records = sections[key], !records.isEmpty {
                            Section {
                                ForEach(records) { record in
                                    RecordLine(record: record, serial: order[record.id]) {
                                        shelf.edit { $0.toggle(record.id) }
                                    } revise: {
                                        route = .editor(record, false)
                                    }
                                }
                            } header: {
                                sectionLabel(key, count: records.filter(\.selected).count)
                            }
                        }
                    }
                }
                .padding(.horizontal, 18).padding(.bottom, 22).frame(maxWidth: 780)
                .frame(maxWidth: .infinity)
            }
            .page("")
            .toolbar { tools }
            .safeAreaInset(edge: .bottom, spacing: 0) { dock(chosen.count) }
        }
        .sheet(item: $route, onDismiss: {
            if !book.groups.contains(group) { group = "" }
        }) { page in
            NavigationStack {
                switch page {
                case .editor(let record, let fresh): EntryEditor(record: record, fresh: fresh)
                case .export: PrintDesk()
                case .years: Years()
                case .wall: NumberWall()
                case .library: IdeaLibrary()
                case .batch: PasteDesk(defaultGroup: group)
                case .groups: Interests()
                case .backup: ArchiveDesk()
                }
            }
            .tint(Ink.green).environmentObject(shelf).errorMessage($shelf.error)
        }
        .errorMessage(Binding(get: { route == nil ? shelf.error : nil }, set: { shelf.error = $0 }))
    }

    private func summary(_ count: Int) -> some View {
        let goal = max(1, (count + 99) / 100) * 100
        return Button {
            route = .wall
        } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    if heightClass != .compact {
                        Text(L("我做过的事", "Things I did", "やったこと")).font(.title2.bold())
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(String(count)).font(.system(size: heightClass == .compact ? 26 : 48,
                                                        weight: .semibold, design: .serif))
                            .foregroundStyle(Ink.green).monospacedDigit()
                        Text("/ \(goal)").font(.title3.monospacedDigit()).foregroundStyle(Ink.quiet)
                    }
                    if heightClass != .compact {
                        Text(count == 0 ? L("勾选做过的事，汇成一张长图", "Tick a memory to start your poster", "チェックして一枚の画像に")
                             : L("查看编号墙", "View number wall", "番号一覧を見る"))
                            .font(.subheadline).foregroundStyle(Ink.quiet)
                    }
                }
                Spacer(minLength: 0)
                if heightClass == .compact {
                    Text(L("编号墙", "Number wall", "番号一覧")).font(.subheadline)
                } else if !typeSize.isAccessibilitySize {
                    TinyWall(total: count)
                }
                Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(Ink.quiet)
            }
            .contentShape(Rectangle()).padding(.vertical, heightClass == .compact ? 5 : 15)
        }
        .buttonStyle(.plain).accessibilityIdentifier("desk.wall")
        .accessibilityLabel(L("我做过的事，查看编号墙", "Things I did, number wall", "やったこと、番号一覧"))
        .accessibilityValue("\(count) / \(goal)")
    }

    private func filters(_ total: Int) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                Button { group = ""; onlyPicked = false } label: {
                    GroupChip(title: L("全部", "All", "すべて"), active: group.isEmpty && !onlyPicked)
                }.accessibilityIdentifier("desk.all")
                Button { onlyPicked.toggle() } label: {
                    GroupChip(title: L("已选 \(total)", "Picked \(total)", "選択 \(total)"), active: onlyPicked)
                }
                .accessibilityIdentifier("desk.filter")
                .accessibilityValue(onlyPicked ? L("开启", "On", "オン") : L("关闭", "Off", "オフ"))
                ForEach(book.groups, id: \.self) { id in
                    Button { group = id } label: {
                        GroupChip(title: book.name(id, language), active: group == id)
                    }.accessibilityIdentifier("group." + id)
                }
            }.buttonStyle(.plain)
        }
    }

    private func sectionLabel(_ id: String, count: Int) -> some View {
        HStack(spacing: 8) {
            Image(systemName: Ink.icon(id)).foregroundStyle(Ink.red)
            Text(book.name(id, language)).font(.headline)
            Spacer()
            Text(L("已选 \(count)", "\(count) picked", "選択 \(count)")).font(.caption.monospacedDigit())
                .foregroundStyle(Ink.quiet)
        }.padding(.top, 18).padding(.bottom, 9)
    }

    @ToolbarContentBuilder private var tools: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button { route = .years } label: {
                HStack(spacing: 5) {
                    Image(systemName: "calendar")
                    Text(book.included.count > 1 ? "\(book.active) +\(book.included.count - 1)" : String(book.active))
                        .font(.headline.monospacedDigit())
                    Image(systemName: "chevron.down").font(.caption.bold())
                }
            }.accessibilityIdentifier("desk.years")
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button { route = .library } label: {
                Label(L("查找灵感", "Search ideas", "ヒントを検索"), systemImage: "magnifyingglass")
            }.accessibilityIdentifier("desk.find")
            Menu {
                Button(L("批量添加", "Paste a list", "まとめて追加"), systemImage: "text.badge.plus") { route = .batch }
                    .accessibilityIdentifier("menu.batch")
                Button(L("管理兴趣", "Edit interests", "興味を編集"), systemImage: "square.grid.2x2") { route = .groups }
                    .accessibilityIdentifier("menu.groups")
                Button(L("备份与恢复", "Backup & restore", "バックアップと復元"), systemImage: "archivebox") { route = .backup }
                    .accessibilityIdentifier("menu.backup")
            } label: { Label(L("更多", "More", "その他"), systemImage: "ellipsis.circle") }
            .accessibilityIdentifier("desk.more")
        }
    }

    private func dock(_ count: Int) -> some View {
        HStack(spacing: 5) {
            Button { shelf.undo() } label: {
                Label(L("撤销", "Undo", "元に戻す"), systemImage: "arrow.uturn.backward")
                    .labelStyle(.iconOnly).frame(width: 44, height: 48)
            }.disabled(shelf.previous == nil).accessibilityIdentifier("desk.undo")
            Spacer(minLength: 0)
            Button {
                let item = Memory(year: book.active, group: group.isEmpty ? "g0" : group)
                route = .editor(item, true)
            } label: {
                ViewThatFits(in: .horizontal) {
                    Label(L("写一件", "Add", "書く"), systemImage: "plus").fixedSize()
                    Image(systemName: "plus").accessibilityLabel(L("写一件", "Add", "書く"))
                }
            }
            .buttonStyle(ActionStyle(primary: false)).disabled(shelf.locked).accessibilityIdentifier("desk.add")
            Button { route = .export } label: {
                Text(L("生成长图", "Make poster", "画像作成"))
                    .frame(minWidth: 80)
            }
            .buttonStyle(ActionStyle()).layoutPriority(1)
            .disabled(count == 0 || shelf.locked).accessibilityIdentifier("desk.export")
        }
        .padding(.horizontal, 12).padding(.vertical, 9).frame(maxWidth: 780)
        .frame(maxWidth: .infinity).background(.regularMaterial)
        .overlay(alignment: .top) { Divider() }
    }
}

struct RecordLine: View {
    let record: Memory
    let serial: String?
    let pick: () -> Void
    let revise: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: pick) {
                HStack(spacing: 11) {
                    Image(systemName: record.selected ? "checkmark.circle.fill" : "circle")
                        .font(.title2).foregroundStyle(record.selected ? Ink.green : Ink.quiet)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(record.label(language)).font(.body.weight(record.selected ? .medium : .regular))
                            .multilineTextAlignment(.leading).foregroundStyle(Ink.type)
                        if let serial {
                            Text("№ \(serial)   ·   \(String(record.year))")
                                .font(.caption.monospacedDigit().weight(.medium)).foregroundStyle(Ink.green)
                        }
                    }
                    Spacer(minLength: 4)
                    if let id = record.photo { PhotoTile(id: id, side: 40) }
                }
                .padding(.leading, 13).padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading).frame(minHeight: 56)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("pick." + record.key)
            .accessibilityValue(record.selected ? L("已选", "Picked", "選択済み") : L("未选", "Not picked", "未選択"))
            Button(action: revise) {
                Image(systemName: "pencil").foregroundStyle(Ink.quiet)
                    .frame(width: 46, height: 50).contentShape(Rectangle())
            }
            .accessibilityLabel(L("编辑", "Edit", "編集") + " " + record.label(language))
            .accessibilityIdentifier("edit." + record.key)
        }
        .buttonStyle(.plain)
        .background(record.selected ? Ink.wash : Ink.leaf, in: RoundedRectangle(cornerRadius: 14))
        .padding(.bottom, 5)
    }
}
