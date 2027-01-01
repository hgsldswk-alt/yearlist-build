import SwiftUI
import YearCore

enum Ink {
    static func pair(_ a: UInt32, _ b: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let v = traits.userInterfaceStyle == .dark ? b : a
            return UIColor(red: CGFloat(v >> 16) / 255, green: CGFloat((v >> 8) & 255) / 255,
                           blue: CGFloat(v & 255) / 255, alpha: 1)
        })
    }
    static let paper = pair(0xF7F6EF, 0x131C1A)
    static let leaf = pair(0xFFFFFF, 0x202D29)
    static let type = pair(0x152F29, 0xF3F3E9)
    static let quiet = pair(0x53635E, 0xB8C8C0)
    static let green = pair(0x125846, 0x90E4C3)
    static let wash = pair(0xDDECE2, 0x29483D)
    static let red = pair(0xAA3D20, 0xFFAC8F)
    static let line = pair(0xDDE2D9, 0x35453F)
    static let solid = Color(red: 0.065, green: 0.29, blue: 0.235)
    static let symbols = ["book.closed", "tram", "fork.knife", "theatermasks", "leaf", "figure.run",
                          "scissors", "person.2", "graduationcap", "house"]
    static func icon(_ group: String) -> String {
        if let i = Catalog.groupIDs.firstIndex(of: group) { return symbols[i] }
        return "bookmark"
    }
}

struct ActionStyle: ButtonStyle {
    var primary = true
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).lineLimit(2).minimumScaleFactor(0.8)
            .padding(.horizontal, 15).frame(minHeight: 48)
            .foregroundStyle(primary ? Color.white : Ink.green)
            .background(primary ? Ink.solid : Ink.wash, in: RoundedRectangle(cornerRadius: 15))
            .opacity(enabled ? (configuration.isPressed ? 0.72 : 1) : 0.52)
    }
}

struct SheetClose: ToolbarContent {
    @Environment(\.dismiss) private var dismiss
    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(L("关闭", "Close", "閉じる")) { dismiss() }
                .accessibilityIdentifier("sheet.close")
        }
    }
}

struct EmptyPaper: View {
    let title: String
    let hint: String
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "square.and.pencil").font(.title).foregroundStyle(Ink.green)
            Text(title).font(.headline)
            Text(hint).font(.subheadline).foregroundStyle(Ink.quiet)
        }
        .multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(28).paperCard()
    }
}

struct Caption: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.footnote.weight(.semibold)).foregroundStyle(Ink.quiet)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension View {
    func paperCard() -> some View {
        self.background(Ink.leaf, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    func page(_ title: String) -> some View {
        self.frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Ink.paper.ignoresSafeArea()).foregroundStyle(Ink.type)
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Ink.paper, for: .navigationBar)
    }

    func errorMessage(_ value: Binding<String?>) -> some View {
        alert(L("未完成", "Couldn’t finish", "完了できません"), isPresented: Binding(
            get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } }
        )) {
            Button(L("好", "OK", "閉じる")) { value.wrappedValue = nil }
        } message: { Text(value.wrappedValue ?? "") }
    }
}

struct GroupChip: View {
    let title: String
    let active: Bool
    var body: some View {
        Text(title).font(.subheadline.weight(.medium)).lineLimit(1)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .foregroundStyle(active ? Color.white : Ink.quiet)
            .background(active ? Ink.solid : Ink.leaf, in: Capsule())
            .frame(minHeight: 44).contentShape(Rectangle())
    }
}

struct TinyWall: View {
    let total: Int
    var body: some View {
        Canvas { context, size in
            let step = size.width / 10
            let used = total == 0 ? 0 : (total - 1) % 100 + 1
            for i in 0..<100 {
                let rect = CGRect(x: CGFloat(i % 10) * step, y: CGFloat(i / 10) * step,
                                  width: step * 0.72, height: step * 0.72)
                let paint = i < used ? (i == used - 1 ? Ink.red : Ink.green) : Ink.line
                context.fill(Path(roundedRect: rect, cornerRadius: 1.3), with: .color(paint))
            }
        }.frame(width: 78, height: 78).accessibilityHidden(true)
    }
}

struct PhotoTile: View {
    let id: UUID
    let side: CGFloat
    @EnvironmentObject private var shelf: Shelf
    @State private var photo: UIImage?
    var body: some View {
        ZStack {
            Ink.wash
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill().frame(width: side, height: side)
            } else { Image(systemName: "photo") }
        }
        .frame(width: side, height: side).clipShape(RoundedRectangle(cornerRadius: 10))
        .task(id: id) { photo = shelf.disk.image(id, pixels: Int(side * 3)) }
    }
}
