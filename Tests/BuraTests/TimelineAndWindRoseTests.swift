// SPDX-License-Identifier: GPL-3.0-only
import XCTest
@testable import BuraCore

final class TimelineAndWindRoseTests: XCTestCase {
    private let tz = TimeZone(identifier: "Europe/Zagreb")!

    func testWindRoseSectorsAndDominantDirection() throws {
        let t0 = Date(timeIntervalSince1970: 0)
        var moments: [WindMoment] = []
        // 6 samples from North, 2 from East
        for i in 0..<6 {
            moments.append(
                WindMoment(
                    timeZdt: t0.addingTimeInterval(Double(i) * 3600),
                    zone: tz,
                    wind: Wind(speed: WindSpeed(Double(4 + i), unit: .metersPerSecond), from: WindDirection(degrees: 0))
                )
            )
        }
        for i in 6..<8 {
            moments.append(
                WindMoment(
                    timeZdt: t0.addingTimeInterval(Double(i) * 3600),
                    zone: tz,
                    wind: Wind(speed: WindSpeed(2.0, unit: .metersPerSecond), from: WindDirection(degrees: 90))
                )
            )
        }
        let period = try WindPeriod(moments: moments)
        let sectors = computeWindRose(period: period)
        XCTAssertEqual(sectors.count, 16)

        let north = sectors.first { $0.compass == .n }!
        XCTAssertEqual(north.sampleCount, 6)
        XCTAssertEqual(north.frequencyFraction, 0.75, accuracy: 0.001)
        XCTAssertEqual(north.averageSpeed.value, 6.5, accuracy: 0.001)
        XCTAssertEqual(north.maxSpeed.value, 9.0, accuracy: 0.001)

        let east = sectors.first { $0.compass == .e }!
        XCTAssertEqual(east.sampleCount, 2)
        XCTAssertEqual(east.frequencyFraction, 0.25, accuracy: 0.001)

        let dominant = dominantWindSector(period: period)
        XCTAssertEqual(dominant?.compass, .n)
    }

    func testHourlyComfortTimelineAndDailyComfortBands() {
        let ref = Date(timeIntervalSince1970: 1750000000)
        let forecast = MockWeatherGenerator.generateForecast(timeZone: tz, referenceDate: ref)
        let slots = buildHourlyComfortTimeline(now: ref, forecast: forecast, hours: 24)
        XCTAssertEqual(slots.count, 24)
        XCTAssertFalse(slots.isEmpty)
        if let first = slots.first {
            XCTAssertFalse(first.clothingAdvice.isEmpty)
        }

        let bands = computeDailyComfortBands(now: ref, forecast: forecast)
        XCTAssertEqual(bands.count, 8)
        XCTAssertFalse(bands[0].summaryText.isEmpty)
    }

    func testSavedPlacesReorderingAndDeduplication() {
        let p0 = MockWeatherGenerator.samplePlaces[0]
        let p1 = MockWeatherGenerator.samplePlaces[1]
        let p2 = MockWeatherGenerator.samplePlaces[2]
        let list = [p0, p1, p2]

        let movedToFront = list.reordered(fromOffsets: IndexSet(integer: 2), toOffset: 0)
        XCTAssertEqual(movedToFront, [p2, p0, p1])

        let movedToEnd = list.reordered(fromOffsets: IndexSet(integer: 0), toOffset: 3)
        XCTAssertEqual(movedToEnd, [p1, p2, p0])

        let duped = [p0, p1, p0, p2, p1]
        XCTAssertEqual(duped.uniqueByCoordinates, [p0, p1, p2])
    }
}
