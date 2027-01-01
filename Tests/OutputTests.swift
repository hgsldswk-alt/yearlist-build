import XCTest
import UIKit
import YearCore

final class OutputTests: XCTestCase {
    private var directories: [URL] = []

    override func tearDownWithError() throws {
        for dir in directories { try? FileManager.default.removeItem(at: dir) }
        directories.removeAll()
        try super.tearDownWithError()
    }

    private func temporaryDisk() throws -> Disk {
        let url = try Disk.outputFolder()
        directories.append(url)
        return Disk(root: url)
    }

    private func remember(_ pages: [PrintPage]) {
        if let url = pages.first?.url { directories.append(url.deletingLastPathComponent()) }
    }

    private func sample() -> Data {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 44, height: 32))
        return renderer.jpegData(withCompressionQuality: 0.9) { ctx in
            UIColor.systemOrange.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 44, height: 32))
        }
    }

    func testColdReadAndRestoreToNewMediaKeys() throws {
        let disk = try temporaryDisk()
        var book = Book(year: 2026)
        let image = try Disk.jpeg(sample())
        let oldKey = try disk.storeImage(image)
        book.items[0].photo = oldKey
        book.items[0].selected = true
        try disk.write(book)
        XCTAssertEqual(try disk.read(), book)
        let url = try disk.package(book)
        directories.append(url.deletingLastPathComponent())
        let backup = try Disk.unpack(url)
        XCTAssertEqual(backup.book, book)
        let staged = try disk.stage(backup)
        let key = try XCTUnwrap(staged.items[0].photo)
        XCTAssertNotEqual(oldKey, key)
        XCTAssertEqual(try Data(contentsOf: disk.file(key)), image)
        XCTAssertEqual(try disk.read(), book)
        try disk.write(staged)
        XCTAssertEqual(try disk.read(), staged)
        XCTAssertNotNil(disk.image(oldKey))
        disk.prune(keeping: staged.media)
        XCTAssertNil(disk.image(oldKey))
        XCTAssertNotNil(disk.image(key))
    }

    func testBadImageFailsBeforeReplace() throws {
        let disk = try temporaryDisk()
        var prior = Book(year: 2026)
        prior.items[0].selected = true
        try disk.write(prior)
        let url = disk.root.appendingPathComponent("broken.json")
        let key = UUID()
        var copy = prior
        copy.items[0].photo = key
        let invalid = Backup(book: copy, images: [key.uuidString: Data([0, 1, 2])])
        try invalid.data().write(to: url)
        XCTAssertThrowsError(try Disk.unpack(url))
        XCTAssertEqual(try disk.read(), prior)
    }

    func testActualJPEG201AcrossThreeYears() throws {
        let disk = try temporaryDisk()
        var book = Book(year: 2024)
        for year in [2024, 2025, 2026] {
            book.open(year)
            book.appendLines(Array(repeating: "Repeat", count: 67), group: "g2")
        }
        book.include(2024)
        book.include(2025)
        let pages = try Poster.export(book: book, disk: disk, options: PrintOptions())
        remember(pages)
        XCTAssertEqual(pages.count, 11)
        XCTAssertEqual(pages.first?.numbers, "001 – 020")
        XCTAssertEqual(pages.last?.numbers, "201 – 201")
        for page in pages {
            let data = try Data(contentsOf: page.url)
            XCTAssertTrue(data.starts(with: [0xff, 0xd8]))
            let picture = try XCTUnwrap(UIImage(data: data)?.cgImage)
            XCTAssertEqual(picture.width, 1080)
            XCTAssertLessThanOrEqual(picture.height, 14000)
        }
    }

    func testHundredShortCaptionsWithPhotosFitOneLongJPEG() throws {
        let disk = try temporaryDisk()
        var book = Book(year: 2026)
        let key = try disk.storeImage(sample())
        for i in book.items.indices {
            book.items[i].title = "Walk \(i)"
            book.items[i].selected = true
            book.items[i].photo = key
        }
        var options = PrintOptions()
        options.perPage = 100
        let pages = try Poster.export(book: book, disk: disk, options: options)
        remember(pages)
        XCTAssertEqual(pages.count, 1)
        XCTAssertEqual(pages.first?.numbers, "001 – 100")
    }

    func testLongNotesSplitEarlyAndDoNotDropEntries() throws {
        let disk = try temporaryDisk()
        var book = Book(year: 2026)
        for i in book.items.indices {
            book.items[i].selected = true
            book.items[i].note = String(repeating: "回", count: 160)
        }
        var options = PrintOptions()
        options.perPage = 100
        options.notes = true
        let pages = try Poster.export(book: book, disk: disk, options: options)
        remember(pages)
        XCTAssertGreaterThan(pages.count, 1)
        var expected = 1
        for page in pages {
            XCTAssertEqual(Int(page.start), expected)
            expected = try XCTUnwrap(Int(page.end)) + 1
        }
        XCTAssertEqual(expected, 101)
    }

    func testMissingPhotoRequiresExplicitPrivacyOption() throws {
        let disk = try temporaryDisk()
        var book = Book(year: 2026)
        XCTAssertThrowsError(try Poster.export(book: book, disk: disk, options: PrintOptions()))
        book.items[0].selected = true
        book.items[0].photo = UUID()
        XCTAssertThrowsError(try Poster.export(book: book, disk: disk, options: PrintOptions()))
        var options = PrintOptions()
        options.photos = false
        let pages = try Poster.export(book: book, disk: disk, options: options)
        remember(pages)
        XCTAssertEqual(pages.count, 1)
        XCTAssertNotNil(book.items[0].photo)
    }
}
