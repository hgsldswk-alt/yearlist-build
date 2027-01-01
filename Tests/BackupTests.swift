import XCTest
import YearCore

final class BackupTests: XCTestCase {
    func testRoundTripIncludingUnpickedPhotoAndCustomName() throws {
        var book = Book(year: 2026)
        book.names["g0"] = "Reading log"
        let key = UUID()
        book.items[0].photo = key
        book.items[0].note = "Unticked"
        book.open(2027)
        book.appendLines(["同名", "同名"], group: "g0")
        let images = [key.uuidString: Data([12, 34, 56])]
        let data = try Backup(book: book, images: images).data()
        let copy = try Backup.decode(data)
        XCTAssertEqual(copy.book, book)
        XCTAssertEqual(copy.images, images)
    }

    func testMissingOrUnexpectedImageRejected() {
        var book = Book(year: 2026)
        XCTAssertThrowsError(try Backup(book: book, images: ["not-a-key": Data([1])]).data())
        let id = UUID()
        book.items[0].photo = id
        XCTAssertThrowsError(try Backup(book: book, images: [:]).data())
        XCTAssertThrowsError(try Backup(book: book, images: [id.uuidString: Data()]).data())
    }

    func testCorruptOrFutureBackupDoesNotDecode() throws {
        let book = Book(year: 2026)
        let data = try Backup(book: book, images: [:]).data()
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["version"] = 999
        let invalid = try JSONSerialization.data(withJSONObject: object)
        XCTAssertThrowsError(try Backup.decode(invalid))
        XCTAssertThrowsError(try Backup.decode(Data(data.prefix(50))))
        XCTAssertThrowsError(try Backup.decode(Data("{}".utf8)))
        XCTAssertEqual(try Backup.decode(data).book, book)
    }

    func testMalformedIdentityAndReferencesRejected() {
        let source = Book(year: 2026)
        var bad = source
        bad.items.append(bad.items[0])
        XCTAssertThrowsError(try bad.validate())
        bad = source
        bad.items[1].prompt = 0
        XCTAssertThrowsError(try bad.validate())
        bad = source
        bad.items[0].group = "unknown"
        XCTAssertThrowsError(try bad.validate())
        bad = source
        bad.included = [2027]
        XCTAssertThrowsError(try bad.validate())
        bad = source
        bad.groups.append("g0")
        XCTAssertThrowsError(try bad.validate())
        bad = source
        bad.items.removeFirst()
        XCTAssertThrowsError(try bad.validate())
        bad = source
        bad.items[0].prompt = -1
        XCTAssertThrowsError(try bad.validate())
    }

    func testInvalidTextAndUnknownYearRejected() {
        var book = Book(year: 2026)
        book.appendLines([" "], group: "g0")
        XCTAssertThrowsError(try book.validate())
        book.items[0].title = String(repeating: "A", count: 81)
        XCTAssertThrowsError(try book.validate())
        book.items[0].title = "A"
        book.items[0].note = String(repeating: "B", count: 161)
        XCTAssertThrowsError(try book.validate())
        book.items[0].note = ""
        book.items[0].year = 2025
        XCTAssertThrowsError(try book.validate())
    }
}
