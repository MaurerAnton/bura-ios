// SPDX-License-Identifier: GPL-3.0-only
import XCTest
@testable import BuraCore

final class GraphEnginesTests: XCTestCase {
    private let tz = TimeZone(secondsFromGMT: 0)!
    private let epoch = Date(timeIntervalSince1970: 0)

    func testGraphTimeMeta() {
        let now = epoch.addingTimeInterval(3600 + 1500)
        let past = GraphTime(hour: epoch, zone: tz, now: now)
        let present = GraphTime(hour: epoch.addingTimeInterval(3600), zone: tz, now: now)
        let future = GraphTime(hour: epoch.addingTimeInterval(7200), zone: tz, now: now)
        XCTAssertEqual(past.meta, .past)
        XCTAssertEqual(present.meta, .present)
        XCTAssertEqual(future.meta, .future)
    }

    func testNiceScaleProducesReasonableBounds() {
        let scale = NiceScale(min: 0.0, max: 100.0, maxTicks: 5)
        XCTAssertLessThanOrEqual(scale.niceMin, 0.0)
        XCTAssertGreaterThanOrEqual(scale.niceMax, 100.0)
        XCTAssertGreaterThanOrEqual(scale.niceSteps.count, 2)
        XCTAssertEqual(scale.niceSpacing, 20.0, accuracy: 0.001)

        let tempScale = NiceScale(min: -2.0, max: 13.0, maxTicks: 4)
        XCTAssertLessThanOrEqual(tempScale.niceMin, -2.0)
        XCTAssertGreaterThanOrEqual(tempScale.niceMax, 13.0)
        XCTAssertGreaterThan(tempScale.niceSpacing, 0)
    }

    func testPrecipitationTotalsCalculation() throws {
        let startDay1 = epoch
        let startDay2 = epoch.addingTimeInterval(86400)
        var moments: [PrecipitationMoment] = []
        for h in 0..<24 {
            moments.append(
                PrecipitationMoment(
                    timeZdt: startDay1.addingTimeInterval(Double(h) * 3600),
                    zone: tz,
                    precipitation: MixedPrecipitation(
                        rain: Rain(rainValue: 1.0, unit: .millimeters),
                        showers: .zeroMillimeters,
                        snow: Snow(snowValue: 5.0, unit: .millimeters),
                        unit: .millimeters
                    )
                )
            )
        }
        for h in 0..<24 {
            moments.append(
                PrecipitationMoment(
                    timeZdt: startDay2.addingTimeInterval(Double(h) * 3600),
                    zone: tz,
                    precipitation: MixedPrecipitation(
                        rain: .zeroMillimeters,
                        showers: Showers(showersValue: 2.0, unit: .millimeters),
                        snow: .zeroMillimeters,
                        unit: .millimeters
                    )
                )
            )
        }
        let period = try PrecipitationPeriod(moments: moments)
        let totals = getPrecipitationTotals(now: startDay1.addingTimeInterval(8 * 3600), precipPeriod: period)
        XCTAssertEqual(totals?.count, 2)

        if let first = totals?[0], case .today(let day, let past, let future) = first {
            XCTAssertEqual(day, LocalDayKey(year: 1970, month: 1, day: 1))
            XCTAssertEqual(past.hours, 8)
            XCTAssertEqual(past.total.value, 8.0 + 40.0 / 7.0, accuracy: 0.01)
            XCTAssertEqual(future.hours, 24)
            XCTAssertEqual(future.total.value, 16.0 + 80.0 / 7.0 + 16.0, accuracy: 0.01)
        } else {
            XCTFail("Expected today total")
        }

        if let second = totals?[1], case .otherDay(let day, let total) = second {
            XCTAssertEqual(day, LocalDayKey(year: 1970, month: 1, day: 2))
            XCTAssertEqual(total.value, 48.0, accuracy: 0.001)
        } else {
            XCTFail("Expected day 2 showers total")
        }
    }

