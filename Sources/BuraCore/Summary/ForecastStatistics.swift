// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public struct PrecipitationWindow: Equatable, Sendable {
    public let start: Date
    public let end: Date
    public let hours: Int
    public let totalMM: Double
    public let peakHourlyMM: Double
    public let peakTime: Date
}

public struct DayTemperatureStats: Equatable, Sendable {
    public let day: LocalDayKey
    public let min: Temperature
    public let max: Temperature
    public let diurnalRange: Double
    public let warmestHour: Date
    public let coldestHour: Date

    public init(
        day: LocalDayKey,
        min: Temperature,
        max: Temperature,
        diurnalRange: Double,
        warmestHour: Date,
        coldestHour: Date
    ) {
        self.day = day
        self.min = min
        self.max = max
        self.diurnalRange = diurnalRange
        self.warmestHour = warmestHour
        self.coldestHour = coldestHour
    }
}

public struct ForecastStatistics: Equatable, Sendable {
    public let weeklyMinTemp: Temperature
    public let weeklyMaxTemp: Temperature
    public let weeklyAvgTemp: Temperature
    public let maxDiurnalRange: Double
    public let dayStats: [DayTemperatureStats]
    public let precipitationWindows: [PrecipitationWindow]
    public let totalPrecipitationMM: Double
    public let peakGust: WindSpeed
    public let peakGustTime: Date?
    public let peakWind: WindSpeed
    public let peakWindTime: Date?
    public let lowVisibilityHours: Int
    public let maxUvValue: UvIndex
    public let maxUvTime: Date?
    public let pressureDeltaHpa: Double

    public init(
        weeklyMinTemp: Temperature,
        weeklyMaxTemp: Temperature,
        weeklyAvgTemp: Temperature,
        maxDiurnalRange: Double,
        dayStats: [DayTemperatureStats],
        precipitationWindows: [PrecipitationWindow],
        totalPrecipitationMM: Double,
        peakGust: WindSpeed,
        peakGustTime: Date?,
        peakWind: WindSpeed,
        peakWindTime: Date?,
        lowVisibilityHours: Int,
        maxUvValue: UvIndex,
        maxUvTime: Date?,
        pressureDeltaHpa: Double
    ) {
        self.weeklyMinTemp = weeklyMinTemp
        self.weeklyMaxTemp = weeklyMaxTemp
        self.weeklyAvgTemp = weeklyAvgTemp
        self.maxDiurnalRange = maxDiurnalRange
        self.dayStats = dayStats
        self.precipitationWindows = precipitationWindows
        self.totalPrecipitationMM = totalPrecipitationMM
        self.peakGust = peakGust
        self.peakGustTime = peakGustTime
        self.peakWind = peakWind
        self.peakWindTime = peakWindTime
        self.lowVisibilityHours = lowVisibilityHours
        self.maxUvValue = maxUvValue
        self.maxUvTime = maxUvTime
        self.pressureDeltaHpa = pressureDeltaHpa
    }
}

public func computeForecastStatistics(forecast: Forecast) -> ForecastStatistics {
    let zone = forecast.temperature.first.zone
    let nowDay = localDayKey(for: forecast.temperature.first.timeZdt, in: zone)
    let dayPeriods = forecast.temperature.dayPeriodsFrom(nowDay) ?? [forecast.temperature]

    let dayStats: [DayTemperatureStats] = dayPeriods.map { period in
        let day = localDayKey(for: period.first.timeZdt, in: zone)
        let warmest = period.moments.max { $0.temperature < $1.temperature }!
        let coldest = period.moments.min { $0.temperature < $1.temperature }!
        let range = period.maximum.convert(to: .degreesCelsius).value - period.minimum.convert(to: .degreesCelsius).value
        return DayTemperatureStats(
            day: day,
            min: period.minimum,
            max: period.maximum,
            diurnalRange: range,
            warmestHour: warmest.timeZdt,
            coldestHour: coldest.timeZdt
        )
    }

    let allCelsius = forecast.temperature.moments.map { $0.temperature.convert(to: .degreesCelsius).value }
    let avgC = allCelsius.isEmpty ? 0.0 : allCelsius.reduce(0.0, +) / Double(allCelsius.count)
    let weeklyMin = Temperature(allCelsius.min() ?? 0.0, unit: .degreesCelsius).convert(to: forecast.temperature.first.temperature.unit)
    let weeklyMax = Temperature(allCelsius.max() ?? 0.0, unit: .degreesCelsius).convert(to: forecast.temperature.first.temperature.unit)
    let weeklyAvg = Temperature(avgC, unit: .degreesCelsius).convert(to: forecast.temperature.first.temperature.unit)
    let maxDiurnal = dayStats.map(\.diurnalRange).max() ?? 0.0

    let windows = detectPrecipitationWindows(period: forecast.precipitation, thresholdMM: 0.05)
    let totalPrecipMM = forecast.precipitation.moments.reduce(0.0) {
        $0 + $1.precipitation.convert(to: .millimeters).value
    }

    let peakGustMoment = forecast.gust.moments.max { $0.speed < $1.speed }
    let peakWindMoment = forecast.wind.moments.max { $0.wind.speed < $1.wind.speed }

    let lowVisHours = forecast.visibility.moments.filter { $0.visibility.meters < 4_000.0 }.count

    let maxUvMoment = forecast.uvIndex.moments.max { $0.uvIndex < $1.uvIndex }

    let firstHpa = forecast.pressure.first.pressure.convert(to: .hectopascal).value
    let lastHpa = forecast.pressure.last.pressure.convert(to: .hectopascal).value

    return ForecastStatistics(
        weeklyMinTemp: weeklyMin,
        weeklyMaxTemp: weeklyMax,
        weeklyAvgTemp: weeklyAvg,
        maxDiurnalRange: maxDiurnal,
        dayStats: dayStats,
        precipitationWindows: windows,
        totalPrecipitationMM: totalPrecipMM,
        peakGust: peakGustMoment?.speed ?? forecast.gust.maximum,
        peakGustTime: peakGustMoment?.timeZdt,
        peakWind: peakWindMoment?.wind.speed ?? forecast.wind.maximumSpeed,
        peakWindTime: peakWindMoment?.timeZdt,
        lowVisibilityHours: lowVisHours,
        maxUvValue: maxUvMoment?.uvIndex ?? forecast.uvIndex.maximum,
        maxUvTime: maxUvMoment?.timeZdt,
        pressureDeltaHpa: lastHpa - firstHpa
    )
}

