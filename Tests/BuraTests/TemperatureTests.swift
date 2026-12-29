// SPDX-License-Identifier: GPL-3.0-only
import XCTest
@testable import BuraCore

final class TemperatureTests: XCTestCase {
    func testConvertCelsiusToFahrenheitAndBack() {
        let c = Temperature(0.0, unit: .degreesCelsius)
        let f = c.convert(to: .degreesFahrenheit)
        XCTAssertEqual(f.value, 32.0, accuracy: 0.0001)
        XCTAssertEqual(f.unit, .degreesFahrenheit)

        let roundTrip = f.convert(to: .degreesCelsius)
        XCTAssertEqual(roundTrip.value, 0.0, accuracy: 0.0001)
    }

    func testFahrenheitToCelsiusKnownValues() {
        let bodyTemp = Temperature(98.6, unit: .degreesFahrenheit)
        XCTAssertEqual(bodyTemp.degreesCelsius, 37.0, accuracy: 0.001)

        let freezing = Temperature(32.0, unit: .degreesFahrenheit)
        XCTAssertEqual(freezing.degreesCelsius, 0.0, accuracy: 0.001)

        let boiling = Temperature(212.0, unit: .degreesFahrenheit)
        XCTAssertEqual(boiling.degreesCelsius, 100.0, accuracy: 0.001)
    }

    func testAdditionAndComparison() {
        let a = Temperature(10.0, unit: .degreesCelsius)
        let b = Temperature(15.0, unit: .degreesCelsius)
        let sum = a + b
        XCTAssertEqual(sum.unit, .degreesCelsius)
        XCTAssertEqual(sum.value, 25.0, accuracy: 0.0001)
        XCTAssertLessThan(a, b)
        XCTAssertEqual(a, Temperature(50.0, unit: .degreesFahrenheit))
    }

    func testTemperaturePeriodMinMaxAndConversion() throws {
        let tz = TimeZone(secondsFromGMT: 0)!
        let base = Date(timeIntervalSince1970: 0)
        let moments = [
            TemperatureMoment(timeZdt: base, zone: tz, temperature: Temperature(-2.0, unit: .degreesCelsius)),
            TemperatureMoment(timeZdt: base.addingTimeInterval(3600), zone: tz, temperature: Temperature(5.0, unit: .degreesCelsius)),
            TemperatureMoment(timeZdt: base.addingTimeInterval(7200), zone: tz, temperature: Temperature(12.0, unit: .degreesCelsius)),
        ]
        let period = try TemperaturePeriod(moments: moments)
        XCTAssertEqual(period.minimum.value, -2.0, accuracy: 0.0001)
        XCTAssertEqual(period.maximum.value, 12.0, accuracy: 0.0001)

        let converted = period.convert(to: .degreesFahrenheit)
        XCTAssertEqual(converted.first.temperature.unit, .degreesFahrenheit)
        XCTAssertEqual(converted.first.temperature.value, 28.4, accuracy: 0.001)
        // Calling convert with same unit returns identical period
        XCTAssertEqual(converted.convert(to: .degreesFahrenheit).first.temperature.value, converted.first.temperature.value, accuracy: 0.0001)

        let sub = period.periodFrom(hourInclusive: base.addingTimeInterval(3600), take: 2)
        XCTAssertEqual(sub?.count, 2)
        XCTAssertEqual(sub?.first.temperature.value, 5.0)
    }
}
