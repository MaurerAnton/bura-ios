// SPDX-License-Identifier: GPL-3.0-only
import XCTest
@testable import BuraCore

final class AdvisoriesStatisticsAstronomyExportTests: XCTestCase {
    private let tz = TimeZone(identifier: "Europe/Zagreb")!

    func testDewPointComfortClassification() {
        XCTAssertEqual(classifyDewPointComfort(Temperature(5.0, unit: .degreesCelsius)), .dry)
        XCTAssertEqual(classifyDewPointComfort(Temperature(11.0, unit: .degreesCelsius)), .comfortable)
        XCTAssertEqual(classifyDewPointComfort(Temperature(14.0, unit: .degreesCelsius)), .slightlyHumid)
        XCTAssertEqual(classifyDewPointComfort(Temperature(17.5, unit: .degreesCelsius)), .humid)
        XCTAssertEqual(classifyDewPointComfort(Temperature(20.0, unit: .degreesCelsius)), .muggy)
        XCTAssertEqual(classifyDewPointComfort(Temperature(24.0, unit: .degreesCelsius)), .oppressive)
    }

    func testPressureOutlookClassification() {
        XCTAssertEqual(classifyPressureOutlook(current: Pressure(1000, unit: .hectopascal), trend: .falling), .stormy)
        XCTAssertEqual(classifyPressureOutlook(current: Pressure(1010, unit: .hectopascal), trend: .falling), .fallingLow)
        XCTAssertEqual(classifyPressureOutlook(current: Pressure(1018, unit: .hectopascal), trend: .rising), .risingHigh)
        XCTAssertEqual(classifyPressureOutlook(current: Pressure(1008, unit: .hectopascal), trend: .rising), .fair)
        XCTAssertEqual(classifyPressureOutlook(current: Pressure(1018, unit: .hectopascal), trend: .stable), .fair)
        XCTAssertEqual(classifyPressureOutlook(current: Pressure(1010, unit: .hectopascal), trend: .stable), .stable)
        XCTAssertEqual(classifyPressureOutlook(current: Pressure(995, unit: .hectopascal), trend: .stable), .uneSettled)
    }

    func testUvAdviceAndWindHazard() {
        XCTAssertEqual(classifyUvSafetyAdvice(UvIndex(1)).title, UvSafetyAdvice.minimal.title)
        XCTAssertEqual(classifyUvSafetyAdvice(UvIndex(4)).title, UvSafetyAdvice.moderate.title)
        XCTAssertEqual(classifyUvSafetyAdvice(UvIndex(6)).title, UvSafetyAdvice.protective.title)
        XCTAssertEqual(classifyUvSafetyAdvice(UvIndex(9)).title, UvSafetyAdvice.strict.title)
        XCTAssertEqual(classifyUvSafetyAdvice(UvIndex(12)).title, UvSafetyAdvice.extreme.title)

        let calm = WindSummary(windNow: Wind(speed: WindSpeed(1.0, unit: .metersPerSecond), from: WindDirection(degrees: 0)), gustNow: WindSpeed(2.0, unit: .metersPerSecond))
        XCTAssertEqual(classifyWindHazard(calm), .calm)

        let storm = WindSummary(windNow: Wind(speed: WindSpeed(22.0, unit: .metersPerSecond), from: WindDirection(degrees: 0)), gustNow: WindSpeed(30.0, unit: .metersPerSecond))
        XCTAssertEqual(classifyWindHazard(storm), .stormWarning)
    }

    func testForecastStatisticsAndPrecipitationWindows() {
        let forecast = MockWeatherGenerator.generateForecast(timeZone: tz, referenceDate: Date(timeIntervalSince1970: 1750000000))
        let stats = computeForecastStatistics(forecast: forecast)
        XCTAssertEqual(stats.dayStats.count, 8)
        XCTAssertGreaterThan(stats.maxDiurnalRange, 5.0)
        XCTAssertGreaterThan(stats.totalPrecipitationMM, 0.0)
        XCTAssertFalse(stats.precipitationWindows.isEmpty)
        XCTAssertFalse(stats.precipitationWindows.isEmpty ? stats.precipitationWindows[0].hours <= 0 : true)
        XCTAssertGreaterThan(stats.maxUvValue.value, 0)
        XCTAssertNotNil(stats.peakGustTime)

        let breakdown = computePrecipitationBreakdown(period: forecast.precipitation, unit: .millimeters)
        XCTAssertGreaterThan(breakdown.totalValue.value, 0)
        XCTAssertNotNil(breakdown.peakHour)
    }

    func testAstronomyMoonAndSolarPosition() {
        // Reference new moon epoch 2000-01-06 18:14 UTC -> newMoon
        let newMoon = AstronomyCalculator.moonInfo(at: Date(timeIntervalSince1970: AstronomyCalculator.referenceNewMoonEpoch))
        XCTAssertEqual(newMoon.phase, .newMoon)
        XCTAssertLessThan(newMoon.illuminationFraction, 0.02)

        // Half synodic month later (~14.76 days) -> full moon
        let fullMoon = AstronomyCalculator.moonInfo(at: Date(timeIntervalSince1970: AstronomyCalculator.referenceNewMoonEpoch + AstronomyCalculator.synodicMonthDays * 0.5 * 86400))
        XCTAssertEqual(fullMoon.phase, .fullMoon)
        XCTAssertGreaterThan(fullMoon.illuminationFraction, 0.98)

        // Solar noon in Zagreb June 21 2025 ~12:00 CEST (10:00 UTC) -> high elevation ~66 deg, daylight
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let summerNoon = cal.date(from: DateComponents(year: 2025, month: 6, day: 21, hour: 12, minute: 15))!
        let solar = AstronomyCalculator.solarPosition(at: summerNoon, latitude: 45.81, longitude: 15.98)
        XCTAssertTrue(solar.isAboveHorizon)
        XCTAssertEqual(solar.twilightState, .day)
        XCTAssertGreaterThan(solar.elevationDegrees, 55.0)
        XCTAssertLessThan(solar.elevationDegrees, 75.0)

        // Midnight UTC in Zagreb winter -> below horizon, night/twilight
        let winterMidnight = cal.date(from: DateComponents(year: 2025, month: 12, day: 21, hour: 1, minute: 0))!
        let nightSolar = AstronomyCalculator.solarPosition(at: winterMidnight, latitude: 45.81, longitude: 15.98)
        XCTAssertFalse(nightSolar.isAboveHorizon)
    }

