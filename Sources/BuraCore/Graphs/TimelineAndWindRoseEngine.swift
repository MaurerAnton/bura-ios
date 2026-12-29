// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public struct WindRoseSector: Equatable, Sendable {
    public let compass: WindDirection.Compass
    public let sampleCount: Int
    public let averageSpeed: WindSpeed
    public let maxSpeed: WindSpeed
    public let frequencyFraction: Double

    public init(
        compass: WindDirection.Compass,
        sampleCount: Int,
        averageSpeed: WindSpeed,
        maxSpeed: WindSpeed,
        frequencyFraction: Double
    ) {
        self.compass = compass
        self.sampleCount = sampleCount
        self.averageSpeed = averageSpeed
        self.maxSpeed = maxSpeed
        self.frequencyFraction = frequencyFraction
    }
}

public func computeWindRose(period: WindPeriod) -> [WindRoseSector] {
    let total = max(period.count, 1)
    let unit = period.first.wind.speed.unit
    var buckets: [WindDirection.Compass: [WindSpeed]] = [:]
    for m in period.moments {
        buckets[m.wind.from.compass, default: []].append(m.wind.speed)
    }
    return WindDirection.Compass.allCases.map { dir in
        let speeds = buckets[dir] ?? []
        let avgMps = speeds.isEmpty ? 0.0 : speeds.map(\.metersPerSecond).reduce(0.0, +) / Double(speeds.count)
        let maxMps = speeds.map(\.metersPerSecond).max() ?? 0.0
        return WindRoseSector(
            compass: dir,
            sampleCount: speeds.count,
            averageSpeed: WindSpeed(avgMps, unit: .metersPerSecond).convert(to: unit),
            maxSpeed: WindSpeed(maxMps, unit: .metersPerSecond).convert(to: unit),
            frequencyFraction: Double(speeds.count) / Double(total)
        )
    }
}

public func dominantWindSector(period: WindPeriod) -> WindRoseSector? {
    computeWindRose(period: period).max { a, b in
        if a.sampleCount != b.sampleCount { return a.sampleCount < b.sampleCount }
        return a.averageSpeed.metersPerSecond < b.averageSpeed.metersPerSecond
    }
}

public struct HourlyComfortSlot: Equatable, Sendable {
    public let time: Date
    public let zone: TimeZone
    public let temperature: Temperature
    public let feelsLike: Temperature
    public let pop: Pop
    public let uvIndex: UvIndex
    public let humidity: Humidity
    public let condition: Condition
    public let clothingAdvice: String

    public init(
        time: Date,
        zone: TimeZone,
        temperature: Temperature,
        feelsLike: Temperature,
        pop: Pop,
        uvIndex: UvIndex,
        humidity: Humidity,
        condition: Condition,
        clothingAdvice: String
    ) {
        self.time = time
        self.zone = zone
        self.temperature = temperature
        self.feelsLike = feelsLike
        self.pop = pop
        self.uvIndex = uvIndex
        self.humidity = humidity
        self.condition = condition
        self.clothingAdvice = clothingAdvice
    }
}

public func buildHourlyComfortTimeline(
    now: Date,
    forecast: Forecast,
    hours: Int = 24
) -> [HourlyComfortSlot] {
    let count = min(
        hours,
        min(
            forecast.temperature.count,
            min(forecast.feelsLike.count, min(forecast.pop.count, min(forecast.uvIndex.count, forecast.humidity.count)))
        )
    )
    guard count > 0 else { return [] }
    let nowTrunc = truncatedToHour(now)
    let startIdx = forecast.temperature.moments.firstIndex { truncatedToHour($0.timeZdt) >= nowTrunc } ?? 0
    let endIdx = min(startIdx + count, count)
    guard startIdx < endIdx else { return [] }

    var slots: [HourlyComfortSlot] = []
    for i in startIdx..<endIdx {
        let tm = forecast.temperature[i]
        let fm = forecast.feelsLike[i]
        let popM = forecast.pop[i]
        let uvM = forecast.uvIndex[i]
        let hm = forecast.humidity[i]
        let cm = forecast.condition[i]
        let advice = computeClothingSummary(
            tempC: fm.temperature.convert(to: .degreesCelsius).value,
            windMps: 2.0,
            hasPrecip: popM.pop.value >= 40
        )
        slots.append(
            HourlyComfortSlot(
                time: tm.timeZdt,
                zone: tm.zone,
                temperature: tm.temperature,
                feelsLike: fm.temperature,
                pop: popM.pop,
                uvIndex: uvM.uvIndex,
                humidity: hm.humidity,
                condition: cm.condition,
                clothingAdvice: advice
            )
        )
    }
    return slots
}

public struct DailyComfortBand: Equatable, Sendable {
    public let day: LocalDayKey
    public let minTemp: Temperature
    public let maxTemp: Temperature
    public let peakPop: Pop
    public let maxUv: UvIndex
    public let summaryText: String

    public init(day: LocalDayKey, minTemp: Temperature, maxTemp: Temperature, peakPop: Pop, maxUv: UvIndex, summaryText: String) {
        self.day = day
        self.minTemp = minTemp
        self.maxTemp = maxTemp
        self.peakPop = peakPop
        self.maxUv = maxUv
        self.summaryText = summaryText
    }
}

public func computeDailyComfortBands(now: Date, forecast: Forecast) -> [DailyComfortBand] {
    let zone = forecast.temperature.first.zone
    let nowDay = localDayKey(for: now, in: zone)
    guard let tempDays = forecast.temperature.dayPeriodsFrom(nowDay),
          let popDays = forecast.pop.dayPeriodsFrom(nowDay),
          let uvDays = forecast.uvIndex.dayPeriodsFrom(nowDay) else {
        return []
    }
    let count = min(tempDays.count, min(popDays.count, uvDays.count))
    var bands: [DailyComfortBand] = []
    for i in 0..<count {
        let tDay = tempDays[i]
        let pDay = popDays[i]
        let uDay = uvDays[i]
        let avgC = tDay.moments.map { $0.temperature.convert(to: .degreesCelsius).value }.reduce(0, +) / Double(max(tDay.count, 1))
        let text = computeClothingSummary(
            tempC: avgC,
            windMps: 2.5,
            hasPrecip: pDay.maximum.value >= 40
        )
        bands.append(
            DailyComfortBand(
                day: localDayKey(for: tDay.first.timeZdt, in: zone),
                minTemp: tDay.minimum,
                maxTemp: tDay.maximum,
                peakPop: pDay.maximum,
                maxUv: uDay.maximum,
                summaryText: text
            )
        )
    }
    return bands
}

public extension Array where Element == Place {
    /// Moves an item from one position to another while preserving uniqueness by coordinates.
    func reordered(fromOffsets: IndexSet, toOffset: Int) -> [Place] {
        var copy = self
        let moving = fromOffsets.sorted().compactMap { $0 < copy.count ? copy[$0] : nil }
        for idx in fromOffsets.sorted(by: >) where idx < copy.count {
            copy.remove(at: idx)
        }
        let adjustedDest = Swift.min(Swift.max(toOffset, 0), copy.count)
        copy.insert(contentsOf: moving, at: adjustedDest)
        return copy
    }

    var uniqueByCoordinates: [Place] {
        var seen = Set<Coordinates>()
        var out: [Place] = []
        for p in self {
            if seen.insert(p.location.coordinates).inserted {
                out.append(p)
            }
        }
        return out
    }
}
