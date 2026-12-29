// SPDX-License-Identifier: GPL-3.0-only
import XCTest
@testable import BuraCore

private final class StubFetcher: HTTPDataFetching {
    var responses: [String: Data] = [:]
    var failAll = false
    private(set) var requestedURLs: [URL] = []

    func fetchData(from url: URL, userAgent: String) async -> Data? {
        requestedURLs.append(url)
        if failAll { return nil }
        return responses[url.absoluteString]
    }
}

private final class StubInternetChecker: InternetChecking {
    var online: Bool
    init(online: Bool) { self.online = online }
    func hasInternet() -> Bool { online }
}

final class ParsingAndCacheTests: XCTestCase {
    private let tz = TimeZone(identifier: "Europe/Zagreb")!

    private func sampleOpenMeteoJSON(hours: Int = 24) throws -> Data {
        let base = 1700000000
        let times = (0..<hours).map { base + $0 * 3600 }
        let sunrise = [base + 6 * 3600, base + 86400 + 6 * 3600]
        let sunset = [base + 18 * 3600, base + 86400 + 18 * 3600]
        let dict: [String: Any] = [
            "hourly": [
                "time": times,
                "temperature_2m": times.map { _ in 15.5 },
                "apparent_temperature": times.map { _ in 14.0 },
                "dew_point_2m": times.map { _ in 8.2 },
                "weather_code": times.enumerated().map { $0.offset % 2 == 0 ? 0 : 61 },
                "is_day": times.enumerated().map { $0.offset >= 6 && $0.offset < 18 ? 1 : 0 },
                "precipitation_probability": times.map { _ in 25.0 },
                "rain": times.enumerated().map { $0.offset == 5 ? 1.5 : 0.0 },
                "showers": times.enumerated().map { $0.offset == 6 ? 0.8 : 0.0 },
                "snowfall": times.map { _ in 0.0 },
                "uv_index": times.enumerated().map { $0.offset == 12 ? 6.5 : 1.0 },
                "wind_speed_10m": times.map { _ in 4.2 },
                "wind_direction_10m": times.map { _ in 225.0 },
                "wind_gusts_10m": times.map { _ in 7.5 },
                "visibility": times.map { _ in 15000.0 },
                "relative_humidity_2m": times.map { _ in 63.0 },
                "pressure_msl": times.map { _ in 1014.0 }
            ],
            "daily": [
                "sunrise": sunrise,
                "sunset": sunset
            ]
        ]
        return try JSONSerialization.data(withJSONObject: dict)
    }

    func testOpenMeteoURLBuilderContainsAllRequiredParameters() {
        let url = OpenMeteoForecastParser.buildForecastURL(latitude: 45.8144, longitude: 15.978, timeZoneId: "Europe/Zagreb")
        let absolute = url.absoluteString
        XCTAssertTrue(absolute.contains("latitude=45.81"))
        XCTAssertTrue(absolute.contains("longitude=15.98"))
        XCTAssertTrue(absolute.contains("wind_speed_unit=ms"))
        XCTAssertTrue(absolute.contains("timezone=Europe/Zagreb"))
        XCTAssertTrue(absolute.contains("timeformat=unixtime"))
        XCTAssertTrue(absolute.contains("past_days=1"))
        XCTAssertTrue(absolute.contains("temperature_2m"))
        XCTAssertTrue(absolute.contains("uv_index"))
        XCTAssertTrue(absolute.contains("sunrise,sunset"))
    }

    func testOpenMeteoJSONParsing() throws {
        let data = try sampleOpenMeteoJSON(hours: 24)
        let forecast = try OpenMeteoForecastParser.parse(data: data, timeZone: tz)
        XCTAssertEqual(forecast.temperature.count, 24)
        XCTAssertEqual(forecast.temperature.first.temperature.value, 15.5, accuracy: 0.001)
        XCTAssertEqual(forecast.precipitation.count, 24)
        XCTAssertEqual(forecast.precipitation[5].precipitation.rain.value, 1.5, accuracy: 0.001)
        XCTAssertEqual(forecast.condition[0].condition, Condition(wmoCode: 0, isDay: false))
        XCTAssertEqual(forecast.condition[12].condition, Condition(wmoCode: 0, isDay: true))
        XCTAssertEqual(forecast.sun?.count, 4)
        XCTAssertEqual(forecast.wind[0].wind.from.compass, .sw)
        XCTAssertEqual(forecast.uvIndex[12].uvIndex.value, 7)
    }