public func detectPrecipitationWindows(
    period: PrecipitationPeriod,
    thresholdMM: Double = 0.05
) -> [PrecipitationWindow] {
    var windows: [PrecipitationWindow] = []
    var currentStart: Date? = nil
    var currentLast: Date? = nil
    var currentHours = 0
    var currentTotal = 0.0
    var currentPeak = 0.0
    var currentPeakTime = Date(timeIntervalSince1970: 0)

    for m in period.moments {
        let mm = m.precipitation.convert(to: .millimeters).value
        if mm > thresholdMM {
            if currentStart == nil {
                currentStart = m.timeZdt
                currentHours = 0
                currentTotal = 0.0
                currentPeak = mm
                currentPeakTime = m.timeZdt
            }
            currentLast = m.timeZdt
            currentHours += 1
            currentTotal += mm
            if mm > currentPeak {
                currentPeak = mm
                currentPeakTime = m.timeZdt
            }
        } else if let start = currentStart, let last = currentLast {
            windows.append(
                PrecipitationWindow(
                    start: start,
                    end: last.addingTimeInterval(3600),
                    hours: currentHours,
                    totalMM: currentTotal,
                    peakHourlyMM: currentPeak,
                    peakTime: currentPeakTime
                )
            )
            currentStart = nil
            currentLast = nil
        }
    }

    if let start = currentStart, let last = currentLast {
        windows.append(
            PrecipitationWindow(
                start: start,
                end: last.addingTimeInterval(3600),
                hours: currentHours,
                totalMM: currentTotal,
                peakHourlyMM: currentPeak,
                peakTime: currentPeakTime
            )
        )
    }

    return windows
}

public struct DaylightDelta: Equatable, Sendable {
    public let todayDaylight: TimeInterval
    public let tomorrowDaylight: TimeInterval
    public let deltaSeconds: TimeInterval
    public let trendDescription: String

    public init(todayDaylight: TimeInterval, tomorrowDaylight: TimeInterval, deltaSeconds: TimeInterval, trendDescription: String) {
        self.todayDaylight = todayDaylight
        self.tomorrowDaylight = tomorrowDaylight
        self.deltaSeconds = deltaSeconds
        self.trendDescription = trendDescription
    }
}

public func computeDaylightDelta(days: [SunArcDay]) -> DaylightDelta? {
    guard days.count >= 2,
          let d1 = days[0].daylightDuration,
          let d2 = days[1].daylightDuration else {
        return nil
    }
    let delta = d2 - d1
    let absMin = Int(abs(delta).rounded() / 60.0)
    let desc: String
    if absMin < 1 {
        desc = "Daylight duration is virtually unchanged tomorrow."
    } else if delta > 0 {
        desc = "Daylight grows by \(absMin) min tomorrow."
    } else {
        desc = "Daylight shrinks by \(absMin) min tomorrow."
    }
    return DaylightDelta(
        todayDaylight: d1,
        tomorrowDaylight: d2,
        deltaSeconds: delta,
        trendDescription: desc
    )
}

public struct HumidityComfortPoint: Equatable, Sendable {
    public let time: Date
    public let humidity: Humidity
    public let dewPoint: Temperature
    public let comfort: DewPointComfort
}

public func analyzeHumidityComfort(humidityPeriod: HumidityPeriod, dewPointPeriod: TemperaturePeriod) -> [HumidityComfortPoint] {
    let count = min(humidityPeriod.count, dewPointPeriod.count)
    var points: [HumidityComfortPoint] = []
    for i in 0..<count {
        let hm = humidityPeriod[i]
        let dm = dewPointPeriod[i]
        points.append(
            HumidityComfortPoint(
                time: hm.timeZdt,
                humidity: hm.humidity,
                dewPoint: dm.temperature,
                comfort: classifyDewPointComfort(dm.temperature)
            )
        )
    }
    return points
}