    func testAllExtendedGraphBuilders() throws {
        let forecast = MockWeatherGenerator.generateForecast(timeZone: tz, referenceDate: epoch.addingTimeInterval(12 * 3600))
        let now = epoch.addingTimeInterval(12 * 3600)

        let tGraphs = getTemperatureGraphs(now: now, tempPeriod: forecast.temperature, condPeriod: forecast.condition)
        XCTAssertNotNil(tGraphs)
        XCTAssertEqual(tGraphs?.graphs.count, 8)
        XCTAssertEqual(tGraphs?.graphs.first?.points.count, 24)

        let tSummaries = getTemperatureGraphSummaries(now: now, tempPeriod: forecast.temperature, feelsPeriod: forecast.feelsLike, condPeriod: forecast.condition)
        XCTAssertEqual(tSummaries?.count, 8)
        XCTAssertNotNil(tSummaries?.first?.now)

        let fGraphs = getFeelsLikeGraphs(now: now, tempPeriod: forecast.temperature, feelsPeriod: forecast.feelsLike, condPeriod: forecast.condition)
        XCTAssertEqual(fGraphs?.graphs.count, 8)

        let popGraphs = getPopGraphs(now: now, popPeriod: forecast.pop, conditionPeriod: forecast.condition)
        XCTAssertEqual(popGraphs?.graphs.count, 8)

        let precipGraphs = getPrecipitationGraphs(now: now, precipPeriod: forecast.precipitation, condPeriod: forecast.condition)
        XCTAssertEqual(precipGraphs?.graphs.count, 8)

        let uvGraphs = getUvGraphs(now: now, uvIndexPeriod: forecast.uvIndex)
        XCTAssertEqual(uvGraphs?.graphs.count, 8)

        let windGraphs = getWindGraphs(now: now, windPeriod: forecast.wind, gustPeriod: forecast.gust, condPeriod: forecast.condition)
        XCTAssertEqual(windGraphs?.graphs.count, 8)

        let pressureGraphs = getPressureGraphs(now: now, pressurePeriod: forecast.pressure)
        XCTAssertEqual(pressureGraphs?.graphs.count, 8)

        let humidityGraphs = getHumidityGraphs(now: now, humidityPeriod: forecast.humidity, dewPointPeriod: forecast.dewPoint)
        XCTAssertEqual(humidityGraphs?.graphs.count, 8)

        let visGraphs = getVisibilityGraphs(now: now, visibilityPeriod: forecast.visibility)
        XCTAssertEqual(visGraphs?.graphs.count, 8)

        let sunArcDays = getSunArcDays(now: now, sunPeriod: forecast.sun, condPeriod: forecast.condition)
        XCTAssertEqual(sunArcDays.count, 8)
        XCTAssertNotNil(sunArcDays.first?.sunrise)
        XCTAssertNotNil(sunArcDays.first?.sunset)
        XCTAssertNotNil(sunArcDays.first?.solarNoon)
        XCTAssertEqual(sunArcDays.first?.daylightDuration ?? 0, 13.5 * 3600, accuracy: 60)
    }

    func testAppColorsTemperatureRangeAndUvScale() {
        let colors = AppColors.forLightTheme
        let t0 = Temperature(0.0, unit: .degreesCelsius)
        let t20 = Temperature(20.0, unit: .degreesCelsius)
        let t100 = Temperature(100.0, unit: .degreesCelsius)
        let tMinus100 = Temperature(-100.0, unit: .degreesCelsius)

        XCTAssertFalse(colors.temperatureColors(from: t0, to: t20).isEmpty)
        XCTAssertFalse(colors.temperatureColors(from: t0, to: t100).isEmpty)
        XCTAssertFalse(colors.temperatureColors(from: tMinus100, to: t0).isEmpty)
        XCTAssertFalse(colors.temperatureColors(from: tMinus100, to: t100).isEmpty)

        let f32 = Temperature(32.0, unit: .degreesFahrenheit)
        XCTAssertEqual(colors.temperatureColors(from: t0, to: t20), colors.temperatureColors(from: t0, to: f32))

        XCTAssertEqual(colors.uvIndexColor(for: 0), colors.uvIndexColor(for: -5))
        XCTAssertEqual(colors.uvIndexColor(for: 99), colors.uvIndexColor(for: 11))
        XCTAssertNotEqual(colors.uvIndexColor(for: 0), colors.uvIndexColor(for: 11))
    }
}
