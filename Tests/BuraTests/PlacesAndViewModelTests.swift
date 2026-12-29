// SPDX-License-Identifier: GPL-3.0-only
import XCTest
@testable import BuraCore

private final class StubGeocodingFetcher: HTTPDataFetching {
    var payload: Data?
    func fetchData(from url: URL, userAgent: String) async -> Data? {
        payload
    }
}

final class PlacesAndViewModelTests: XCTestCase {
    func testCoordinatesIdRoundTrip() {
        let coords = Coordinates(latitude: 45.81, longitude: 15.98)
        XCTAssertEqual(coords.id, "45.81;15.98")
        XCTAssertEqual(Coordinates.fromId("45.81;15.98"), coords)
        XCTAssertNil(Coordinates.fromId("invalid"))
    }

    func testSavedPlacesPersistenceAndSelectionAndDelete() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("bura-places-\(UUID().uuidString)")
        let cacheDir = FileManager.default.temporaryDirectory.appendingPathComponent("bura-cache-\(UUID().uuidString)")
        defer {
            try? FileManager.default.removeItem(at: dir)
            try? FileManager.default.removeItem(at: cacheDir)
        }

        let savedRepo = SavedPlacesRepository(root: dir)
        let prefs = UserDefaults(suiteName: "bura.test.\(UUID().uuidString)")!
        let selectedRepo = SelectedPlaceRepository(userDefaults: prefs)
        let cacher = ForecastCacher(root: cacheDir)
        let selectPlace = SelectPlace(savedRepo: savedRepo, selectedRepo: selectedRepo)
        let deletePlace = DeletePlace(savedRepo: savedRepo, cacher: cacher, selectedRepo: selectedRepo)

        let p1 = MockWeatherGenerator.samplePlaces[0]
        let p2 = MockWeatherGenerator.samplePlaces[1]

        try selectPlace.select(p1)
        XCTAssertEqual(selectedRepo.getSelectedPlace(), p1)
        XCTAssertEqual(savedRepo.getSavedPlaces().count, 1)

        try selectPlace.select(p2)
        XCTAssertEqual(selectedRepo.getSelectedPlace(), p2)
        XCTAssertEqual(savedRepo.getSavedPlaces().count, 2)

        // Saving again does not duplicate and preserves order
        try savedRepo.savePlace(p1)
        XCTAssertEqual(savedRepo.getSavedPlaces().count, 2)

