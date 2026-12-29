// SPDX-License-Identifier: GPL-3.0-only
import Foundation

// MARK: - GraphTime

public struct GraphTime: Equatable {
    public enum Meta: String, Equatable, Sendable {
        case past
        case present
        case future
    }

    public let value: Date
    public let zone: TimeZone
    public let meta: Meta

    public init(hour: Date, zone: TimeZone, now: Date) {
        self.value = hour
        self.zone = zone
        let nowTrunc = truncatedToHour(now)
        let hourInstant = hour
        if hourInstant.timeIntervalSince(nowTrunc) < -0.001 {
            self.meta = .past
        } else if abs(hourInstant.timeIntervalSince(nowTrunc)) <= 0.001 {
            self.meta = .present
        } else {
            self.meta = .future
        }
    }

    public var isNow: Bool { meta == .present }
    public var isPast: Bool { meta == .past }
    public var isFuture: Bool { meta == .future }
}

// MARK: - NiceScale

public final class NiceScale {
    public let niceMin: Double
    public let niceMax: Double
    public let niceSpacing: Double
    public let niceSteps: [Double]

    public init(min: Double, max: Double, maxTicks: Int = 5) {
        let safeMaxTicks = Swift.max(maxTicks, 2)
        let rawRange = max - min
        let range: Double
        if rawRange <= 0 || !rawRange.isFinite {
            range = 1.0
        } else {
            range = Self.niceNum(srcNum: rawRange, round: false)
        }
        self.niceSpacing = Self.niceNum(srcNum: range / Double(safeMaxTicks - 1), round: true)
        let spacing = self.niceSpacing > 0 ? self.niceSpacing : 1.0
        let safeMin = min.isFinite ? min : 0.0
        let safeMax = max.isFinite ? max : 1.0
        self.niceMin = floor(safeMin / spacing) * spacing
        var computedMax = ceil(safeMax / spacing) * spacing
        if computedMax <= self.niceMin {
            computedMax = self.niceMin + spacing
        }
        self.niceMax = computedMax

        var steps: [Double] = [self.niceMin]
        var guardCount = 0
        while guardCount < 64 {
            let tick = (steps.last ?? self.niceMin) + spacing
            steps.append(tick)
            if tick >= self.niceMax - spacing * 0.0001 { break }
            guardCount += 1
        }
        self.niceSteps = steps
    }

    private static func niceNum(srcNum: Double, round: Bool) -> Double {
        let safe = srcNum > 0 ? srcNum : 1.0
        let exponent = floor(log10(safe))
        let fraction = safe / pow(10.0, exponent)
        let niceFraction: Double
        if round {
            if fraction < 1.5 { niceFraction = 1.0 }
            else if fraction < 3.0 { niceFraction = 2.0 }
            else if fraction < 7.0 { niceFraction = 5.0 }
            else { niceFraction = 10.0 }
        } else {
            if fraction <= 1.0 { niceFraction = 1.0 }
            else if fraction <= 2.0 { niceFraction = 2.0 }
            else if fraction <= 5.0 { niceFraction = 5.0 }
            else { niceFraction = 10.0 }
        }
        return niceFraction * pow(10.0, exponent)
    }
}

// MARK: - Essential Graphs (Temperature, Pop, Precipitation)

public struct TemperatureGraphPoint: Equatable {
    public let time: GraphTime
    public let temperature: Temperature
    public let condition: Condition
}

public struct TemperatureGraph: Equatable {
    public let day: LocalDayKey
    public let points: [TemperatureGraphPoint]
}

public struct TemperatureGraphs: Equatable {
    public let now: Date
    public let min: Temperature
    public let max: Temperature
    public let graphs: [TemperatureGraph]
}

