// SPDX-License-Identifier: GPL-3.0-only
import XCTest
@testable import BuraCore

final class PressureVisibilityUvPopHumidityTests: XCTestCase {
    func testPressureConversionsAndAverage() throws {
        let hpa = Pressure(1013.25, unit: .hectopascal)
        let inHg = hpa.convert(to: .inchesOfMercury)
        XCTAssertEqual(inHg.value, 29.92, accuracy: 0.02)
        let backHg = inHg.convert(to: .hectopascal)
        XCTAssertEqual(backHg.hectopascal, 1013.25, accuracy: 0.5)

        let mmhg = hpa.convert(to: .millimetersOfMercury)
        XCTAssertEqual(mmhg.value, 760.0, accuracy: 0.5)

        let sum = hpa + hpa
        XCTAssertEqual(sum.value, 2026.5, accuracy: 0.001)
        let avg = sum / 2
        XCTAssertEqual(avg.value, 1013.25, accuracy: 0.001)

        let tz = TimeZone(secondsFromGMT: 0)!
        let t0 = Date(timeIntervalSince1970: 0)
        let period = try PressurePeriod(moments: [
            PressureMoment(timeZdt: t0, zone: tz, pressure: Pressure(1000, unit: .hectopascal)),
            PressureMoment(timeZdt: t0.addingTimeInterval(3600), zone: tz, pressure: Pressure(1010, unit: .hectopascal)),
            PressureMoment(timeZdt: t0.addingTimeInterval(7200), zone: tz, pressure: Pressure(1020, unit: .hectopascal)),
        ])
        XCTAssertEqual(period.minimum.value, 1000, accuracy: 0.001)
        XCTAssertEqual(period.average.value, 1010, accuracy: 0.001)
        XCTAssertEqual(period.convert(to: .inchesOfMercury).average.unit, .inchesOfMercury)
    }

    func testVisibilityConversionsFallbackAndDescriptions() {
        let km = Visibility(100.0, unit: .kilometers)
        XCTAssertEqual(km.meters, 100_000, accuracy: 1)
        XCTAssertEqual(km.descriptionText, .excellent)

        XCTAssertEqual(Visibility(0.5, unit: .kilometers).descriptionText, .veryPoor)
        XCTAssertEqual(Visibility(2.0, unit: .kilometers).descriptionText, .poor)
        XCTAssertEqual(Visibility(8.0, unit: .kilometers).descriptionText, .moderate)
        XCTAssertEqual(Visibility(15.0, unit: .kilometers).descriptionText, .good)
        XCTAssertEqual(Visibility(30.0, unit: .kilometers).descriptionText, .veryGood)
        XCTAssertEqual(Visibility(50.0, unit: .kilometers).descriptionText, .excellent)

        // Small values automatically switch from km -> m and mi -> ft
        let tiny = Visibility(50.0, unit: .meters)
        let kmConverted = tiny.convert(to: .kilometers)
        XCTAssertEqual(kmConverted.unit, .meters)
        XCTAssertEqual(kmConverted.value, 50.0, accuracy: 0.1)

        let miConverted = tiny.convert(to: .miles)
        XCTAssertEqual(miConverted.unit, .feet)
        XCTAssertEqual(miConverted.value, 50.0 * 3.28084, accuracy: 0.5)

        // Large values remain in target units
        let large = Visibility(10.0, unit: .kilometers)
        XCTAssertEqual(large.convert(to: .miles).unit, .miles)
        XCTAssertEqual(large.convert(to: .miles).value, 6.21371, accuracy: 0.01)
    }

    func testUvIndexRoundingAndRisk() {
        XCTAssertEqual(UvIndex(0.4).value, 0)
        XCTAssertEqual(UvIndex(0.4).risk, .low)
        XCTAssertEqual(UvIndex(2.5).value, 3)
        XCTAssertEqual(UvIndex(2.5).risk, .moderate)
        XCTAssertEqual(UvIndex(5.6).value, 6)
        XCTAssertEqual(UvIndex(5.6).risk, .high)
        XCTAssertEqual(UvIndex(7.5).value, 8)
        XCTAssertEqual(UvIndex(7.5).risk, .veryHigh)
        XCTAssertEqual(UvIndex(11.2).value, 11)
        XCTAssertEqual(UvIndex(11.2).risk, .extreme)
    }

    func testUvIndexProtectionWindows() throws {
        let tz = TimeZone(secondsFromGMT: 0)!
        let t0 = Date(timeIntervalSince1970: 0)
        let vals = [1.0, 3.0, 5.0, 2.0, 4.0, 6.0] // hours 0..5
        let moments = vals.enumerated().map { idx, v in
            UvIndexMoment(timeZdt: t0.addingTimeInterval(Double(idx) * 3600), zone: tz, uvIndex: UvIndex(v))
        }
        let period = try UvIndexPeriod(moments: moments)
        let windows = period.protectionWindows
        XCTAssertEqual(windows.count, 2)
        XCTAssertEqual(windows[0].startInclusive, t0.addingTimeInterval(3600))
        XCTAssertEqual(windows[0].endExclusive, t0.addingTimeInterval(3 * 3600))
        XCTAssertEqual(windows[1].startInclusive, t0.addingTimeInterval(4 * 3600))
        XCTAssertNil(windows[1].endExclusive)
    }

    func testPopRoundingAndCounts() {
        XCTAssertEqual(Pop(0.0).value, 0)
        XCTAssertEqual(Pop(12.4).value, 10)
        XCTAssertEqual(Pop(12.6).value, 15)
        XCTAssertEqual(Pop(100.0).value, 100)
    }

    func testHumidityAdditionAndDivision() {
        let h1 = Humidity(50.0)
        let h2 = Humidity(60.0)
        XCTAssertEqual((h1 + h2) / 2, Humidity(55.0))
    }
}
