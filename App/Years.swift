import SwiftUI
import YearCore

struct Years: View {
    @EnvironmentObject private var shelf: Shelf
    @Environment(\.dismiss) private var dismiss
    @State private var year = Book.defaultYear() + 1
    private var book: Book { shelf.book }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Caption(L("点年份切换清单。右侧勾选其他年份，合并回顾。",
                          "Tap a year to work on it. Tick other years to include them in the same review.",
                          "年を押して切り替え、右のチェックで他の年も振り返りに含めます。"))
                ForEach(book.years.sorted(by: >), id: \.self) { y in
                    yearLine(y)
                }
                Caption(L("新年份从空白勾选开始，原记录保留。", "Start a fresh year. All previous years are kept.",
                          "新しい年は未選択から。過去の記録は残ります。"))
                VStack(spacing: 14) {
                    Stepper(value: $year, in: 1900...2200) {
                        Text(String(year)).font(.title2.monospacedDigit().bold())
                    }
                    Button {
                        if shelf.edit({ $0.open(year) }) { dismiss() }
                    } label: {
                        Text(book.years.contains(year) ? L("切换年份", "Open year", "年を開く") :
                             L("新建年份", "Start year", "新しい年を作成"))
                            .frame(maxWidth: .infinity)
                    }.buttonStyle(ActionStyle(primary: false)).accessibilityIdentifier("years.create")
                }.padding(16).paperCard()
                Text(book.rangeLabel).font(.headline.monospacedDigit()).accessibilityIdentifier("years.range")
            }.padding(18).frame(maxWidth: 640).frame(maxWidth: .infinity)
        }
        .page(L("年份与合并", "Years & collections", "年とまとめ方"))
        .toolbar { SheetClose() }
        .onAppear { year = min(2200, book.active + 1) }
    }

    private func yearLine(_ y: Int) -> some View {
        let count = book.items.filter { $0.year == y && $0.selected }.count
        let active = book.active == y
        let included = book.included.contains(y)
        return HStack(spacing: 6) {
            Button {
                if shelf.edit({ $0.open(y) }) { dismiss() }
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(String(y)).font(.system(.title, design: .serif).weight(.semibold))
                    Text(L("\(count) 件", "\(count) memories", "\(count) 件"))
                        .font(.subheadline).foregroundStyle(Ink.quiet)
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.accessibilityIdentifier("years.open." + String(y))
            if active {
                Text(L("正在编辑", "Active", "編集中")).font(.footnote.weight(.medium))
            }
            Button { shelf.edit { $0.include(y) } } label: {
                Image(systemName: included ? "checkmark.square.fill" : "square")
                    .font(.title2).frame(width: 48, height: 48)
            }
            .accessibilityLabel(L("合并", "Include", "まとめる") + " " + String(y))
            .accessibilityValue(included ? L("已选", "Included", "選択済み") : L("未选", "Excluded", "未選択"))
            .accessibilityIdentifier("years.include." + String(y)).disabled(active)
        }.buttonStyle(.plain).foregroundStyle(Ink.green).padding(16)
        .background(active ? Ink.wash : Ink.leaf, in: RoundedRectangle(cornerRadius: 18))
    }
}

struct Interests: View {
    @EnvironmentObject private var shelf: Shelf
    @State private var name = ""
    @State private var editing: String?
    @FocusState private var focus: Bool

    private var normalized: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var duplicate: Bool {
        shelf.book.groups.contains { $0 != editing &&
            shelf.book.name($0, language).localizedCaseInsensitiveCompare(normalized) == .orderedSame }
    }
    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Caption(L("分组名称及顺序适用于所有年份和出图。", "Names and order apply to all years and posters.",
                              "名前と順序はすべての年と画像に反映されます。")).id("top")
                    HStack {
                        TextField(L("新的兴趣，例如观鸟", "New interest, e.g. Birds", "例：野鳥観察"), text: $name)
                            .focused($focus).accessibilityIdentifier("groups.name")
                        if editing != nil {
                            Button { name = ""; editing = nil; focus = false } label: {
                                Image(systemName: "xmark.circle").frame(width: 44, height: 44)
                            }.accessibilityLabel(L("取消", "Cancel", "キャンセル"))
                        }
                        Button(editing == nil ? L("新增", "Add", "追加") : L("保存", "Save", "保存")) {
                            if shelf.edit({ book in
                                if let key = editing { book.names[key] = normalized }
                                else { book.addGroup(normalized) }
                            }) {
                                name = ""
                                editing = nil
                                focus = false
                            }
                        }.buttonStyle(ActionStyle()).disabled(normalized.isEmpty || normalized.count > 24 || duplicate)
                        .accessibilityIdentifier("groups.save")
                    }.padding(10).paperCard()
                    if normalized.count > 24 || duplicate {
                        Text(L("名称不可重复，最多 24 字。", "Use a unique name of up to 24 characters.",
                               "重複しない名前を24文字以内で入力してください。")).font(.footnote).foregroundStyle(Ink.red)
                    }
                    ForEach(shelf.book.groups, id: \.self) { key in
                        HStack(spacing: 2) {
                            Button {
                                name = shelf.book.name(key, language)
                                editing = key
                                scroll.scrollTo("top", anchor: .top)
                                focus = true
                            } label: {
                                Label(shelf.book.name(key, language), systemImage: Ink.icon(key))
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .frame(minHeight: 50).contentShape(Rectangle())
                            }
                            shift(key, delta: -1)
                            shift(key, delta: 1)
                        }.padding(.horizontal, 13).padding(.vertical, 3).paperCard()
                    }
                }.padding(18).frame(maxWidth: 640).frame(maxWidth: .infinity)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .page(L("管理兴趣", "Edit interests", "興味を編集")).toolbar { SheetClose() }
    }

    private func shift(_ key: String, delta: Int) -> some View {
        let keys = shelf.book.groups
        let index = keys.firstIndex(of: key) ?? 0
        return Button {
            shelf.edit { book in
                if let i = book.groups.firstIndex(of: key), book.groups.indices.contains(i + delta) {
                    book.groups.swapAt(i, i + delta)
                }
            }
        } label: {
            Image(systemName: delta < 0 ? "arrow.up" : "arrow.down").frame(width: 44, height: 48)
        }.disabled(!keys.indices.contains(index + delta))
            .accessibilityLabel(delta < 0 ? L("上移", "Move up", "上へ") : L("下移", "Move down", "下へ"))
    }
}
