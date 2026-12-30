import XCTest

/// Drives the real panel with canned answers. Needs no API key and no network.
@MainActor
final class PanelUITests: XCTestCase {
    private let app = XCUIApplication()
    private let finder = XCUIApplication(bundleIdentifier: "com.apple.finder")
    private var input: XCUIElement { app.textViews["input"] }
    private var output: XCUIElement { app.textViews["output"] }

    override func setUp() async throws {
        continueAfterFailure = false
        app.launchArguments = ["-demo"]
    }

    func testEnhanceCompareHistoryAndEscape() {
        app.launch()
        XCTAssertTrue(input.waitForExistence(timeout: 20))
        capture("01-empty")

        // Typing without clicking first proves that the field has the focus.
        app.typeText("help me plan tokyo 5 days, 2 adults, 40k each, like coffee and design, no disney")
        capture("02-typed")
        app.typeKey(.return, modifierFlags: [])

        XCTAssertTrue(app.buttons["copy"].waitForExistence(timeout: 20))
        XCTAssertTrue((output.value as? String ?? "").hasPrefix("請規劃一份東京五天四夜"))
        XCTAssertFalse((output.value as? String ?? "").contains("OPEN_QUESTIONS"))
        sleep(1)
        capture("03-result")

        NSPasteboard.general.clearContents()
        app.typeKey("c", modifierFlags: [.command, .shift])
        sleep(1)
        XCTAssertTrue(NSPasteboard.general.string(forType: .string)?.hasPrefix("請規劃一份東京五天四夜") == true)

        app.typeKey("d", modifierFlags: .command)
        XCTAssertTrue(output.waitForNonExistence(timeout: 5))
        sleep(1)
        capture("04-comparison")
        app.typeKey("d", modifierFlags: .command)

        app.typeKey("y", modifierFlags: .command)
        XCTAssertTrue(app.buttons["清除紀錄"].waitForExistence(timeout: 5))
        sleep(1)
        capture("05-history")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(output.waitForExistence(timeout: 5), "Esc leaves the history first")

        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(input.waitForNonExistence(timeout: 5), "Esc closes the panel")
    }

    func testGlobalShortcutOpensThePanelFromAnotherApp() {
        app.launch()
        XCTAssertTrue(input.waitForExistence(timeout: 20))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(input.waitForNonExistence(timeout: 5))

        finder.activate()
        finder.typeKey(" ", modifierFlags: .option)
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        XCTAssertEqual(finder.state, .runningForeground, "The panel must not take the other app out of the front")

        finder.typeKey(" ", modifierFlags: .option)
        XCTAssertTrue(input.waitForNonExistence(timeout: 5))
    }

    func testErrorsAreShown() {
        app.launch()
        XCTAssertTrue(input.waitForExistence(timeout: 20))
        app.typeText("rate limit")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.buttons["重試"].waitForExistence(timeout: 10))
        sleep(1)
        capture("06-error")
    }

    func testEditingNewLinesAndDragging() {
        app.launch()
        XCTAssertTrue(input.waitForExistence(timeout: 20))
        app.typeText("one")
        app.typeKey(.return, modifierFlags: .shift)
        app.typeText("two")
        XCTAssertEqual(input.value as? String, "one\ntwo")

        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.buttons["copy"].waitForExistence(timeout: 20))
        app.typeKey(.tab, modifierFlags: [])
        app.typeKey("a", modifierFlags: .command)
        app.typeText("edited")
        XCTAssertEqual(output.value as? String, "edited")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertNotEqual(output.value as? String, "edited", "Undo works")

        let before = input.frame.origin
        let handle = app.buttons["copy"].coordinate(withNormalizedOffset: CGVector(dx: -4, dy: 0.5))
        handle.click(forDuration: 0.2, thenDragTo: handle.withOffset(CGVector(dx: 60, dy: 40)))
        XCTAssertNotEqual(input.frame.origin, before, "The panel can be dragged by its background")
    }

    func testClickingAnotherAppHidesThePanel() {
        app.launch()
        XCTAssertTrue(input.waitForExistence(timeout: 20))
        finder.activate()
        finder.menuBars.firstMatch.menuBarItems["File"].click()
        finder.typeKey(.escape, modifierFlags: [])
        NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications"))
        XCTAssertTrue(input.waitForNonExistence(timeout: 10))
    }

    func testSettingsTakeTheKeyboard() {
        app.launch()
        XCTAssertTrue(input.waitForExistence(timeout: 20))
        app.typeKey(",", modifierFlags: .command)
        let field = app.secureTextFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
        sleep(1)
        capture("07-settings")

        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("abcd", forType: .string)
        field.click()
        app.typeKey("v", modifierFlags: .command)
        XCTAssertEqual((field.value as? String)?.count, 4, "The key can be pasted")

        app.buttons["⌥Space"].click()
        app.typeKey("p", modifierFlags: [.control, .option])
        XCTAssertTrue(app.buttons["⌃⌥P"].waitForExistence(timeout: 5))
        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        finder.activate()
        finder.typeKey("p", modifierFlags: [.control, .option])
        XCTAssertTrue(input.waitForExistence(timeout: 5), "The new shortcut works")
    }

    func testGlassInBothAppearances() {
        for (name, extra) in [("08-glass-light", []), ("09-glass-dark", ["-dark"])] {
            app.launchArguments = ["-demo", "-backdrop"] + extra
            app.launch()
            XCTAssertTrue(input.waitForExistence(timeout: 20))
            app.typeText("plan a trip")
            app.typeKey(.return, modifierFlags: [])
            XCTAssertTrue(app.buttons["copy"].waitForExistence(timeout: 20))
            sleep(1)
            capture(name)
            app.terminate()
        }
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