public func getTemperatureGraphs(
    now: Date,
    tempPeriod: TemperaturePeriod,
    condPeriod: ConditionPeriod
) -> TemperatureGraphs? {
    let zone = tempPeriod.first.zone
    let nowDay = localDayKey(for: now, in: zone)
    guard let tempDays = tempPeriod.dayPeriodsFrom(nowDay),
          let condDays = condPeriod.dayPeriodsFrom(nowDay) else {
        return nil
    }
    let count = min(tempDays.count, condDays.count)
    var graphs: [TemperatureGraph] = []
    for i in 0..<count {
        let tempDay = tempDays[i]
        let condDay = condDays[i]
        let n = min(tempDay.count, condDay.count)
        var points: [TemperatureGraphPoint] = []
        for j in 0..<n {
            let tm = tempDay[j]
            let cm = condDay[j]
            points.append(
                TemperatureGraphPoint(
                    time: GraphTime(hour: tm.timeZdt, zone: tm.zone, now: now),
                    temperature: tm.temperature,
                    condition: cm.condition
                )
            )
        }
        graphs.append(
            TemperatureGraph(
                day: localDayKey(for: tempDay.first.timeZdt, in: zone),
                points: points
            )
        )
    }
    return TemperatureGraphs(
        now: now,
        min: tempPeriod.minimum,
        max: tempPeriod.maximum,
        graphs: graphs
    )
}

public struct TemperatureGraphNowSummary: Equatable {
    public let temp: Temperature
    public let feelsLike: Temperature
}

public struct TemperatureGraphSummary: Equatable {
    public let day: LocalDayKey
    public let minTemp: Temperature
    public let maxTemp: Temperature
    public let condition: Condition
    public let now: TemperatureGraphNowSummary?
}

public func getTemperatureGraphSummaries(
    now: Date,
    tempPeriod: TemperaturePeriod,
    feelsPeriod: TemperaturePeriod,
    condPeriod: ConditionPeriod
) -> [TemperatureGraphSummary]? {
    let zone = tempPeriod.first.zone
    let nowDay = localDayKey(for: now, in: zone)
    guard let tempDays = tempPeriod.dayPeriodsFrom(nowDay),
          let condStart = condPeriod.periodFrom(hourInclusive: now),
          let conditionDays = condStart.dayPeriodsFrom(nowDay),
          let feelsLikeNow = feelsPeriod[now]?.temperature else {
        return nil
    }
    let count = min(tempDays.count, conditionDays.count)
    var result: [TemperatureGraphSummary] = []
    for idx in 0..<count {
        let tempDay = tempDays[idx]
        let conditionDay = conditionDays[idx]
        let condition = conditionDay[now]?.condition ?? conditionDay.day ?? conditionDay.night ?? Condition(wmoCode: 0, isDay: true)
        let nowTemp = tempDay[now]?.temperature
        result.append(
            TemperatureGraphSummary(
                day: localDayKey(for: tempDay.first.timeZdt, in: zone),
                minTemp: tempDay.minimum,
                maxTemp: tempDay.maximum,
                condition: condition,
                now: nowTemp.map { TemperatureGraphNowSummary(temp: $0, feelsLike: feelsLikeNow) }
            )
        )
    }
    return result
}

public struct PopGraphPoint: Equatable {
    public let time: Date
    public let zone: TimeZone
    public let pop: Pop
    public let condition: Condition
}

public struct PopGraph: Equatable {
    public let day: LocalDayKey
    public let points: [PopGraphPoint]
}

public struct PopGraphs: Equatable {
    public let now: Date
    public let graphs: [PopGraph]
}

