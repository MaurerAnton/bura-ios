// SPDX-License-Identifier: GPL-3.0-only
import XCTest
@testable import BuraCore

final class SummaryEnginesTests: XCTestCase {
    private let tz = TimeZone(secondsFromGMT: 0)!
    private let epoch = Date(timeIntervalSince1970: 0) // 1970-01-01 00:00 UTC

    private func makeHours(count: Int, startHourOffset: Int = 0) -> [Date] {
        (0..<count).map { i in
            epoch.addingTimeInterval(Double(startHourOffset + i) * 3600.0)
        }
    }

    func testNowAndFeelsLikeSummary() throws {
        let dates = makeHours(count: 6)
        let temps = try TemperaturePeriod(moments: dates.enumerated().map { i, d in
            TemperatureMoment(timeZdt: d, zone: tz, temperature: Temperature(Double(i * 2), unit: .degreesCelsius))
        })
        let feels = try TemperaturePeriod(moments: dates.enumerated().map { i, d in
            TemperatureMoment(timeZdt: d, zone: tz, temperature: Temperature(Double(i * 2) - 5.0, unit: .degreesCelsius))
        })
        let conds = try ConditionPeriod(moments: dates.map { d in
            ConditionMoment(timeZdt: d, zone: tz, condition: Condition(wmoCode: 2, isDay: true))
        })

        let now = epoch.addingTimeInterval(2 * 3600 + 1200)
        let nowSum = getNowSummary(now: now, tempPeriod: temps, feelsPeriod: feels, condPeriod: conds)
        XCTAssertEqual(nowSum?.temp.value, 4.0)
        XCTAssertEqual(nowSum?.feelsLike.value, -1.0)
        XCTAssertEqual(nowSum?.minTemp.value, 0.0)
        XCTAssertEqual(nowSum?.maxTemp.value, 10.0)
        XCTAssertEqual(nowSum?.cond, Condition(wmoCode: 2, isDay: true))

        let feelsSum = getFeelsLikeSummary(now: now, tempPeriod: temps, feelsPeriod: feels)
        XCTAssertEqual(feelsSum?.feelsLikeNow.value, -1.0)
        XCTAssertEqual(feelsSum?.actualNow.value, 4.0)
        // feels=-1 <= 10 and -1 < 4 => colder
        XCTAssertEqual(feelsSum?.vsActual, .colder)

        // Similar within 1 degree
        let similar = getFeelsLikeSummary(now: now, tempPeriod: temps, feelsPeriod: temps)
        XCTAssertEqual(similar?.vsActual, .similar)
    }

    func testHourlyAndDailySummaryWithSunInsertion() throws {
        let dates = makeHours(count: 30)
        let temps = try TemperaturePeriod(moments: dates.enumerated().map { i, d in
            TemperatureMoment(timeZdt: d, zone: tz, temperature: Temperature(Double(10 + (i % 12)), unit: .degreesCelsius))
        })
        let pops = try PopPeriod(moments: dates.enumerated().map { i, d in
            PopMoment(timeZdt: d, zone: tz, pop: Pop(i == 3 ? 45.0 : 0.0))
        })
        let conds = try ConditionPeriod(moments: dates.enumerated().map { i, d in
            ConditionMoment(timeZdt: d, zone: tz, condition: Condition(wmoCode: i < 6 ? 0 : 61, isDay: i >= 6 && i < 18))
        })
        let sun = try SunPeriod(moments: [
            SunMoment(timeZdt: epoch.addingTimeInterval(6.5 * 3600), zone: tz, event: .rise),
            SunMoment(timeZdt: epoch.addingTimeInterval(19.5 * 3600), zone: tz, event: .set),
        ])

        let now = epoch.addingTimeInterval(3600)
        let hourly = getHourlySummary(now: now, tempPeriod: temps, popPeriod: pops, condPeriod: conds, sunPeriod: sun)
        XCTAssertNotNil(hourly)
        // 24 hourly weather entries + 2 sun entries
        XCTAssertEqual(hourly?.count, 26)
        if let first = hourly?.first, case .weather(_, _, let isNow, _, _, _) = first {
            XCTAssertTrue(isNow)
        } else {
            XCTFail("First entry should be weather now")
        }

        let daily = getDailySummary(now: now, tempPeriod: temps, condPeriod: conds, popPeriod: pops)
        XCTAssertEqual(daily?.days.count, 2)
        XCTAssertTrue(daily?.days.first?.isToday == true)
        XCTAssertTrue(daily?.days.last?.isToday == false)
        XCTAssertEqual(daily?.days.first?.pop?.value, 45)
    }

