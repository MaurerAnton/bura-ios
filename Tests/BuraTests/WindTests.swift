// SPDX-License-Identifier: GPL-3.0-only
import XCTest
@testable import BuraCore

final class WindTests: XCTestCase {
    func testWindSpeedConversions() {
        let oneMps = WindSpeed(1.0, unit: .metersPerSecond)
        XCTAssertEqual(oneMps.convert(to: .kilometersPerHour).value, 3.6, accuracy: 0.0001)
        XCTAssertEqual(oneMps.convert(to: .milesPerHour).value, 2.2369, accuracy: 0.0001)
        XCTAssertEqual(oneMps.convert(to: .knots).value, 1.94384, accuracy: 0.0001)

        XCTAssertEqual(WindSpeed(3.6, unit: .kilometersPerHour).metersPerSecond, 1.0, accuracy: 0.0001)
        XCTAssertEqual(WindSpeed(2.23694, unit: .milesPerHour).metersPerSecond, 1.0, accuracy: 0.0001)
        XCTAssertEqual(WindSpeed(1.94384, unit: .knots).metersPerSecond, 1.0, accuracy: 0.0001)
    }

    func testBeaufortScaleBoundaries() {
        XCTAssertEqual(WindSpeed(0.0, unit: .metersPerSecond).beaufort, 0)
        XCTAssertEqual(WindSpeed(0.29, unit: .metersPerSecond).beaufort, 0)
        XCTAssertEqual(WindSpeed(0.3, unit: .metersPerSecond).beaufort, 1)
        XCTAssertEqual(WindSpeed(1.5, unit: .metersPerSecond).beaufort, 1)
        XCTAssertEqual(WindSpeed(1.6, unit: .metersPerSecond).beaufort, 2)
        XCTAssertEqual(WindSpeed(3.3, unit: .metersPerSecond).beaufort, 2)
        XCTAssertEqual(WindSpeed(5.5, unit: .metersPerSecond).beaufort, 3)
        XCTAssertEqual(WindSpeed(10.7, unit: .metersPerSecond).beaufort, 5)
        XCTAssertEqual(WindSpeed(17.1, unit: .metersPerSecond).beaufort, 7)
        XCTAssertEqual(WindSpeed(32.6, unit: .metersPerSecond).beaufort, 11)
        XCTAssertEqual(WindSpeed(40.0, unit: .metersPerSecond).beaufort, 12)
    }

    func testWindDirectionNormalizationAndCompass() {
        let dirs: [(Double, WindDirection.Compass)] = [
            (0, .n), (22.5, .nne), (45, .ne), (67.5, .ene),
            (90, .e), (135, .se), (180, .s), (225, .sw),
            (270, .w), (315, .nw), (360, .n), (720, .n)
        ]
        for (deg, expected) in dirs {
            XCTAssertEqual(WindDirection(degrees: deg).compass, expected, "Failed for \(deg)")
        }
        XCTAssertEqual(WindDirection(degrees: -90).degrees, 270.0, accuracy: 0.001)
        XCTAssertEqual(WindDirection(degrees: -90).compass, .w)
        XCTAssertEqual(WindDirection(degrees: -360).degrees, 0.0, accuracy: 0.001)
    }

    func testWindToDirectionIsOpposite() {
        let wind = Wind(speed: WindSpeed(5.0, unit: .metersPerSecond), from: WindDirection(degrees: 90))
        XCTAssertEqual(wind.to.degrees, 270.0, accuracy: 0.001)
        XCTAssertEqual(wind.to.compass, .w)
    }

    func testWindAndGustPeriods() throws {
        let tz = TimeZone(secondsFromGMT: 0)!
        let t0 = Date(timeIntervalSince1970: 0)
        let windPeriod = try WindPeriod(moments: [
            WindMoment(timeZdt: t0, zone: tz, wind: Wind(speed: WindSpeed(2.0, unit: .metersPerSecond), from: WindDirection(degrees: 0))),
            WindMoment(timeZdt: t0.addingTimeInterval(3600), zone: tz, wind: Wind(speed: WindSpeed(6.0, unit: .metersPerSecond), from: WindDirection(degrees: 180))),
        ])
        XCTAssertEqual(windPeriod.minimumSpeed.value, 2.0, accuracy: 0.001)
        XCTAssertEqual(windPeriod.maximumSpeed.value, 6.0, accuracy: 0.001)
        let converted = windPeriod.convert(to: .kilometersPerHour)
        XCTAssertEqual(converted.maximumSpeed.value, 21.6, accuracy: 0.01)

        let gustPeriod = try GustPeriod(moments: [
            GustMoment(timeZdt: t0, zone: tz, speed: WindSpeed(4.0, unit: .metersPerSecond)),
            GustMoment(timeZdt: t0.addingTimeInterval(3600), zone: tz, speed: WindSpeed(9.0, unit: .metersPerSecond)),
        ])
        XCTAssertEqual(gustPeriod.maximum.value, 9.0, accuracy: 0.001)
        XCTAssertEqual(gustPeriod.convert(to: .milesPerHour).maximum.value, 9.0 * 2.2369, accuracy: 0.01)
    }
}
