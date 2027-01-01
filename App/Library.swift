import Foundation
import SwiftUI
import UIKit
import ImageIO
import YearCore

let language: Tongue = {
    let code = Bundle.main.preferredLocalizations.first ?? "zh"
    if code.hasPrefix("ja") { return .ja }
    if code.hasPrefix("en") { return .en }
    return .zh
}()

func L(_ zh: String, _ en: String, _ ja: String) -> String {
    Phrase(zh, en, ja).text(language)
}

struct Disk {
    let root: URL
    var index: URL { root.appendingPathComponent("book.json") }
    func file(_ id: UUID) -> URL { root.appendingPathComponent(id.uuidString + ".jpg") }

    func setup() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    func read() throws -> Book? {
        guard FileManager.default.fileExists(atPath: index.path) else { return nil }
        let book = try JSONDecoder().decode(Book.self, from: Data(contentsOf: index))
        try book.validate()
        return book
    }

    func write(_ book: Book) throws {
        try book.validate()
        try setup()
        try JSONEncoder().encode(book).write(to: index, options: [.atomic, .completeFileProtection])
    }

    func storeImage(_ data: Data) throws -> UUID {
        try setup()
        let id = UUID()
        try data.write(to: file(id), options: [.atomic, .completeFileProtection])
        return id
    }

    static func thumbnail(_ data: Data, pixels: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: pixels
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }

    static func jpeg(_ data: Data) throws -> Data {
        guard let result = thumbnail(data, pixels: 960)?.jpegData(compressionQuality: 0.85),
              result.count <= 4_000_000 else { throw BookError.invalid }
        return result
    }

    func image(_ id: UUID?, pixels: Int = 160) -> UIImage? {
        guard let id, let data = try? Data(contentsOf: file(id)) else { return nil }
        return Self.thumbnail(data, pixels: pixels)
    }

    func prune(keeping media: Set<UUID>) {
        let manager = FileManager.default
        guard let files = try? manager.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else { return }
        for url in files where url.pathExtension == "jpg" {
            if let id = UUID(uuidString: url.deletingPathExtension().lastPathComponent), !media.contains(id) {
                try? manager.removeItem(at: url)
            }
        }
    }

    func package(_ book: Book) throws -> URL {
        var images: [String: Data] = [:]
        var bytes = 0
        for id in book.media {
            let data = try Data(contentsOf: file(id))
            bytes += data.count
            guard bytes <= Backup.limit * 3 / 4 else { throw BookError.tooLarge }
            images[id.uuidString] = data
        }
        let location = try Self.outputFolder().appendingPathComponent("YearList-backup.json")
        try Backup(book: book, images: images).data().write(to: location, options: [.atomic, .completeFileProtection])
        return location
    }

    static func outputFolder() throws -> URL {
        let dir = outputRoot.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static let outputRoot: URL = {
        let manager = FileManager.default
        let parent = manager.temporaryDirectory.appendingPathComponent("YearListExports", isDirectory: true)
        let keys: Set<URLResourceKey> = [.creationDateKey, .isDirectoryKey, .isSymbolicLinkKey]
        let prior = (try? manager.contentsOfDirectory(at: parent, includingPropertiesForKeys: Array(keys))) ?? []
        for folder in prior where UUID(uuidString: folder.lastPathComponent) != nil {
            guard let values = try? folder.resourceValues(forKeys: keys), values.isDirectory == true,
                  values.isSymbolicLink != true, let created = values.creationDate,
                  created.timeIntervalSinceNow < -86400 else { continue }
            try? manager.removeItem(at: folder)
        }
        return parent.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }()

    static func unpack(_ url: URL) throws -> Backup {
        let secured = url.startAccessingSecurityScopedResource()
        defer { if secured { url.stopAccessingSecurityScopedResource() } }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize
        guard let size, size <= Backup.limit else { throw BookError.tooLarge }
        let backup = try Backup.decode(Data(contentsOf: url, options: [.mappedIfSafe]))
        for data in backup.images.values {
            guard data.starts(with: [0xff, 0xd8]), thumbnail(data, pixels: 32) != nil else {
                throw BookError.invalid
            }
        }
        return backup
    }

    func stage(_ backup: Backup) throws -> Book {
        try backup.verify()
        var book = backup.book
        var mapping: [UUID: UUID] = [:]
        for old in book.media {
            guard let data = backup.images[old.uuidString] else { throw BookError.missingMedia }
            mapping[old] = try storeImage(data)
        }
        for i in book.items.indices {
            if let old = book.items[i].photo { book.items[i].photo = mapping[old] }
        }
        return book
    }
}

final class Shelf: ObservableObject {
    @Published private(set) var book: Book
    @Published private(set) var previous: Book?
    @Published private(set) var locked = false
    @Published var error: String?
    let disk: Disk

