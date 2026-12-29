// SPDX-License-Identifier: GPL-3.0-only
import Foundation

// MARK: - Now Summary

public struct NowSummary: Equatable {
    public let temp: Temperature
    public let feelsLike: Temperature
    public let minTemp: Temperature
    public let maxTemp: Temperature
    public let cond: Condition
}

public func getNowSummary(
    now: Date,
    tempPeriod: TemperaturePeriod,
    feelsPeriod: TemperaturePeriod,
    condPeriod: ConditionPeriod
) -> NowSummary? {
    let dayKey = localDayKey(for: now, in: tempPeriod.first.zone)
    guard let tempToday = tempPeriod.dayPeriodOn(dayKey) else { return nil }
    guard let temp = tempPeriod[now]?.temperature else { return nil }
    guard let feelsLike = feelsPeriod[now]?.temperature else { return nil }
    guard let cond = condPeriod[now]?.condition else { return nil }
    return NowSummary(
        temp: temp,
        feelsLike: feelsLike,
        minTemp: tempToday.minimum,
        maxTemp: tempToday.maximum,
        cond: cond
    )
}

// MARK: - Hourly Summary

public enum HourSummary: Equatable {
    case weather(time: Date, zone: TimeZone, isNow: Bool, temp: Temperature, pop: Pop?, desc: Condition)
    case sun(time: Date, zone: TimeZone, event: SunEvent)

    public var time: Date {
        switch self {
        case .weather(let t, _, _, _, _, _): return t
        case .sun(let t, _, _): return t
        }
    }
}

public func getHourlySummary(
    now: Date,
    tempPeriod: TemperaturePeriod,
    popPeriod: PopPeriod,
    condPeriod: ConditionPeriod,
    sunPeriod: SunPeriod?
) -> [HourSummary]? {
    guard let futureTemps = tempPeriod.periodFrom(hourInclusive: now, take: 24),
          let futurePops = popPeriod.periodFrom(hourInclusive: now, take: 24),
          let futureDesc = condPeriod.periodFrom(hourInclusive: now, take: 24) else {
        return nil
    }
    let count = min(futureTemps.count, min(futurePops.count, futureDesc.count))
    var combined: [HourSummary] = []
    for i in 0..<count {
        let t = futureTemps[i]
        let p = futurePops[i].pop
        combined.append(
            .weather(
                time: t.timeZdt,
                zone: t.zone,
                isNow: i == 0,
                temp: t.temperature,
                pop: p.value > 0 ? p : nil,
                desc: futureDesc[i].condition
            )
        )
    }
    if let sunPeriod, let suns = sunPeriod.momentsFrom(time: now, takeMomentsUpToHoursInFuture: 24) {
        for s in suns {
            combined.append(.sun(time: s.timeZdt, zone: s.zone, event: s.event))
        }
    }
    return combined.sorted { $0.time < $1.time }
}

// MARK: - Daily Summary

public struct DaySummary: Equatable {
    public let isToday: Bool
    public let time: LocalDayKey
    public let timeZone: TimeZone
    public let tempNow: Temperature?
    public let min: Temperature
    public let max: Temperature
    public let pop: Pop?
    public let desc: Condition
}

public struct DailySummary: Equatable {
    public let minTemp: Temperature
    public let maxTemp: Temperature
    public let days: [DaySummary]
}

public func getDailySummary(
    now: Date,
    tempPeriod: TemperaturePeriod,
    condPeriod: ConditionPeriod,
    popPeriod: PopPeriod
) -> DailySummary? {
    let zone = tempPeriod.first.zone
    let nowDay = localDayKey(for: now, in: zone)
    guard let futureTempDays = tempPeriod.dayPeriodsFrom(nowDay),
          let popStart = popPeriod.periodFrom(hourInclusive: now),
          let popDays = popStart.dayPeriodsFrom(nowDay),
          let descStart = condPeriod.periodFrom(hourInclusive: now),
          let descDays = descStart.dayPeriodsFrom(nowDay) else {
        return nil
    }
    let count = min(futureTempDays.count, min(popDays.count, descDays.count))
    var days: [DaySummary] = []
    for i in 0..<count {
        let tempDay = futureTempDays[i]
        let popDay = popDays[i]
        let descDay = descDays[i]
        let maxPop = popDay.maximum
        let desc = descDay.day ?? descDay.night
        guard let desc else { return nil }
        days.append(
            DaySummary(
                isToday: i == 0,
                time: localDayKey(for: tempDay.first.timeZdt, in: zone),
                timeZone: zone,
                tempNow: tempDay[now]?.temperature,
                min: tempDay.minimum,
                max: tempDay.maximum,
                pop: maxPop.value > 0 ? maxPop : nil,
                desc: desc
            )
        )
    }
    let minTemp = futureTempDays.map(\.minimum).min()!
    let maxTemp = futureTempDays.map(\.maximum).max()!
    return DailySummary(minTemp: minTemp, maxTemp: maxTemp, days: days)
}

