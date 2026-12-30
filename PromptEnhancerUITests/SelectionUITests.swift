import XCTest

@MainActor
final class SelectionUITests: XCTestCase {
    func testSelectionIsBroughtIn() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "note.txt")
        try "selected words from TextEdit".write(to: file, atomically: true, encoding: .utf8)
        let app = XCUIApplication()
        for (flag, expected) in [("YES", "selected words from TextEdit"), ("NO", "")] {
            app.launchArguments = ["-demo", "-bringsInSelection", flag]
            app.launch()
            XCTAssertTrue(app.textViews["input"].waitForExistence(timeout: 20))
            app.typeKey(.escape, modifierFlags: [])
            let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/open"); p.arguments = ["-a", "TextEdit", file.path]; try p.run()
            let edit = XCUIApplication(bundleIdentifier: "com.apple.TextEdit")
            XCTAssertTrue(edit.windows["note.txt"].waitForExistence(timeout: 20))
            edit.activate()
            edit.typeKey("a", modifierFlags: .command)
            edit.typeKey(" ", modifierFlags: .option)
            XCTAssertTrue(app.textViews["input"].waitForExistence(timeout: 5))
            sleep(1)
            let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = "10-selection-\(flag)"; a.lifetime = .keepAlways; add(a)
            XCTAssertEqual(app.textViews["input"].value as? String, expected)
            app.terminate()
        }
    }
}
