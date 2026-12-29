// SPDX-License-Identifier: GPL-3.0-only
import XCTest

final class BuraUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launchMockApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting-mock-weather"]
        app.launch()
        return app
    }

    func testSummaryRendersCurrentDayAndMakesForecast() {
        let app = launchMockApp()

        let nowTemp = app.staticTexts["summary.now_temp"]
        XCTAssertTrue(nowTemp.waitForExistence(timeout: 15), "Summary current temperature should appear")
        XCTAssertTrue(app.staticTexts["summary.now_condition"].exists)

        // Verify metric tiles exist
        XCTAssertTrue(app.buttons["tile_precipitation"].exists)
        XCTAssertTrue(app.buttons["tile_uv"].exists)
        XCTAssertTrue(app.buttons["tile_wind"].exists)

        // Scroll to bottom tiles
        app.swipeUp()
        app.swipeUp()
        XCTAssertTrue(app.buttons["tile_pressure"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["tile_humidity"].exists)
        XCTAssertTrue(app.buttons["tile_visibility"].exists)
        XCTAssertTrue(app.buttons["tile_sun"].exists)
        XCTAssertTrue(app.buttons["tile_feels_like"].exists)
    }

    func testNavigateToHourlyGraphsAndDedicatedDetailScreens() {
        let app = launchMockApp()
        XCTAssertTrue(app.staticTexts["summary.now_temp"].waitForExistence(timeout: 15))

        // Open Hourly & Graphs hub
        app.buttons["btn_open_hourly"].tap()
        XCTAssertTrue(app.otherElements["screen_hourly"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.otherElements["graph_temperature"].waitForExistence(timeout: 5))

        // Switch day tab
        let dayTab1 = app.buttons["day_tab_1"]
        if dayTab1.waitForExistence(timeout: 5) {
            dayTab1.tap()
        }

        // Scroll to dedicated links and open UV Index detail screen
        for _ in 0..<4 {
            if app.buttons["link_uv"].isHittable { break }
            app.swipeUp()
        }
        let uvLink = app.buttons["link_uv"]
        XCTAssertTrue(uvLink.waitForExistence(timeout: 5))
        uvLink.tap()
        XCTAssertTrue(app.otherElements["screen_uv"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.navigationBars["UV Index"].waitForExistence(timeout: 5))

        // Return to hub and open Sun Arc detail screen
        app.navigationBars.buttons.element(boundBy: 0).tap()
        for _ in 0..<4 {
            if app.buttons["link_sun"].isHittable { break }
            app.swipeUp()
        }
        let sunLink = app.buttons["link_sun"]
        XCTAssertTrue(sunLink.waitForExistence(timeout: 5))
        sunLink.tap()
        XCTAssertTrue(app.otherElements["screen_sun"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.navigationBars["Sun Arc & Daylight"].waitForExistence(timeout: 5))
    }

    func testPlacesPickerShowsSavedPlacesAndSearches() {
        let app = launchMockApp()
        XCTAssertTrue(app.staticTexts["summary.now_temp"].waitForExistence(timeout: 15))

        app.buttons["btn_open_places"].tap()
        XCTAssertTrue(app.buttons["btn_close_places"].waitForExistence(timeout: 8))

        // Saved places should appear
        let savedRow = app.buttons.matching(identifier: "saved_place_row").firstMatch
        XCTAssertTrue(savedRow.waitForExistence(timeout: 5))

        // Search for London
        let searchField = app.textFields["field_search_places"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("London")
        app.buttons["btn_submit_search"].tap()

        let searchedRow = app.buttons.matching(identifier: "searched_place_row").firstMatch
        XCTAssertTrue(searchedRow.waitForExistence(timeout: 8))
        XCTAssertTrue(searchedRow.label.contains("London"))
        searchedRow.tap()

        // Back on summary, navigation bar title should now reflect London
        XCTAssertTrue(app.staticTexts["summary.now_temp"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.navigationBars["London"].waitForExistence(timeout: 8))
    }

    func testSettingsSwitchUnitsTemperatureAndWind() {
        let app = launchMockApp()
        XCTAssertTrue(app.staticTexts["summary.now_temp"].waitForExistence(timeout: 15))

        app.buttons["btn_open_settings"].tap()
        XCTAssertTrue(app.otherElements["screen_settings"].waitForExistence(timeout: 8))

        // Switch Temperature to Fahrenheit
        let tempPicker = app.buttons["picker_temperature_unit"]
        XCTAssertTrue(tempPicker.waitForExistence(timeout: 5))
        tempPicker.tap()
        let fahrenheitOption = app.buttons["°F (Fahrenheit)"].exists
            ? app.buttons["°F (Fahrenheit)"]
            : app.staticTexts["°F (Fahrenheit)"]
        XCTAssertTrue(fahrenheitOption.waitForExistence(timeout: 5))
        fahrenheitOption.tap()

        // Switch Wind Speed to Miles per hour
        let windPicker = app.buttons["picker_wind_unit"]
        XCTAssertTrue(windPicker.waitForExistence(timeout: 5))
        windPicker.tap()
        let mphOption = app.buttons["mi/h (Miles per hour)"].exists
            ? app.buttons["mi/h (Miles per hour)"]
            : app.staticTexts["mi/h (Miles per hour)"]
        XCTAssertTrue(mphOption.waitForExistence(timeout: 5))
        mphOption.tap()

        // Close settings and confirm wind tile now displays mi/h
        app.buttons["btn_close_settings"].tap()
        XCTAssertTrue(app.staticTexts["summary.now_temp"].waitForExistence(timeout: 10))
        let windText = app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'mi/h'")).firstMatch
        XCTAssertTrue(windText.waitForExistence(timeout: 8))
    }
}