// MARK: - Feels Like Summary

public enum FeelsVsActual: String, Equatable, Sendable {
    case colder
    case cooler
    case similar
    case warmer
    case hotter
}

public struct FeelsLikeSummary: Equatable {
    public let feelsLikeNow: Temperature
    public let actualNow: Temperature
    public let vsActual: FeelsVsActual
}

public func getFeelsLikeSummary(
    now: Date,
    tempPeriod: TemperaturePeriod,
    feelsPeriod: TemperaturePeriod
) -> FeelsLikeSummary? {
    guard let feelsNow = feelsPeriod[now]?.temperature,
          let actualNow = tempPeriod[now]?.temperature else {
        return nil
    }
    return FeelsLikeSummary(
        feelsLikeNow: feelsNow,
        actualNow: actualNow,
        vsActual: calculateComparedToActual(actualTemp: actualNow, feelsLikeTemp: feelsNow)
    )
}

private func calculateComparedToActual(actualTemp: Temperature, feelsLikeTemp: Temperature) -> FeelsVsActual {
    let actualC = actualTemp.convert(to: .degreesCelsius).value
    let feelsC = feelsLikeTemp.convert(to: .degreesCelsius).value
    if abs(feelsC - actualC) < 1.0 {
        return .similar
    }
    if feelsC <= 10.0 {
        return feelsC < actualC ? .colder : .warmer
    } else if feelsC <= 25.0 {
        return feelsC < actualC ? .cooler : .warmer
    } else {
        return feelsC < actualC ? .cooler : .hotter
    }
}

// MARK: - Precipitation Summary

public struct PastPrecipitation: Equatable {
    public let inHours: Int
    public let total: Precipitation
}

public enum FuturePrecipitation: Equatable {
    case inHours(inHours: Int, total: Precipitation)
    case onDay(onDay: LocalDayKey, total: Precipitation)
    case none(inDays: Int)
}

public struct PrecipitationSummary: Equatable {
    public let past: PastPrecipitation
    public let future: FuturePrecipitation
}

public func getPrecipitationSummary(
    now: Date,
    precipPeriod: PrecipitationPeriod
) -> PrecipitationSummary? {
    guard let past = calculatePastPrecipitation(now: now, period: precipPeriod),
          let future = calculateFuturePrecipitation(now: now, period: precipPeriod) else {
        return nil
    }
    return PrecipitationSummary(past: past, future: future)
}

private func calculatePastPrecipitation(now: Date, period: PrecipitationPeriod) -> PastPrecipitation? {
    guard let past = period.periodUntil(hourExclusive: now, takeLast: 24) else { return nil }
    return PastPrecipitation(inHours: past.count, total: past.total.reduce())
}

private func calculateFuturePrecipitation(now: Date, period: PrecipitationPeriod) -> FuturePrecipitation? {
    guard let soon = calculateFutureSoon(now: now, period: period) else { return nil }
    guard let later = calculateFutureLater(now: now, period: period) else { return soon }
    if case .inHours(_, let total) = soon, total.value > 0 {
        return soon
    }
    return later
}

private func calculateFutureSoon(now: Date, period: PrecipitationPeriod) -> FuturePrecipitation? {
    guard let future = period.periodFrom(hourInclusive: now, take: 24) else { return nil }
    return FuturePrecipitation.inHours(inHours: future.count, total: future.total.reduce())
}