public func getPopGraphs(
    now: Date,
    popPeriod: PopPeriod,
    conditionPeriod: ConditionPeriod
) -> PopGraphs? {
    let zone = popPeriod.first.zone
    let nowDay = localDayKey(for: now, in: zone)
    guard let popDays = popPeriod.dayPeriodsFrom(nowDay),
          let conditionDays = conditionPeriod.dayPeriodsFrom(nowDay) else {
        return nil
    }
    let count = min(popDays.count, conditionDays.count)
    var graphs: [PopGraph] = []
    for idx in 0..<count {
        let popDay = popDays[idx]
        let condDay = conditionDays[idx]
        let n = min(popDay.count, condDay.count)
        var points: [PopGraphPoint] = []
        for i in 0..<n {
            let pm = popDay[i]
            let cm = condDay[i]
            points.append(
                PopGraphPoint(
                    time: pm.timeZdt,
                    zone: pm.zone,
                    pop: pm.pop,
                    condition: cm.condition
                )
            )
        }
        graphs.append(PopGraph(day: localDayKey(for: popDay.first.timeZdt, in: zone), points: points))
    }
    return PopGraphs(now: now, graphs: graphs)
}

public struct PrecipitationGraphPoint: Equatable {
    public let time: Date
    public let zone: TimeZone
    public let precip: MixedPrecipitation
    public let cond: Condition
}

public struct PrecipitationGraph: Equatable {
    public let day: LocalDayKey
    public let points: [PrecipitationGraphPoint]
}

public struct PrecipitationGraphs: Equatable {
    public let now: Date
    public let max: MixedPrecipitation
    public let graphs: [PrecipitationGraph]
}

public func getPrecipitationGraphs(
    now: Date,
    precipPeriod: PrecipitationPeriod,
    condPeriod: ConditionPeriod
) -> PrecipitationGraphs? {
    let zone = precipPeriod.first.zone
    let nowDay = localDayKey(for: now, in: zone)
    guard let precipDays = precipPeriod.dayPeriodsFrom(nowDay),
          let condDays = condPeriod.dayPeriodsFrom(nowDay) else {
        return nil
    }
    let count = min(precipDays.count, condDays.count)
    var graphs: [PrecipitationGraph] = []
    for dayIdx in 0..<count {
        let day = precipDays[dayIdx]
        let condDay = condDays[dayIdx]
        let n = min(day.count, condDay.count)
        var points: [PrecipitationGraphPoint] = []
        for momentIdx in 0..<n {
            let pm = day[momentIdx]
            let cm = condDay[momentIdx]
            points.append(
                PrecipitationGraphPoint(
                    time: pm.timeZdt,
                    zone: pm.zone,
                    precip: pm.precipitation,
                    cond: cm.condition
                )
            )
        }
        graphs.append(PrecipitationGraph(day: localDayKey(for: day.first.timeZdt, in: zone), points: points))
    }
    return PrecipitationGraphs(
        now: now,
        max: precipDays.map(\.max).max()!,
        graphs: graphs
    )
}

public struct TotalPrecipitationInHours: Equatable {
    public let hours: Int
    public let total: Precipitation
}

public enum PrecipitationTotal: Equatable {
    case today(day: LocalDayKey, past: TotalPrecipitationInHours, future: TotalPrecipitationInHours)
    case otherDay(day: LocalDayKey, total: Precipitation)

    public var day: LocalDayKey {
        switch self {
        case .today(let d, _, _): return d
        case .otherDay(let d, _): return d
        }
    }
}

public func getPrecipitationTotals(
    now: Date,
    precipPeriod: PrecipitationPeriod
) -> [PrecipitationTotal]? {
    let zone = precipPeriod.first.zone
    let nowDay = localDayKey(for: now, in: zone)
    guard let past = precipPeriod.periodUntil(hourExclusive: now, takeLast: 24),
          let future = precipPeriod.periodFrom(hourInclusive: now, take: 24),
          let days = precipPeriod.dayPeriodsFrom(nowDay) else {
        return nil
    }
    var totals: [PrecipitationTotal] = [
        .today(
            day: nowDay,
            past: TotalPrecipitationInHours(hours: past.count, total: past.total.reduce()),
            future: TotalPrecipitationInHours(hours: future.count, total: future.total.reduce())
        )
    ]
    for day in days.dropFirst() {
        totals.append(
            .otherDay(
                day: localDayKey(for: day.first.timeZdt, in: zone),
                total: day.total.reduce()
            )
        )
    }
    return totals
}

