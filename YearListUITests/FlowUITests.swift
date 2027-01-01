import XCTest

final class FlowUITests: XCTestCase {
    @MainActor func testChineseScreens() { capture("zh-Hans", "zh_CN") }
    @MainActor func testEnglishScreens() { capture("en", "en_US") }
    @MainActor func testJapaneseScreens() { capture("ja", "ja_JP") }

    @MainActor private func launch(_ language: String, _ locale: String, extra: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-YearListScreenshots", "YES", "-AppleLanguages", "(\(language))",
                               "-AppleLocale", locale] + extra
        app.launch()
        return app
    }

    @MainActor private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        let result = app.descendants(matching: .any).matching(identifier: id).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 20), id)
        return result
    }

    @MainActor private func tap(_ item: XCUIElement) {
        let predicate = NSPredicate(format: "exists == true AND isEnabled == true AND isHittable == true")
        let condition = XCTNSPredicateExpectation(predicate: predicate, object: item)
        XCTAssertEqual(XCTWaiter.wait(for: [condition], timeout: 20), .completed, item.description)
        item.tap()
    }

    @MainActor private func wait(_ item: XCUIElement, _ key: String, _ expected: String) {
        let predicate = NSPredicate(format: "%K == %@", key, expected)
        let condition = XCTNSPredicateExpectation(predicate: predicate, object: item)
        XCTAssertEqual(XCTWaiter.wait(for: [condition], timeout: 20), .completed, item.description)
    }

    @MainActor private func capture(_ language: String, _ locale: String) {
        let app = launch(language, locale)
        defer { app.terminate() }
        func find(_ id: String) -> XCUIElement { element(app, id) }
        func press(_ id: String) { tap(find(id)) }
        func shot(_ name: String) {
            XCTAssertFalse(app.alerts.firstMatch.exists)
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "store-\(language)-\(name)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        let label = ["zh-Hans": "读完一本长篇小说", "en": "Finished a long novel", "ja": "長編小説を読み切った"]
        let first = find("pick.2026.0")
        XCTAssertTrue(first.label.contains(label[language] ?? "?"))
        wait(find("desk.wall"), "value", "11 / 100")
        shot("01-list")
        tap(first)
        wait(find("desk.wall"), "value", "12 / 100")
        shot("02-picked")
        press("edit.2026.1")
        _ = find("entry.preview")
        _ = find("entry.photo")
        XCTAssertTrue(find("entry.save").isEnabled)
        shot("03-editor")
        press("entry.save")
        press("desk.wall")
        _ = find("wall.012")
        shot("04-wall")
        press("wall.001")
        _ = find("entry.title")
        press("entry.cancel")
        press("sheet.close")
        press("desk.export")
        wait(find("print.range"), "label", "№ 001 – 012")
        XCTAssertTrue(find("print.share").isEnabled)
        _ = find("print.proof")
        shot("05-poster")
        press("print.proof")
        _ = find("proof.share")
        _ = find("proof.image")
        shot("06-detail")
        press("proof.back")
        press("sheet.close")
        press("desk.add")
        let field = find("entry.title")
        tap(field)
        field.typeText("Osaka")
        shot("07-new")
        press("entry.save")
        wait(find("desk.wall"), "value", "13 / 100")
        press("desk.find")
        _ = find("find.count")
        shot("08-find")
        press("sheet.close")
        press("desk.years")
        _ = find("years.create")
        shot("09-years")
        press("sheet.close")
        press("desk.more")
        press("menu.groups")
        _ = find("groups.name")
        shot("10-groups")
        press("sheet.close")
        press("desk.more")
        press("menu.batch")
        let list = find("batch.text")
        tap(list)
        list.typeText("Osaka\n\nKyoto")
        XCTAssertTrue(find("batch.count").label.contains("2"))
        shot("11-batch")
        press("batch.add")
        wait(find("desk.wall"), "value", "15 / 100")
        press("desk.more")
        press("menu.backup")
        _ = find("backup.export")
        _ = find("backup.choose")
        shot("12-backup")
        press("sheet.close")
    }

    @MainActor func testNewUserCanMakeFirstPosterInTwoTaps() {
        let app = launch("en", "en_US", extra: ["-YearListEmpty", "YES"])
        defer { app.terminate() }
        let first = element(app, "pick.2026.0")
        let export = element(app, "desk.export")
        wait(element(app, "desk.wall"), "value", "0 / 100")
        XCTAssertTrue(first.isHittable)
        XCTAssertFalse(export.isEnabled)
        XCTAssertGreaterThanOrEqual(first.frame.height, 44)
        XCTAssertGreaterThanOrEqual(first.frame.width, 44)
        tap(first)
        tap(export)
        wait(element(app, "print.range"), "label", "№ 001 – 001")
        XCTAssertTrue(element(app, "print.share").isEnabled)
    }

    @MainActor func testRecoveryUsingUndo() {
        let app = launch("zh-Hans", "zh_CN")
        defer { app.terminate() }
        tap(element(app, "pick.2026.0"))
        wait(element(app, "desk.wall"), "value", "12 / 100")
        tap(element(app, "pick.2026.1"))
        wait(element(app, "desk.wall"), "value", "11 / 100")
        tap(element(app, "desk.undo"))
        wait(element(app, "desk.wall"), "value", "12 / 100")
        wait(element(app, "pick.2026.1"), "value", "已选")
        tap(element(app, "edit.2026.1"))
        _ = element(app, "entry.preview")
    }

    @MainActor func testLoad201() {
        let app = launch("en", "en_US", extra: ["-Load201", "YES"])
        defer { app.terminate() }
        wait(element(app, "desk.wall"), "value", "201 / 300")
        tap(element(app, "desk.export"))
        wait(element(app, "print.pages"), "label", "1 / 11")
        XCTAssertTrue(element(app, "print.share").isEnabled)
        tap(element(app, "page.next"))
        wait(element(app, "print.range"), "label", "№ 021 – 040")
    }

    @MainActor func testContinueAndCombineYears() {
        let app = launch("ja", "ja_JP")
        defer { app.terminate() }
        tap(element(app, "desk.years"))
        tap(element(app, "years.create"))
        wait(element(app, "desk.wall"), "value", "0 / 100")
        tap(element(app, "pick.2027.0"))
        tap(element(app, "desk.years"))
        tap(element(app, "years.include.2026"))
        wait(element(app, "years.range"), "label", "2026 · 2027")
        tap(element(app, "sheet.close"))
        wait(element(app, "desk.wall"), "value", "12 / 100")
    }

    @MainActor func testDarkMode() {
        let app = launch("en", "en_US", extra: ["-YearListDark", "YES"])
        defer { app.terminate() }
        tap(element(app, "pick.2026.0"))
        wait(element(app, "desk.wall"), "value", "12 / 100")
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "review-dark"
        capture.lifetime = .keepAlways
        add(capture)
    }
}