private func calculateFutureLater(now: Date, period: PrecipitationPeriod) -> FuturePrecipitation? {
    let zone = period.first.zone
    let after = now.addingTimeInterval(25.0 * 3600.0)
    guard let start = period.periodFrom(hourInclusive: after),
          let days = start.dayPeriodsFrom(localDayKey(for: after, in: zone)) else {
        return nil
    }
    if let firstPrecip = days.first(where: { $0.total.value > 0 }) {
        return .onDay(onDay: localDayKey(for: firstPrecip.first.timeZdt, in: zone), total: firstPrecip.total.reduce())
    }
    return .none(inDays: days.count)
}

// MARK: - UV Index Summary

public enum UseProtection: Equatable {
    case fromUntil(startInclusive: Date, endExclusive: Date, zone: TimeZone)
    case until(endExclusive: Date, zone: TimeZone)
    case untilEndOfDay
    case fromUntilEndOfDay(startInclusive: Date, zone: TimeZone)
    case none
}

public struct UvIndexSummary: Equatable {
    public let now: UvIndex
    public let useProtection: UseProtection
}

public func getUvIndexSummary(
    now: Date,
    uvIndexPeriod: UvIndexPeriod
) -> UvIndexSummary? {
    let zone = uvIndexPeriod.first.zone
    guard let today = uvIndexPeriod.dayPeriodOn(localDayKey(for: now, in: zone)),
          let futureUv = today.periodFrom(hourInclusive: now) else {
        return nil
    }
    let protection: UseProtection
    if let firstWindow = futureUv.protectionWindows.first {
        let nowTrunc = truncatedToHour(now)
        let startTrunc = truncatedToHour(firstWindow.startInclusive)
        if abs(startTrunc.timeIntervalSince(nowTrunc)) < 0.001 {
            if let end = firstWindow.endExclusive, let endZone = firstWindow.endZone {
                protection = .until(endExclusive: end, zone: endZone)
            } else {
                protection = .untilEndOfDay
            }
        } else {
            if let end = firstWindow.endExclusive, let endZone = firstWindow.endZone {
                protection = .fromUntil(startInclusive: firstWindow.startInclusive, endExclusive: end, zone: endZone)
            } else {
                protection = .fromUntilEndOfDay(startInclusive: firstWindow.startInclusive, zone: firstWindow.startZone)
            }
        }
    } else {
        protection = .none
    }
    guard let nowUv = uvIndexPeriod[now]?.uvIndex else { return nil }
    return UvIndexSummary(now: nowUv, useProtection: protection)
}

// MARK: - Wind Summary

public struct WindSummary: Equatable {
    public let windNow: Wind
    public let gustNow: WindSpeed

    public init(windNow: Wind, gustNow: WindSpeed) {
        self.windNow = windNow
        self.gustNow = gustNow
    }
}

public func getWindSummary(
    now: Date,
    windPeriod: WindPeriod,
    gustPeriod: GustPeriod
) -> WindSummary? {
    guard let windNow = windPeriod[now]?.wind,
          let gustNow = gustPeriod[now]?.speed else {
        return nil
    }
    return WindSummary(windNow: windNow, gustNow: gustNow)
}

// MARK: - Pressure Summary

public enum PressureTrend: String, Equatable, Sendable {
    case rising
    case falling
    case stable
}

public struct PressureSummary: Equatable {
    public let now: Pressure
    public let average: Pressure
    public let trend: PressureTrend
}

public func getPressureTrend(past: Pressure, now: Pressure) -> PressureTrend {
    let diffHpa = now.convert(to: .hectopascal).value - past.convert(to: .hectopascal).value
    if diffHpa <= -1.0 { return .falling }
    if diffHpa >= 1.0 { return .rising }
    return .stable
}

public func getPressureSummary(
    now: Date,
    pressurePeriod: PressurePeriod
) -> PressureSummary? {
    let zone = pressurePeriod.first.zone
    guard let pressureToday = pressurePeriod.dayOn(localDayKey(for: now, in: zone)),
          let pressureNow = pressurePeriod[now]?.pressure,
          let pastSlice = pressurePeriod.periodUntil(hourExclusive: now, takeLast: 2) else {
        return nil
    }
    let pastPressure = pastSlice.first.pressure
    let trend = getPressureTrend(past: pastPressure, now: pressureNow)
    return PressureSummary(now: pressureNow, average: pressureToday.average, trend: trend)
}

// MARK: - Humidity Summary

public struct HumiditySummary: Equatable {
    public let humidityNow: Humidity
    public let dewPointNow: Temperature
}