// MARK: - Extended Detail Graphs (Feels Like, Wind, Pressure, Humidity & Dew Point, Visibility, UV, Sun Arc)

public struct FeelsLikeGraphPoint: Equatable {
    public let time: GraphTime
    public let temperature: Temperature
    public let feelsLike: Temperature
    public let condition: Condition
}

public struct FeelsLikeGraph: Equatable {
    public let day: LocalDayKey
    public let points: [FeelsLikeGraphPoint]
}

public struct FeelsLikeGraphs: Equatable {
    public let now: Date
    public let minTemp: Temperature
    public let maxTemp: Temperature
    public let graphs: [FeelsLikeGraph]
}

public func getFeelsLikeGraphs(
    now: Date,
    tempPeriod: TemperaturePeriod,
    feelsPeriod: TemperaturePeriod,
    condPeriod: ConditionPeriod
) -> FeelsLikeGraphs? {
    let zone = tempPeriod.first.zone
    let nowDay = localDayKey(for: now, in: zone)
    guard let tempDays = tempPeriod.dayPeriodsFrom(nowDay),
          let feelsDays = feelsPeriod.dayPeriodsFrom(nowDay),
          let condDays = condPeriod.dayPeriodsFrom(nowDay) else {
        return nil
    }
    let count = min(tempDays.count, min(feelsDays.count, condDays.count))
    var graphs: [FeelsLikeGraph] = []
    for i in 0..<count {
        let tDay = tempDays[i]
        let fDay = feelsDays[i]
        let cDay = condDays[i]
        let n = min(tDay.count, min(fDay.count, cDay.count))
        var points: [FeelsLikeGraphPoint] = []
        for j in 0..<n {
            points.append(
                FeelsLikeGraphPoint(
                    time: GraphTime(hour: tDay[j].timeZdt, zone: tDay[j].zone, now: now),
                    temperature: tDay[j].temperature,
                    feelsLike: fDay[j].temperature,
                    condition: cDay[j].condition
                )
            )
        }
        graphs.append(FeelsLikeGraph(day: localDayKey(for: tDay.first.timeZdt, in: zone), points: points))
    }
    let allTemps = tempPeriod.moments.map(\.temperature) + feelsPeriod.moments.map(\.temperature)
    return FeelsLikeGraphs(
        now: now,
        minTemp: allTemps.min()!,
        maxTemp: allTemps.max()!,
        graphs: graphs
    )
}

public struct WindGraphPoint: Equatable {
    public let time: GraphTime
    public let wind: Wind
    public let gust: WindSpeed
    public let condition: Condition
}

public struct WindGraph: Equatable {
    public let day: LocalDayKey
    public let points: [WindGraphPoint]
}

public struct WindGraphs: Equatable {
    public let now: Date
    public let maxSpeed: WindSpeed
    public let graphs: [WindGraph]
}

public func getWindGraphs(
    now: Date,
    windPeriod: WindPeriod,
    gustPeriod: GustPeriod,
    condPeriod: ConditionPeriod
) -> WindGraphs? {
    let zone = windPeriod.first.zone
    let nowDay = localDayKey(for: now, in: zone)
    guard let windDays = windPeriod.dayPeriodsFrom(nowDay),
          let gustDays = gustPeriod.dayPeriodsFrom(nowDay),
          let condDays = condPeriod.dayPeriodsFrom(nowDay) else {
        return nil
    }
    let count = min(windDays.count, min(gustDays.count, condDays.count))
    var graphs: [WindGraph] = []
    for i in 0..<count {
        let wDay = windDays[i]
        let gDay = gustDays[i]
        let cDay = condDays[i]
        let n = min(wDay.count, min(gDay.count, cDay.count))
        var points: [WindGraphPoint] = []
        for j in 0..<n {
            points.append(
                WindGraphPoint(
                    time: GraphTime(hour: wDay[j].timeZdt, zone: wDay[j].zone, now: now),
                    wind: wDay[j].wind,
                    gust: gDay[j].speed,
                    condition: cDay[j].condition
                )
            )
        }
        graphs.append(WindGraph(day: localDayKey(for: wDay.first.timeZdt, in: zone), points: points))
    }
    let maxSpeed = max(windPeriod.maximumSpeed, gustPeriod.maximum)
    return WindGraphs(now: now, maxSpeed: maxSpeed, graphs: graphs)
}

