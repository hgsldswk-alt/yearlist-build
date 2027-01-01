import XCTest
import YearCore

final class BookTests: XCTestCase {
    func testCatalogHasTenGroupsWithTenCompleteTranslations() throws {
        let book = Book(year: 2026)
        XCTAssertEqual(book.groups.count, 10)
        XCTAssertEqual(book.items.count, 100)
        XCTAssertTrue(book.numbered.isEmpty)
        for group in book.groups {
            XCTAssertEqual(book.items.filter { $0.group == group }.count, 10)
        }
        for locale in Tongue.allCases {
            let phrases = book.items.map { $0.label(locale) }
            XCTAssertEqual(Set(phrases).count, 100)
            XCTAssertTrue(phrases.allSatisfy { !$0.isEmpty && $0.count <= 80 })
            XCTAssertEqual(Set(book.groups.map { book.name($0, locale) }).count, 10)
        }
        try book.validate()
    }

    func testJanuaryDefaultsToPreviousYear() throws {
        let calendar = Calendar(identifier: .gregorian)
        let jan = try XCTUnwrap(calendar.date(from: DateComponents(year: 2027, month: 1, day: 2)))
        let feb = try XCTUnwrap(calendar.date(from: DateComponents(year: 2027, month: 2, day: 1)))
        XCTAssertEqual(Book.defaultYear(jan), 2026)
        XCTAssertEqual(Book.defaultYear(feb), 2027)
    }

    func testDailyElevenPlusOne() throws {
        var book = Book(year: 2026)
        for i in 1...11 { book.items[i].selected = true }
        let first = book.items[0].id
        let oldIDs = book.numbered.map(\.id)
        book.toggle(first)
        XCTAssertEqual(book.numbered.count, 12)
        XCTAssertEqual(book.numbered.first?.serial, "001")
        XCTAssertEqual(Array(book.numbered.dropFirst().map(\.id)), oldIDs)
        XCTAssertEqual(book.numbered.last?.serial, "012")
        try book.validate()
    }

    func testSameTitleStaysDistinctAcrossYears() throws {
        var book = Book(year: 2026)
        book.appendLines(["海边日出"], group: "g1")
        let original = try XCTUnwrap(book.numbered.first)
        book.open(2027)
        XCTAssertEqual(book.numbered.count, 0)
        book.appendLines(["海边日出"], group: "g1")
        book.include(2026)
        XCTAssertEqual(book.numbered.map { $0.item.year }, [2026, 2027])
        XCTAssertEqual(book.numbered.first?.id, original.id)
        XCTAssertEqual(Set(book.numbered.map(\.id)).count, 2)
        book.include(2027)
        XCTAssertTrue(book.included.contains(2027))
        book.open(2026)
        XCTAssertEqual(book.items.count, 202)
        XCTAssertEqual(book.numbered, [original])
        try book.validate()
    }

    func testBatchDropsOnlyBlankLinesAndPreservesOrder() {
        var book = Book(year: 2026)
        let lines = Book.lines("  A \r\n\n B \t\n  A \n ")
        XCTAssertEqual(lines, ["A", "B", "A"])
        book.appendLines(lines, group: "g1")
        XCTAssertEqual(book.numbered.map { $0.item.title }, lines)
        XCTAssertEqual(Set(book.numbered.map(\.id)).count, lines.count)
    }

    func testMovedGroupRenumbersWithoutMovingPhotosBetweenEntries() throws {
        var book = Book(year: 2026)
        let media = UUID()
        book.items[0].selected = true
        book.items[10].selected = true
        book.items[10].photo = media
        let original = book.items[10].id
        book.groups.swapAt(0, 1)
        XCTAssertEqual(book.numbered.first?.id, original)
        XCTAssertEqual(book.numbered.first?.item.photo, media)
        XCTAssertNil(book.numbered.last?.item.photo)
        book.addGroup("Minerals")
        var item = book.items[10]
        item.group = try XCTUnwrap(book.groups.last)
        item.title = "Fossil hunt"
        book.upsert(item)
        XCTAssertEqual(book.numbered.last?.item.label(.ja), "Fossil hunt")
        XCTAssertEqual(book.numbered.last?.item.photo, media)
        try book.validate()
    }

    func testThreeYears201ItemsNoSkippedNumbersOrEmptyPages() throws {
        var book = Book(year: 2024)
        for year in [2024, 2025, 2026] {
            book.open(year)
            book.appendLines(Array(repeating: "Repeat", count: 67), group: "g2")
        }
        book.include(2024)
        book.include(2025)
        let rows = book.numbered
        let pages = Book.pages(rows, size: 20)
        XCTAssertEqual(pages.count, 11)
        XCTAssertEqual(pages.first?.count, 20)
        XCTAssertEqual(pages.last?.count, 1)
        XCTAssertEqual(pages.last?.first?.serial, "201")
        XCTAssertEqual(pages.flatMap { $0.map(\.number) }, Array(1...201))
        XCTAssertEqual(Set(pages.flatMap { $0.map(\.id) }).count, 201)
        XCTAssertEqual(Book.pages(rows, size: 100).count, 3)
        XCTAssertEqual(Book.pages(Array(rows.prefix(200)), size: 100).count, 2)
        XCTAssertTrue(Book.pages([], size: 10).isEmpty)
        XCTAssertTrue(Book.pages(rows, size: 0).isEmpty)
        try book.validate()
    }

    func testMistakenToggleKeepsMediaAndPriorYear() throws {
        var book = Book(year: 2025)
        book.items[0].selected = true
        book.open(2026)
        for i in 100..<112 { book.items[i].selected = true }
        book.items[100].photo = UUID()
        book.items[100].note = "Held here"
        let prior = book
        let id = book.items[100].id
        book.toggle(id)
        XCTAssertEqual(book.numbered.count, 11)
        XCTAssertEqual(book.media, prior.media)
        book.toggle(id)
        XCTAssertEqual(book, prior)
        XCTAssertEqual(book.numbered.count, 12)
    }
}
