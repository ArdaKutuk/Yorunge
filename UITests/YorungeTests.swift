import XCTest

final class YorungeTests: XCTestCase {
  func testCreateTask() {
    let app = XCUIApplication()
    app.launchArguments = ["-UITest", "-appLock", "NO", "-initial", "Ana Sayfa", "-menu", "NO"]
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
    #if os(macOS)
      app.descendants(matching: .any)["sections"].firstMatch.click()
      app.menuItems["Gelen Kutusu"].firstMatch.click()
    #else
      app.tabBars.buttons["Diğer"].tap()
      app.staticTexts["Gelen Kutusu"].firstMatch.tap()
    #endif
    XCTAssertTrue(app.staticTexts["Deneme"].firstMatch.waitForExistence(timeout: 5))
  }
}