        deletePlace.delete(p2)
        XCTAssertNil(selectedRepo.getSelectedPlace()) // deleted selected place cleared selection
        XCTAssertEqual(savedRepo.getSavedPlaces().count, 1)
    }

    func testGeocodingSearchParsingAndFallback() async throws {
        let fetcher = StubGeocodingFetcher()
        let json: [String: Any] = [
            "results": [
                [
                    "name": "Ljubljana",
                    "country": "Slovenia",
                    "country_code": "SI",
                    "admin1": "Ljubljana",
                    "latitude": 46.05,
                    "longitude": 14.51,
                    "timezone": "Europe/Ljubljana"
                ],
                [
                    "name": "NoTzPlace",
                    "latitude": 10.0,
                    "longitude": 20.0
                ]
            ]
        ]
        fetcher.payload = try JSONSerialization.data(withJSONObject: json)
        let service = SearchPlacesService(fetcher: fetcher)
        let results = await service.search(query: "Ljubljana")
        XCTAssertEqual(results?.count, 1)
        XCTAssertEqual(results?.first?.name, "Ljubljana")
        XCTAssertEqual(results?.first?.timeZoneId, "Europe/Ljubljana")
        XCTAssertNotNil(results?.first?.toPlace())

        // Offline returns nil
        fetcher.payload = nil
        let offline = await service.search(query: "Ljubljana")
        XCTAssertNil(offline)
    }

    func testUnitsAndThemePersistence() {
        let suite = "bura.units.\(UUID().uuidString)"
        let prefs = UserDefaults(suiteName: suite)!
        defer { prefs.removePersistentDomain(forName: suite) }

        let unitsRepo = SelectedUnitsRepository(prefs: prefs)
        XCTAssertEqual(unitsRepo.getSelectedUnits(), Units.default)

        unitsRepo.selectTemperatureUnit(.degreesFahrenheit)
        unitsRepo.selectWindSpeedUnit(.milesPerHour)
        unitsRepo.selectMixedPrecipitationUnit(.inches)
        unitsRepo.selectPressureUnit(.inchesOfMercury)
        unitsRepo.selectVisibilityUnit(.miles)
        unitsRepo.selectSnowUnit(.centimeters)

        let loaded = unitsRepo.getSelectedUnits()
        XCTAssertEqual(loaded.temperature, .degreesFahrenheit)
        XCTAssertEqual(loaded.windSpeed, .milesPerHour)
        XCTAssertEqual(loaded.precipitation, .inches)
        XCTAssertEqual(loaded.pressure, .inchesOfMercury)
        XCTAssertEqual(loaded.visibility, .miles)
        XCTAssertEqual(loaded.snow, .centimeters)

        let themeRepo = ThemeRepository(prefs: prefs)
        XCTAssertEqual(themeRepo.getTheme(), .followSystem)
        themeRepo.setTheme(.dark)
        XCTAssertEqual(themeRepo.getTheme(), .dark)
    }

    @MainActor
    func testBuraAppViewModelEndToEndMockFlow() async {
        let suite = "bura.vm.\(UUID().uuidString)"
        let prefs = UserDefaults(suiteName: suite)!
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("bura-vm-\(UUID().uuidString)")
        defer {
            prefs.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: dir)
        }

        let vm = BuraAppViewModel(
            savedPlacesRepo: SavedPlacesRepository(root: dir.appendingPathComponent("places")),
            selectedPlaceRepo: SelectedPlaceRepository(userDefaults: prefs),
            unitsRepo: SelectedUnitsRepository(prefs: prefs),
            themeRepo: ThemeRepository(prefs: prefs),
            forecastRepo: ForecastRepository(
                cacher: ForecastCacher(root: dir.appendingPathComponent("cache")),
                downloader: ForecastDownloader(fetcher: StubGeocodingFetcher())
            ),
            useMockMode: true
        )

        await vm.bootstrapIfNeeded()
        guard case .success(let summary) = vm.summaryState else {
            XCTFail("Expected summary success in mock mode")
            return
        }
        XCTAssertEqual(summary.place.name, "Zagreb")
        XCTAssertEqual(summary.daily.days.count, 8)
        XCTAssertNotNil(vm.detailData)

        // Switch temperature unit to Fahrenheit and verify converted state
        vm.setTemperatureUnit(.degreesFahrenheit)
        await vm.refreshAll()
        XCTAssertEqual(vm.units.temperature, .degreesFahrenheit)
        if case .success(let fSummary) = vm.summaryState {
            XCTAssertEqual(fSummary.now.temp.unit, .degreesFahrenheit)
        } else {
            XCTFail("Expected success after unit change")
        }

        // Place picker mock search
        await vm.setPlacePickerActive(true)
        vm.setPlacePickerQuery("London")
        await vm.searchPlaces()
        if let res = vm.placePickerState.results, case .searchedPlaces(let q, let results) = res {
            XCTAssertEqual(q, "London")
            XCTAssertEqual(results?.first?.name, "London")
            if let london = results?.first {
                await vm.selectSearchedPlace(london)
            }
        } else {
            XCTFail("Expected searched places result")
        }
        XCTAssertEqual(vm.currentPlace?.name, "London")
        if case .success(let londonSummary) = vm.summaryState {
            XCTAssertEqual(londonSummary.place.name, "London")
        } else {
            XCTFail("Expected London summary success")
        }
    }
}
