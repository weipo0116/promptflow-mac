import XCTest

/// Drives the real panel with canned answers. Needs no API key and no network.
final class PanelUITests: XCTestCase {
    private let app = XCUIApplication()
    private let finder = XCUIApplication(bundleIdentifier: "com.apple.finder")
    private var input: XCUIElement { app.textViews["input"] }
    private var output: XCUIElement { app.textViews["output"] }

    override func setUp() {
        continueAfterFailure = false
        app.launchArguments = ["-demo"]
    }

    @MainActor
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

    @MainActor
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

    @MainActor
    func testErrorsAreShown() {
        app.launch()
        XCTAssertTrue(input.waitForExistence(timeout: 20))
        app.typeText("rate limit")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.buttons["重試"].waitForExistence(timeout: 10))
        sleep(1)
        capture("06-error")
    }

    @MainActor
    func testSettings() {
        app.launchArguments += ["-settings"]
        app.launch()
        XCTAssertTrue(app.windows["設定"].waitForExistence(timeout: 20))
        sleep(1)
        capture("07-settings")
    }

    @MainActor
    func testDarkMode() {
        app.launchArguments += ["-AppleInterfaceStyle", "Dark"]
        app.launch()
        XCTAssertTrue(input.waitForExistence(timeout: 20))
        app.typeText("plan a trip")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.buttons["copy"].waitForExistence(timeout: 20))
        sleep(1)
        capture("08-dark")
    }

    @MainActor
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