    func testPressureTrendAndSummary() throws {
        let dates = makeHours(count: 4)
        let vals: [Double] = [1010, 1011, 1012, 1015]
        let period = try PressurePeriod(moments: dates.enumerated().map { i, d in
            PressureMoment(timeZdt: d, zone: tz, pressure: Pressure(vals[i], unit: .hectopascal))
        })
        let sum = getPressureSummary(now: epoch.addingTimeInterval(3 * 3600 + 600), pressurePeriod: period)
        XCTAssertEqual(sum?.now.value, 1015)
        XCTAssertEqual(sum?.trend, .rising)
        XCTAssertEqual(sum?.average.value ?? 0, 1012, accuracy: 0.01)

        XCTAssertEqual(getPressureTrend(past: Pressure(1015, unit: .hectopascal), now: Pressure(1013, unit: .hectopascal)), .falling)
        XCTAssertEqual(getPressureTrend(past: Pressure(1015, unit: .hectopascal), now: Pressure(1015.5, unit: .hectopascal)), .stable)
    }

    func testPrecipitationAndUvAndWindHumidityVisibilitySummaries() throws {
        let dates = makeHours(count: 72)
        let precipMoments = dates.enumerated().map { i, d -> PrecipitationMoment in
            let mm: Double = i >= 48 && i < 52 ? 3.0 : 0.0
            return PrecipitationMoment(
                timeZdt: d,
                zone: tz,
                precipitation: MixedPrecipitation(
                    rain: Rain(rainValue: mm, unit: .millimeters),
                    showers: .zeroMillimeters,
                    snow: .zeroMillimeters,
                    unit: .millimeters
                )
            )
        }
        let precipPeriod = try PrecipitationPeriod(moments: precipMoments)
        // now at hour 24 => past 24h = 0, next 24h = 0, later finds day 3 with 12mm
        let precipSum = getPrecipitationSummary(now: epoch.addingTimeInterval(24 * 3600), precipPeriod: precipPeriod)
        XCTAssertEqual(precipSum?.past.inHours, 24)
        XCTAssertEqual(precipSum?.past.total.value, 0.0)
        if let future = precipSum?.future, case .onDay(let day, let total) = future {
            XCTAssertEqual(day, LocalDayKey(year: 1970, month: 1, day: 3))
            XCTAssertEqual(total.value, 12.0, accuracy: 0.001)
        } else {
            XCTFail("Expected future precipitation on day 3")
        }

        // UV protection window starting now
        let uvValues: [Double] = [0, 5, 6, 2, 0]
        let uvPeriod = try UvIndexPeriod(moments: dates.prefix(5).enumerated().map { i, d in
            UvIndexMoment(timeZdt: d, zone: tz, uvIndex: UvIndex(uvValues[i]))
        })
        let uvSum = getUvIndexSummary(now: epoch.addingTimeInterval(3600), uvIndexPeriod: uvPeriod)
        XCTAssertEqual(uvSum?.now.value, 5)
        if let prot = uvSum?.useProtection, case .until(let end, _) = prot {
            XCTAssertEqual(end, epoch.addingTimeInterval(3 * 3600))
        } else {
            XCTFail("Expected protection until hour 3")
        }

        // Wind / Humidity / Visibility
        let windPeriod = try WindPeriod(moments: [WindMoment(timeZdt: epoch, zone: tz, wind: Wind(speed: WindSpeed(4.5, unit: .metersPerSecond), from: WindDirection(degrees: 270)))])
        let gustPeriod = try GustPeriod(moments: [GustMoment(timeZdt: epoch, zone: tz, speed: WindSpeed(8.0, unit: .metersPerSecond))])
        let wSum = getWindSummary(now: epoch, windPeriod: windPeriod, gustPeriod: gustPeriod)
        XCTAssertEqual(wSum?.windNow.from.compass, .w)
        XCTAssertEqual(wSum?.gustNow.value, 8.0)

        let humPeriod = try HumidityPeriod(moments: [HumidityMoment(timeZdt: epoch, zone: tz, humidity: Humidity(72))])
        let dewPeriod = try TemperaturePeriod(moments: [TemperatureMoment(timeZdt: epoch, zone: tz, temperature: Temperature(11.0, unit: .degreesCelsius))])
        let hSum = getHumiditySummary(now: epoch, humidityPeriod: humPeriod, dewPointPeriod: dewPeriod)
        XCTAssertEqual(hSum?.humidityNow.value, 72)
        XCTAssertEqual(hSum?.dewPointNow.value, 11.0)

        let visPeriod = try VisibilityPeriod(moments: [VisibilityMoment(timeZdt: epoch, zone: tz, visibility: Visibility(12, unit: .kilometers))])
        let vSum = getVisibilitySummary(now: epoch, visPeriod: visPeriod)
        XCTAssertEqual(vSum?.now.value, 12.0)
    }

