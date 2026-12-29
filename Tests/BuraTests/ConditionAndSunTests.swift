// SPDX-License-Identifier: GPL-3.0-only
import XCTest
@testable import BuraCore

final class ConditionAndSunTests: XCTestCase {
    func testConditionWmoIconMappingDayNight() {
        XCTAssertEqual(Condition(wmoCode: 0, isDay: true).iconKind, .clearDay)
        XCTAssertEqual(Condition(wmoCode: 0, isDay: false).iconKind, .clearNight)
        XCTAssertEqual(Condition(wmoCode: 1, isDay: true).iconKind, .clearDay)
        XCTAssertEqual(Condition(wmoCode: 2, isDay: true).iconKind, .partlyCloudyDay)
        XCTAssertEqual(Condition(wmoCode: 2, isDay: false).iconKind, .partlyCloudyNight)
        XCTAssertEqual(Condition(wmoCode: 3, isDay: true).iconKind, .overcast)
        XCTAssertEqual(Condition(wmoCode: 45, isDay: true).iconKind, .fog)
        XCTAssertEqual(Condition(wmoCode: 48, isDay: false).iconKind, .fog)
        XCTAssertEqual(Condition(wmoCode: 51, isDay: true).iconKind, .drizzle)
        XCTAssertEqual(Condition(wmoCode: 61, isDay: true).iconKind, .rain)
        XCTAssertEqual(Condition(wmoCode: 65, isDay: true).iconKind, .heavyRain)
        XCTAssertEqual(Condition(wmoCode: 80, isDay: true).iconKind, .rainShowersDay)
        XCTAssertEqual(Condition(wmoCode: 81, isDay: false).iconKind, .rainShowersNight)
        XCTAssertEqual(Condition(wmoCode: 82, isDay: true).iconKind, .heavyRainShowersDay)
        XCTAssertEqual(Condition(wmoCode: 82, isDay: false).iconKind, .heavyRainShowersNight)
        XCTAssertEqual(Condition(wmoCode: 73, isDay: true).iconKind, .snow)
        XCTAssertEqual(Condition(wmoCode: 95, isDay: true).iconKind, .thunderstormWithRain)
        XCTAssertEqual(Condition(wmoCode: 99, isDay: false).iconKind, .thunderstormWithHail)
    }

    func testConditionPeriodRepresentativeSelection() throws {
        let tz = TimeZone(secondsFromGMT: 0)!
        let t0 = Date(timeIntervalSince1970: 0)
        // Severe condition >= 50 is chosen over frequent mild condition
        let period = try ConditionPeriod(moments: [
            ConditionMoment(timeZdt: t0, zone: tz, condition: Condition(wmoCode: 0, isDay: true)),
            ConditionMoment(timeZdt: t0.addingTimeInterval(3600), zone: tz, condition: Condition(wmoCode: 0, isDay: true)),
            ConditionMoment(timeZdt: t0.addingTimeInterval(7200), zone: tz, condition: Condition(wmoCode: 61, isDay: true)),
            ConditionMoment(timeZdt: t0.addingTimeInterval(10800), zone: tz, condition: Condition(wmoCode: 1, isDay: false)),
        ])
        XCTAssertEqual(period.day, Condition(wmoCode: 61, isDay: true))
        XCTAssertEqual(period.night, Condition(wmoCode: 1, isDay: false))
    }

    func testConditionPeriodMostFrequentWhenNoSevere() throws {
        let tz = TimeZone(secondsFromGMT: 0)!
        let t0 = Date(timeIntervalSince1970: 0)
        let period = try ConditionPeriod(moments: [
            ConditionMoment(timeZdt: t0, zone: tz, condition: Condition(wmoCode: 0, isDay: true)),
            ConditionMoment(timeZdt: t0.addingTimeInterval(3600), zone: tz, condition: Condition(wmoCode: 2, isDay: true)),
            ConditionMoment(timeZdt: t0.addingTimeInterval(7200), zone: tz, condition: Condition(wmoCode: 2, isDay: true)),
        ])
        XCTAssertEqual(period.day, Condition(wmoCode: 2, isDay: true))
    }

    func testSunPeriodValidationAndSlicing() throws {
        let tz = TimeZone(secondsFromGMT: 0)!
        let t0 = Date(timeIntervalSince1970: 0)
        XCTAssertThrowsError(try SunPeriod(moments: []))
        XCTAssertThrowsError(try SunPeriod(moments: [
            SunMoment(timeZdt: t0.addingTimeInterval(3600), zone: tz, event: .set),
            SunMoment(timeZdt: t0, zone: tz, event: .rise),
        ]))

        let period = try SunPeriod(moments: [
            SunMoment(timeZdt: t0.addingTimeInterval(6 * 3600), zone: tz, event: .rise),
            SunMoment(timeZdt: t0.addingTimeInterval(18 * 3600), zone: tz, event: .set),
            SunMoment(timeZdt: t0.addingTimeInterval(30 * 3600), zone: tz, event: .rise),
        ])
        let upcoming24 = period.momentsFrom(time: t0, takeMomentsUpToHoursInFuture: 24)
        XCTAssertEqual(upcoming24?.count, 2)
        XCTAssertNil(period.momentsFrom(time: t0.addingTimeInterval(40 * 3600)))
    }

    func testCreateSunPeriodPolarNightAndPolarDay() {
        let tz = TimeZone(secondsFromGMT: 0)!
        // Polar night: sunrise == sunset
        let polarNight = OpenMeteoForecastParser.createSunPeriod(
            sunrises: [Date(timeIntervalSince1970: 0), Date(timeIntervalSince1970: 86400)],
            sunsets: [Date(timeIntervalSince1970: 0), Date(timeIntervalSince1970: 86400)],
            timeZone: tz
        )
        XCTAssertNil(polarNight)

        // Polar day: sunset == sunrise + 24h
        let polarDay = OpenMeteoForecastParser.createSunPeriod(
            sunrises: [Date(timeIntervalSince1970: 0), Date(timeIntervalSince1970: 86400)],
            sunsets: [Date(timeIntervalSince1970: 86400), Date(timeIntervalSince1970: 172800)],
            timeZone: tz
        )
        XCTAssertNil(polarDay)

        // Mixed polar night between regular days
        let mixed = OpenMeteoForecastParser.createSunPeriod(
            sunrises: [
                Date(timeIntervalSince1970: 8 * 3600),
                Date(timeIntervalSince1970: 24 * 3600),
                Date(timeIntervalSince1970: 56 * 3600),
            ],
            sunsets: [
                Date(timeIntervalSince1970: 20 * 3600),
                Date(timeIntervalSince1970: 24 * 3600),
                Date(timeIntervalSince1970: 68 * 3600),
            ],
            timeZone: tz
        )
        XCTAssertEqual(mixed?.count, 4)
        XCTAssertEqual(mixed?.moments[0].event, .rise)
        XCTAssertEqual(mixed?.moments[0].timeZdt, Date(timeIntervalSince1970: 8 * 3600))
        XCTAssertEqual(mixed?.moments[3].event, .set)
        XCTAssertEqual(mixed?.moments[3].timeZdt, Date(timeIntervalSince1970: 68 * 3600))
    }
}
