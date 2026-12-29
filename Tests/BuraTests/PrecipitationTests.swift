// SPDX-License-Identifier: GPL-3.0-only
import XCTest
@testable import BuraCore

final class PrecipitationTests: XCTestCase {
    func testPrecipitationUnitConversions() {
        let rain = Rain(rainValue: 25.4, unit: .millimeters)
        XCTAssertEqual(rain.convert(to: .centimeters).value, 2.54, accuracy: 0.001)
        XCTAssertEqual(rain.convert(to: .inches).value, 1.0, accuracy: 0.001)

        let fromInches = Rain(rainValue: 1.0, unit: .inches)
        XCTAssertEqual(fromInches.millimeters, 25.4, accuracy: 0.001)
    }

    func testSnowLiquidEquivalent() {
        let snow = Snow(snowValue: 7.0, unit: .millimeters)
        XCTAssertEqual(snow.liquidMillimeters, 1.0, accuracy: 0.001)
        XCTAssertEqual(snow.liquidValue, 1.0, accuracy: 0.001)

        let snowCm = Snow(snowValue: 70.0, unit: .millimeters)
        XCTAssertEqual(snowCm.convert(to: .centimeters).value, 7.0, accuracy: 0.001)
        XCTAssertEqual(snowCm.liquidMillimeters, 10.0, accuracy: 0.001)
    }

    func testMixedPrecipitationSumAndReduce() {
        let rainOnly = MixedPrecipitation(
            rain: Rain(rainValue: 2.0, unit: .millimeters),
            showers: .zeroMillimeters,
            snow: .zeroMillimeters,
            unit: .millimeters
        )
        let reducedRain = rainOnly.reduce()
        XCTAssertTrue(reducedRain is Rain)
        XCTAssertEqual(reducedRain.value, 2.0, accuracy: 0.001)

        let mixed = MixedPrecipitation(
            rain: Rain(rainValue: 10.0, unit: .millimeters),
            showers: Showers(showersValue: 5.0, unit: .millimeters),
            snow: Snow(snowValue: 70.0, unit: .millimeters),
            unit: .millimeters
        )
        XCTAssertEqual(mixed.value, 25.0, accuracy: 0.001)
        XCTAssertTrue(mixed.reduce() is MixedPrecipitation)

        let sum = rainOnly + mixed
        XCTAssertEqual(sum.rain.value, 12.0, accuracy: 0.001)
        XCTAssertEqual(sum.showers.value, 5.0, accuracy: 0.001)
        XCTAssertEqual(sum.snow.value, 70.0, accuracy: 0.001)
        XCTAssertEqual(sum.value, 27.0, accuracy: 0.001)
    }

    func testPrecipitationPeriodTotalsAndSlicing() throws {
        let tz = TimeZone(secondsFromGMT: 0)!
        let t0 = Date(timeIntervalSince1970: 0)
        let p1 = MixedPrecipitation(rain: Rain(rainValue: 1.0, unit: .millimeters), showers: .zeroMillimeters, snow: .zeroMillimeters, unit: .millimeters)
        let p2 = MixedPrecipitation(rain: Rain(rainValue: 3.0, unit: .millimeters), showers: .zeroMillimeters, snow: .zeroMillimeters, unit: .millimeters)
        let period = try PrecipitationPeriod(moments: [
            PrecipitationMoment(timeZdt: t0, zone: tz, precipitation: p1),
            PrecipitationMoment(timeZdt: t0.addingTimeInterval(3600), zone: tz, precipitation: p2),
        ])
        XCTAssertEqual(period.total.value, 4.0, accuracy: 0.001)
        XCTAssertEqual(period.max.value, 3.0, accuracy: 0.001)

        let until = period.periodUntil(hourExclusive: t0.addingTimeInterval(3600 + 1200), takeLast: 1)
        XCTAssertEqual(until?.count, 1)
        XCTAssertEqual(until?.first.precipitation.value, 1.0)

        let from = period.periodFrom(hourInclusive: t0.addingTimeInterval(3600), take: 1)
        XCTAssertEqual(from?.count, 1)
        XCTAssertEqual(from?.first.precipitation.value, 3.0)
    }
}