    func testSunSummaryBranches() throws {
        let dates = makeHours(count: 30)
        let conds = try ConditionPeriod(moments: dates.map { d in
            ConditionMoment(timeZdt: d, zone: tz, condition: Condition(wmoCode: 0, isDay: true))
        })
        // Sunrise soon + sunset later same day
        let sun = try SunPeriod(moments: [
            SunMoment(timeZdt: epoch.addingTimeInterval(6 * 3600), zone: tz, event: .rise),
            SunMoment(timeZdt: epoch.addingTimeInterval(20 * 3600), zone: tz, event: .set),
        ])
        let sum = getSunSummary(now: epoch, sunPeriod: sun, condPeriod: conds)
        if let s = sum, case .sunrise(.withSunsetSoon(let rise, _, let set)) = s {
            XCTAssertEqual(rise, epoch.addingTimeInterval(6 * 3600))
            XCTAssertEqual(set, epoch.addingTimeInterval(20 * 3600))
        } else {
            XCTFail("Expected sunrise with sunset soon")
        }

        // Sunset soon (only sunset remains today; fallback second == first)
        let sumAfternoon = getSunSummary(now: epoch.addingTimeInterval(10 * 3600), sunPeriod: sun, condPeriod: conds)
        if let s = sumAfternoon, case .sunset(.withSunriseSoon(let set, _, let rise)) = s {
            XCTAssertEqual(set, epoch.addingTimeInterval(20 * 3600))
            XCTAssertEqual(rise, epoch.addingTimeInterval(20 * 3600))
        } else {
            XCTFail("Expected sunset with sunrise soon")
        }

        // Sunset with sunrise later tomorrow (sunrise >= 25h away)
        let sunMulti = try SunPeriod(moments: [
            SunMoment(timeZdt: epoch.addingTimeInterval(6 * 3600), zone: tz, event: .rise),
            SunMoment(timeZdt: epoch.addingTimeInterval(20 * 3600), zone: tz, event: .set),
            SunMoment(timeZdt: epoch.addingTimeInterval(36 * 3600), zone: tz, event: .rise),
            SunMoment(timeZdt: epoch.addingTimeInterval(50 * 3600), zone: tz, event: .set),
        ])
        let sumMultiAfternoon = getSunSummary(now: epoch.addingTimeInterval(10 * 3600), sunPeriod: sunMulti, condPeriod: conds)
        if let s = sumMultiAfternoon, case .sunset(.withSunriseLater(let set, _, let rise, _)) = s {
            XCTAssertEqual(set, epoch.addingTimeInterval(20 * 3600))
            XCTAssertEqual(rise, epoch.addingTimeInterval(36 * 3600))
        } else {
            XCTFail("Expected sunset with sunrise later tomorrow")
        }

        // Out of sight (polar day/night) when sunPeriod == nil
        let outDay = getSunSummary(now: epoch, sunPeriod: nil, condPeriod: conds)
        if let d = outDay, case .sunset(.outOfSight(let duration)) = d {
            XCTAssertEqual(duration, 30 * 3600, accuracy: 1)
        } else {
            XCTFail("Expected sunset outOfSight when isDay=true")
        }
    }
}