    func testCacheJsonRoundTrip() throws {
        let forecast = MockWeatherGenerator.generateForecast(timeZone: tz, referenceDate: Date(timeIntervalSince1970: 1779224400))
        let encoded = try ForecastCacheCodec.encodeForecastData(forecast)
        let decoded = try XCTUnwrap(ForecastCacheCodec.decodeForecastData(encoded))
        XCTAssertEqual(decoded.temperature.count, forecast.temperature.count)
        XCTAssertEqual(decoded.temperature.first.temperature.value, forecast.temperature.first.temperature.value, accuracy: 0.001)
        XCTAssertEqual(decoded.sun?.count, forecast.sun?.count)
        XCTAssertEqual(decoded.condition[10].condition, forecast.condition[10].condition)
        XCTAssertEqual(decoded.wind[10].wind.from.compass, forecast.wind[10].wind.from.compass)

        // Unsupported cache version returns nil
        var badDict = ForecastCacheCodec.encodeForecast(forecast)
        badDict[CacheJsonKeys.cacheVersion] = 999
        let badData = try JSONSerialization.data(withJSONObject: badDict)
        XCTAssertNil(try ForecastCacheCodec.decodeForecastData(badData))
    }

    func testForecastDownloaderAndRepositoryCachingBehavior() async throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("bura-cache-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let cacher = ForecastCacher(root: tempDir)

        let location = Location(timeZone: tz, coordinates: Coordinates(latitude: 45.81, longitude: 15.98))
        let url = OpenMeteoForecastParser.buildForecastURL(latitude: 45.81, longitude: 15.98, timeZoneId: tz.identifier)
        let fetcher = StubFetcher()
        fetcher.responses[url.absoluteString] = try sampleOpenMeteoJSON(hours: 24)

        var currentNow = Date(timeIntervalSince1970: 1700000000)
        let downloader = ForecastDownloader(fetcher: fetcher, now: { currentNow })
        let internet = StubInternetChecker(online: true)
        let repo = ForecastRepository(cacher: cacher, downloader: downloader, internetChecker: internet, now: { currentNow })

        // First fetch downloads and caches
        let first = await repo.get(location: location, units: .default)
        XCTAssertNotNil(first)
        XCTAssertEqual(fetcher.requestedURLs.count, 1)

        // Second fetch within 1 hour uses cache and does not re-download
        currentNow = currentNow.addingTimeInterval(1800)
        let second = await repo.get(location: location, units: .default)
        XCTAssertNotNil(second)
        XCTAssertEqual(fetcher.requestedURLs.count, 1)

        // After 1 hour with internet online it re-downloads
        currentNow = currentNow.addingTimeInterval(3600)
        let third = await repo.get(location: location, units: .default)
        XCTAssertNotNil(third)
        XCTAssertEqual(fetcher.requestedURLs.count, 2)

        // Offline fallback returns cached forecast when download fails
        fetcher.failAll = true
        currentNow = currentNow.addingTimeInterval(7200)
        let fallback = await repo.get(location: location, units: .default)
        XCTAssertNotNil(fallback)

        // Unit conversion applied on return
        let inF = await repo.get(location: location, units: Units(temperature: .degreesFahrenheit, rain: .inches, showers: .inches, snow: .inches, precipitation: .inches, windSpeed: .milesPerHour, pressure: .inchesOfMercury, visibility: .miles), updateFrequency: .never)
        XCTAssertEqual(inF?.temperature.first.temperature.unit, .degreesFahrenheit)
    }
}
