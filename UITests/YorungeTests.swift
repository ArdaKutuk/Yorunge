import XCTest

final class YorungeTests: XCTestCase {
  func testCreateTask() {
    let app = XCUIApplication()
    app.launchArguments = ["-UITest", "-appLock", "NO", "-initial", "Ana Sayfa"]
    app.launch()
    let button = app.buttons["newTask"].firstMatch
    XCTAssertTrue(button.waitForExistence(timeout: 10))
    button.tap()
    let title = app.textFields["title"].firstMatch
    XCTAssertTrue(title.waitForExistence(timeout: 5))
    title.tap()
    title.typeText("Deneme")
    app.buttons["save"].firstMatch.tap()
    XCTAssertTrue(title.waitForNonExistence(timeout: 5))
    app.buttons["inbox"].firstMatch.tap()
    XCTAssertFalse(app.descendants(matching: .any)["sections"].firstMatch.exists)
    XCTAssertTrue(app.staticTexts["Deneme"].firstMatch.waitForExistence(timeout: 5))
  }
}