    init() {
        let manager = FileManager.default
        let dir = manager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-YearListScreenshots") {
            let testDisk = Disk(root: (try? Disk.outputFolder()) ?? manager.temporaryDirectory.appendingPathComponent(UUID().uuidString))
            disk = testDisk
            var fixture = Book(year: 2026)
            if ProcessInfo.processInfo.arguments.contains("-YearListEmpty") {
                book = fixture
                return
            }
            for i in [1, 2, 10, 11, 12, 20, 30, 40, 50, 60, 70] { fixture.items[i].selected = true }
            fixture.items[1].note = L("雨停前，在书架前多站了一会儿。", "I stayed by the books until the rain stopped.", "雨が止むまで本棚の前で過ごした。")
            if ProcessInfo.processInfo.arguments.contains("-Load201") {
                for y in [2024, 2025] {
                    fixture.open(y)
                    for i in fixture.items.indices where fixture.items[i].year == y {
                        fixture.items[i].selected = true
                    }
                }
                fixture.open(2026)
                for i in fixture.items.indices where fixture.items[i].year == 2026 {
                    fixture.items[i].selected = fixture.items[i].prompt == 0
                }
                fixture.include(2024)
                fixture.include(2025)
            }
            if !ProcessInfo.processInfo.arguments.contains("-Load201") {
                for i in [1, 11, 40] {
                    fixture.items[i].photo = try? testDisk.storeImage(Self.testLandscape(i))
                }
            }
            book = fixture
            return
        }
        #endif
        disk = Disk(root: dir.appendingPathComponent("YearList", isDirectory: true))
        book = Book(year: Book.defaultYear())
        do {
            if let saved = try disk.read() { book = saved }
            disk.prune(keeping: book.media)
        } catch {
            locked = true
            self.error = L("原文件暂时无法读取，已停止写入。请重开或恢复备份。", "File unavailable. Editing is locked. Reopen or restore a backup.", "ファイルを読めません。再起動するかバックアップから復元してください。")
        }
    }

    #if DEBUG
    private static func testLandscape(_ index: Int) -> Data {
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1
        fmt.opaque = true
        let size = CGSize(width: 600, height: 450)
        return UIGraphicsImageRenderer(size: size, format: fmt).jpegData(withCompressionQuality: 0.93) { ctx in
            let cg = ctx.cgContext
            let sky = index == 1 ? UIColor(red: 0.94, green: 0.79, blue: 0.55, alpha: 1) :
                UIColor(red: 0.60, green: 0.80, blue: 0.83, alpha: 1)
            cg.setFillColor(sky.cgColor)
            cg.fill(CGRect(origin: .zero, size: size))
            cg.setFillColor(UIColor(red: 1, green: 0.97, blue: 0.79, alpha: 1).cgColor)
            cg.fillEllipse(in: CGRect(x: index == 11 ? 130 : 340, y: 56, width: 128, height: 128))
            for layer in 0..<3 {
                let offset = CGFloat(layer * 55)
                cg.setFillColor(UIColor(red: 0.28 - CGFloat(layer) * 0.095, green: 0.55 - CGFloat(layer) * 0.13,
                                         blue: 0.55 - CGFloat(layer) * 0.14, alpha: 1).cgColor)
                cg.move(to: CGPoint(x: 0, y: 230 + offset))
                cg.addLine(to: CGPoint(x: CGFloat(140 + layer * 100), y: 125 + offset))
                cg.addLine(to: CGPoint(x: 600, y: 264 + offset))
                cg.addLine(to: CGPoint(x: 600, y: 450))
                cg.addLine(to: CGPoint(x: 0, y: 450))
                cg.closePath()
                cg.fillPath()
            }
        }
    }
    #endif

    @discardableResult
    func edit(_ change: (inout Book) -> Void) -> Bool {
        guard !locked else { return false }
        var next = book
        change(&next)
        if next == book { return true }
        return save(next, undo: book)
    }

    @discardableResult
    func save(_ next: Book, undo: Book?) -> Bool {
        do {
            try disk.write(next)
            let oldMedia = (previous?.media ?? []).union(book.media)
            previous = undo
            book = next
            locked = false
            let needed = next.media.union(undo?.media ?? [])
            if !oldMedia.isSubset(of: needed) { disk.prune(keeping: needed) }
            return true
        } catch {
            self.error = L("保存失败，原记录未变。请检查储存空间。", "Save failed. The original is unchanged. Check storage.", "保存できません。元の記録は変わりません。空き容量をご確認ください。")
            return false
        }
    }

    func undo() {
        guard let old = previous else { return }
        save(old, undo: nil)
    }

    func restore(_ backup: Backup) -> Bool {
        do {
            let staged = try disk.stage(backup)
            if locked, FileManager.default.fileExists(atPath: disk.index.path) {
                let copy = disk.root.appendingPathComponent("unreadable-" + UUID().uuidString + ".json")
                try FileManager.default.copyItem(at: disk.index, to: copy)
            }
            return save(staged, undo: locked ? nil : book)
        } catch {
            self.error = L("无法恢复，原记录未变。", "Restore failed. Original unchanged.", "復元できません。元の記録は変わりません。")
            return false
        }
    }
}