public func getHumiditySummary(
    now: Date,
    humidityPeriod: HumidityPeriod,
    dewPointPeriod: TemperaturePeriod
) -> HumiditySummary? {
    guard let humidityNow = humidityPeriod[now]?.humidity,
          let dewPointNow = dewPointPeriod[now]?.temperature else {
        return nil
    }
    return HumiditySummary(humidityNow: humidityNow, dewPointNow: dewPointNow)
}

// MARK: - Visibility Summary

public struct VisibilitySummary: Equatable {
    public let now: Visibility
}

public func getVisibilitySummary(
    now: Date,
    visPeriod: VisibilityPeriod
) -> VisibilitySummary? {
    guard let vis = visPeriod[now]?.visibility else { return nil }
    return VisibilitySummary(now: vis)
}

// MARK: - Sun Summary

private let sunLaterHourThreshold = 25

public enum Sunrise: Equatable {
    case withSunsetSoon(time: Date, zone: TimeZone, sunset: Date)
    case withSunsetLater(time: Date, zone: TimeZone, sunset: Date, sunsetZone: TimeZone)
    case later(time: Date, zone: TimeZone)
    case outOfSight(forDuration: TimeInterval)
}

public enum Sunset: Equatable {
    case withSunriseSoon(time: Date, zone: TimeZone, sunrise: Date)
    case withSunriseLater(time: Date, zone: TimeZone, sunrise: Date, sunriseZone: TimeZone)
    case later(time: Date, zone: TimeZone)
    case outOfSight(forDuration: TimeInterval)
}

public enum SunSummary: Equatable {
    case sunrise(Sunrise)
    case sunset(Sunset)
}

public func getSunSummary(
    now: Date,
    sunPeriod: SunPeriod?,
    condPeriod: ConditionPeriod
) -> SunSummary? {
    if let futureSun = sunPeriod?.momentsFrom(time: now), let first = futureSun.first {
        if first.event == .rise {
            return .sunrise(computeSunrise(now: now, futureSun: futureSun, firstSun: first))
        } else {
            return .sunset(computeSunset(now: now, futureSun: futureSun, firstSun: first))
        }
    }
    return outOfSightSun(now: now, condPeriod: condPeriod)
}

private func outOfSightSun(now: Date, condPeriod: ConditionPeriod) -> SunSummary? {
    guard let futureDesc = condPeriod.periodFrom(hourInclusive: now),
          let nowMoment = futureDesc[now] else {
        return nil
    }
    let isDayNow = nowMoment.condition.isDay
    let lastMoment = futureDesc.last.timeZdt
    let duration = lastMoment.timeIntervalSince(now) + 3600.0
    if isDayNow {
        return .sunset(.outOfSight(forDuration: duration))
    } else {
        return .sunrise(.outOfSight(forDuration: duration))
    }
}

private func computeSunrise(now: Date, futureSun: [SunMoment], firstSun: SunMoment) -> Sunrise {
    let sunrise = firstSun.timeZdt
    if hoursBetween(now, sunrise) >= sunLaterHourThreshold {
        return .later(time: sunrise, zone: firstSun.zone)
    }
    let second = futureSun.count > 1 ? futureSun[1] : firstSun
    let sunset = second.timeZdt
    if hoursBetween(now, sunset) < sunLaterHourThreshold {
        return .withSunsetSoon(time: sunrise, zone: firstSun.zone, sunset: sunset)
    } else {
        return .withSunsetLater(time: sunrise, zone: firstSun.zone, sunset: sunset, sunsetZone: second.zone)
    }
}

private func computeSunset(now: Date, futureSun: [SunMoment], firstSun: SunMoment) -> Sunset {
    let sunset = firstSun.timeZdt
    if hoursBetween(now, sunset) >= sunLaterHourThreshold {
        return .later(time: sunset, zone: firstSun.zone)
    }
    let second = futureSun.count > 1 ? futureSun[1] : firstSun
    let sunrise = second.timeZdt
    if hoursBetween(now, sunrise) < sunLaterHourThreshold {
        return .withSunriseSoon(time: sunset, zone: firstSun.zone, sunrise: sunrise)
    } else {
        return .withSunriseLater(time: sunset, zone: firstSun.zone, sunrise: sunrise, sunriseZone: second.zone)
    }
}