public struct PressureGraphPoint: Equatable {
    public let time: GraphTime
    public let pressure: Pressure
}

public struct PressureGraph: Equatable {
    public let day: LocalDayKey
    public let points: [PressureGraphPoint]
}

public struct PressureGraphs: Equatable {
    public let now: Date
    public let minPressure: Pressure
    public let maxPressure: Pressure
    public let graphs: [PressureGraph]
}

public func getPressureGraphs(
    now: Date,
    pressurePeriod: PressurePeriod
) -> PressureGraphs? {
    let zone = pressurePeriod.first.zone
    let nowDay = localDayKey(for: now, in: zone)
    guard let days = pressurePeriod.dayPeriodsFrom(nowDay) else { return nil }
    let allValues = pressurePeriod.moments.map(\.pressure)
    let graphs: [PressureGraph] = days.map { day in
        let points = day.moments.map { m in
            PressureGraphPoint(time: GraphTime(hour: m.timeZdt, zone: m.zone, now: now), pressure: m.pressure)
        }
        return PressureGraph(day: localDayKey(for: day.first.timeZdt, in: zone), points: points)
    }
    return PressureGraphs(
        now: now,
        minPressure: allValues.min()!,
        maxPressure: allValues.max()!,
        graphs: graphs
    )
}

public struct HumidityGraphPoint: Equatable {
    public let time: GraphTime
    public let humidity: Humidity
    public let dewPoint: Temperature
}

public struct HumidityGraph: Equatable {
    public let day: LocalDayKey
    public let points: [HumidityGraphPoint]
}

public struct HumidityGraphs: Equatable {
    public let now: Date
    public let minDewPoint: Temperature
    public let maxDewPoint: Temperature
    public let graphs: [HumidityGraph]
}

public func getHumidityGraphs(
    now: Date,
    humidityPeriod: HumidityPeriod,
    dewPointPeriod: TemperaturePeriod
) -> HumidityGraphs? {
    let zone = humidityPeriod.first.zone
    let nowDay = localDayKey(for: now, in: zone)
    guard let humidDays = humidityPeriod.dayPeriodsFrom(nowDay),
          let dewDays = dewPointPeriod.dayPeriodsFrom(nowDay) else {
        return nil
    }
    let count = min(humidDays.count, dewDays.count)
    var graphs: [HumidityGraph] = []
    for i in 0..<count {
        let hDay = humidDays[i]
        let dDay = dewDays[i]
        let n = min(hDay.count, dDay.count)
        var points: [HumidityGraphPoint] = []
        for j in 0..<n {
            points.append(
                HumidityGraphPoint(
                    time: GraphTime(hour: hDay[j].timeZdt, zone: hDay[j].zone, now: now),
                    humidity: hDay[j].humidity,
                    dewPoint: dDay[j].temperature
                )
            )
        }
        graphs.append(HumidityGraph(day: localDayKey(for: hDay.first.timeZdt, in: zone), points: points))
    }
    let dewValues = dewPointPeriod.moments.map(\.temperature)
    return HumidityGraphs(
        now: now,
        minDewPoint: dewValues.min()!,
        maxDewPoint: dewValues.max()!,
        graphs: graphs
    )
}

public struct VisibilityGraphPoint: Equatable {
    public let time: GraphTime
    public let visibility: Visibility
}

public struct VisibilityGraph: Equatable {
    public let day: LocalDayKey
    public let points: [VisibilityGraphPoint]
}

public struct VisibilityGraphs: Equatable {
    public let now: Date
    public let maxVisibility: Visibility
    public let graphs: [VisibilityGraph]
}