    func testForecastExporterCSVJSONAndBulletin() throws {
        let now = Date(timeIntervalSince1970: 1750000000)
        let forecast = MockWeatherGenerator.generateForecast(timeZone: tz, referenceDate: now)
        let csv = ForecastExporter.exportCSV(forecast: forecast, placeName: "Zagreb, Croatia")
        let lines = csv.components(separatedBy: "\n")
        XCTAssertEqual(lines.count, 2 + forecast.temperature.count)
        XCTAssertTrue(lines[0].contains("Zagreb, Croatia"))
        XCTAssertTrue(lines[1].contains("temperature,temp_unit"))

        let json = try ForecastExporter.exportJSON(forecast: forecast)
        XCTAssertTrue(json.contains("temperature_period"))
        let data = json.data(using: .utf8)!
        XCTAssertNotNil(try ForecastCacheCodec.decodeForecastData(data))

        let summary = SummarySuccess(
            place: MockWeatherGenerator.defaultPlace,
            timeZone: tz,
            now: getNowSummary(now: now, tempPeriod: forecast.temperature, feelsPeriod: forecast.feelsLike, condPeriod: forecast.condition)!,
            hourly: getHourlySummary(now: now, tempPeriod: forecast.temperature, popPeriod: forecast.pop, condPeriod: forecast.condition, sunPeriod: forecast.sun)!,
            daily: getDailySummary(now: now, tempPeriod: forecast.temperature, condPeriod: forecast.condition, popPeriod: forecast.pop)!,
            precip: getPrecipitationSummary(now: now, precipPeriod: forecast.precipitation)!,
            uvIndex: getUvIndexSummary(now: now, uvIndexPeriod: forecast.uvIndex)!,
            wind: getWindSummary(now: now, windPeriod: forecast.wind, gustPeriod: forecast.gust)!,
            pressure: getPressureSummary(now: now, pressurePeriod: forecast.pressure)!,
            humidity: getHumiditySummary(now: now, humidityPeriod: forecast.humidity, dewPointPeriod: forecast.dewPoint)!,
            vis: getVisibilitySummary(now: now, visPeriod: forecast.visibility)!,
            sun: getSunSummary(now: now, sunPeriod: forecast.sun, condPeriod: forecast.condition)!,
            feelsLike: getFeelsLikeSummary(now: now, tempPeriod: forecast.temperature, feelsPeriod: forecast.feelsLike)!,
            units: .default
        )
        let advisories = buildWeatherAdvisories(from: summary)
        XCTAssertFalse(advisories.clothingSummary.isEmpty)
        XCTAssertFalse(advisories.feelsLikeNote.isEmpty)

        let bulletin = ForecastExporter.exportTextBulletin(from: summary)
        XCTAssertTrue(bulletin.contains("Zagreb"))
        XCTAssertTrue(bulletin.contains("Open-Meteo.com"))
    }

    func testTimeZoneDstAndRelativeFormatters() {
        let options = TimeZoneCatalog.allOptions()
        XCTAssertGreaterThan(options.count, 100)
        let utcSearch = TimeZoneCatalog.search("Europe/Zagreb")
        XCTAssertTrue(utcSearch.contains { $0.id == "Europe/Zagreb" })
        XCTAssertFalse(options[0].formattedOffset.isEmpty)

        // US spring forward 2025-03-09 has 23h day
        let ny = TimeZone(identifier: "America/New_York")!
        let springDay = LocalDayKey(year: 2025, month: 3, day: 9)
        XCTAssertEqual(detectDstTransition(on: springDay, in: ny), .springForward)
        XCTAssertEqual(localDayLengthHours(on: springDay, in: ny), 23.0, accuracy: 0.01)
        XCTAssertFalse(localHourExists(2, on: springDay, in: ny))

        // Non-whole UTC offset Delhi (+05:30) - HourPeriod handles non-whole start times
        let kolkata = TimeZone(identifier: "Asia/Kolkata")!
        XCTAssertEqual(kolkata.secondsFromGMT(), 5 * 3600 + 30 * 60)

        let ref = Date(timeIntervalSince1970: 100000)
        XCTAssertEqual(RelativeTimeFormatter.relativeDescription(from: ref, to: ref.addingTimeInterval(3600 * 3)), "3h from now")
        XCTAssertEqual(RelativeTimeFormatter.ageDescription(forecastTimestamp: ref, now: ref.addingTimeInterval(120)), "Updated 2 minutes ago")

        let coord = Coordinates(latitude: 45.8144, longitude: -15.978)
        XCTAssertEqual(CoordinateFormatter.formatted(coord), "45.81°N, 15.98°W")
        XCTAssertEqual(CoordinateFormatter.rounded(coord), Coordinates(latitude: 45.81, longitude: -15.98))
    }
}
