// SPDX-License-Identifier: GPL-3.0-only
import XCTest
@testable import BuraCore

private final class TestMoment: Moment {}
private final class TestHourPeriod: HourPeriod<TestMoment> {}

final class HourPeriodTests: XCTestCase {
    private let tz = TimeZone(secondsFromGMT: 0)!
    private let startDate = Date(timeIntervalSince1970: 3600 + 30 * 60) // 01:30 UTC

    func testCannotBeEmpty() {
        XCTAssertThrowsError(try TestHourPeriod(moments: [])) { err in
            XCTAssertEqual(err as? HourPeriodError, .empty)
        }
    }

    func testMustBeAscendingAndComplete() {
        XCTAssertThrowsError(try TestHourPeriod(moments: [
            TestMoment(timeZdt: startDate.addingTimeInterval(3600), zone: tz),
            TestMoment(timeZdt: startDate, zone: tz),
        ]))
        XCTAssertThrowsError(try TestHourPeriod(moments: [
            TestMoment(timeZdt: startDate, zone: tz),
            TestMoment(timeZdt: startDate.addingTimeInterval(7200), zone: tz),
        ]))
    }

    func testMatches() throws {
        let a = try TestHourPeriod(moments: [TestMoment(timeZdt: startDate, zone: tz)])
        let b = try TestHourPeriod(moments: [TestMoment(timeZdt: startDate, zone: tz)])
        let c = try TestHourPeriod(moments: [TestMoment(timeZdt: startDate.addingTimeInterval(3600), zone: tz)])
        XCTAssertTrue(a.matches(b))
        XCTAssertFalse(a.matches(c))
    }

    func testMomentsUntilAndFrom() throws {
        let d0 = Date(timeIntervalSince1970: 3900)   // 01:05 (trunc 01:00)
        let d1 = Date(timeIntervalSince1970: 7500)   // 02:05 (trunc 02:00)
        let d2 = Date(timeIntervalSince1970: 11100)  // 03:05 (trunc 03:00)
        let period = try TestHourPeriod(moments: [
            TestMoment(timeZdt: d0, zone: tz),
            TestMoment(timeZdt: d1, zone: tz),
            TestMoment(timeZdt: d2, zone: tz),
        ])
        // hourExclusive = 03:10 => hour before is 02:00 => idx 1 -> takeLast 1 gives 02:05
        let until = period.momentsUntil(hourExclusive: Date(timeIntervalSince1970: 3 * 3600 + 600), takeLast: 1)
        XCTAssertEqual(until?.count, 1)
        XCTAssertEqual(until?.first?.timeZdt, d1)

        // hourExclusive = 03:10 without takeLast includes up to 02:00 (2 items)
        let untilAll = period.momentsUntil(hourExclusive: Date(timeIntervalSince1970: 3 * 3600 + 600))
        XCTAssertEqual(untilAll?.count, 2)

        // from at 02:30 truncates to 02:00 -> idx 1 -> 2 remaining
        let from = period.momentsFrom(hourInclusive: Date(timeIntervalSince1970: 2 * 3600 + 1800))
        XCTAssertEqual(from?.count, 2)
        XCTAssertEqual(from?.first?.timeZdt, d1)

        // exact lookup
        XCTAssertEqual(period[Date(timeIntervalSince1970: 3900)]?.timeZdt, d0)
        XCTAssertNil(period[Date(timeIntervalSince1970: 5 * 3600)])
    }

    func testDayGroupingAndRetrieval() throws {
        let day1 = LocalDayKey(year: 2024, month: 1, day: 1)
        let day2 = LocalDayKey(year: 2024, month: 1, day: 2)
        let day0 = day1.nextDay(offset: -1, in: tz)
        let d0Start = day0.startOfDay(in: tz)
        let d1Start = day1.startOfDay(in: tz)
        let d2Start = day2.startOfDay(in: tz)

        let period = try TestHourPeriod(moments: [
            TestMoment(timeZdt: d0Start.addingTimeInterval(3600 * 21), zone: tz),
            TestMoment(timeZdt: d0Start.addingTimeInterval(3600 * 22), zone: tz),
            TestMoment(timeZdt: d0Start.addingTimeInterval(3600 * 23), zone: tz),
            TestMoment(timeZdt: d1Start, zone: tz),
            TestMoment(timeZdt: d1Start.addingTimeInterval(3600), zone: tz),
            TestMoment(timeZdt: d2Start, zone: tz),
        ])

        let onDay1 = period.dayMomentsOn(day1)
        XCTAssertEqual(onDay1?.count, 2)

        let fromDay1 = period.dayMomentsFrom(day1)
        XCTAssertEqual(fromDay1?.count, 2)
        XCTAssertEqual(fromDay1?[0].count, 2)
        XCTAssertEqual(fromDay1?[1].count, 1)

        let fromDay1Take1 = period.dayMomentsFrom(day1, take: 1)
        XCTAssertEqual(fromDay1Take1?.count, 1)

        XCTAssertNil(period.dayMomentsOn(LocalDayKey(year: 2024, month: 1, day: 5)))
    }
}