public func getVisibilityGraphs(
    now: Date,
    visibilityPeriod: VisibilityPeriod
) -> VisibilityGraphs? {
    let zone = visibilityPeriod.first.zone
    let nowDay = localDayKey(for: now, in: zone)
    guard let days = visibilityPeriod.dayPeriodsFrom(nowDay) else { return nil }
    let graphs: [VisibilityGraph] = days.map { day in
        let points = day.moments.map { m in
            VisibilityGraphPoint(
                time: GraphTime(hour: m.timeZdt, zone: m.zone, now: now),
                visibility: m.visibility
            )
        }
        return VisibilityGraph(day: localDayKey(for: day.first.timeZdt, in: zone), points: points)
    }
    return VisibilityGraphs(
        now: now,
        maxVisibility: visibilityPeriod.maximum,
        graphs: graphs
    )
}

public struct UvGraphPoint: Equatable {
    public let time: GraphTime
    public let uvIndex: UvIndex
}

public struct UvGraph: Equatable {
    public let day: LocalDayKey
    public let points: [UvGraphPoint]
}

public struct UvGraphs: Equatable {
    public let now: Date
    public let maxUv: UvIndex
    public let graphs: [UvGraph]
}

public func getUvGraphs(
    now: Date,
    uvIndexPeriod: UvIndexPeriod
) -> UvGraphs? {
    let zone = uvIndexPeriod.first.zone
    let nowDay = localDayKey(for: now, in: zone)
    guard let days = uvIndexPeriod.dayPeriodsFrom(nowDay) else { return nil }
    let graphs: [UvGraph] = days.map { day in
        let points = day.moments.map { m in
            UvGraphPoint(
                time: GraphTime(hour: m.timeZdt, zone: m.zone, now: now),
                uvIndex: m.uvIndex
            )
        }
        return UvGraph(day: localDayKey(for: day.first.timeZdt, in: zone), points: points)
    }
    return UvGraphs(
        now: now,
        maxUv: uvIndexPeriod.maximum,
        graphs: graphs
    )
}

public struct SunArcDay: Equatable {
    public let day: LocalDayKey
    public let sunrise: Date?
    public let sunset: Date?
    public let solarNoon: Date?
    public let daylightDuration: TimeInterval?

    public init(day: LocalDayKey, sunrise: Date?, sunset: Date?, solarNoon: Date?, daylightDuration: TimeInterval?) {
        self.day = day
        self.sunrise = sunrise
        self.sunset = sunset
        self.solarNoon = solarNoon
        self.daylightDuration = daylightDuration
    }
}

public func getSunArcDays(
    now: Date,
    sunPeriod: SunPeriod?,
    condPeriod: ConditionPeriod
) -> [SunArcDay] {
    let zone = condPeriod.first.zone
    let nowDay = localDayKey(for: now, in: zone)
    guard let condDays = condPeriod.dayPeriodsFrom(nowDay) else { return [] }
    let sunMoments = sunPeriod?.moments ?? []

    return condDays.map { day in
        let key = localDayKey(for: day.first.timeZdt, in: zone)
        let dayRises = sunMoments.filter { $0.event == .rise && localDayKey(for: $0.timeZdt, in: $0.zone) == key }
        let daySets = sunMoments.filter { $0.event == .set && localDayKey(for: $0.timeZdt, in: $0.zone) == key }
        let sunrise = dayRises.first?.timeZdt
        let sunset = daySets.first?.timeZdt
        var solarNoon: Date? = nil
        var daylight: TimeInterval? = nil
        if let sunrise, let sunset {
            solarNoon = Date(timeIntervalSince1970: (sunrise.timeIntervalSince1970 + sunset.timeIntervalSince1970) / 2.0)
            daylight = sunset.timeIntervalSince(sunrise)
        }
        return SunArcDay(day: key, sunrise: sunrise, sunset: sunset, solarNoon: solarNoon, daylightDuration: daylight)
    }
}
