// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public enum WeatherIconKind: String, CaseIterable, Codable, Sendable {
    case clearDay
    case clearNight
    case partlyCloudyDay
    case partlyCloudyNight
    case overcast
    case fog
    case drizzle
    case rain
    case heavyRain
    case rainShowersDay
    case rainShowersNight
    case heavyRainShowersDay
    case heavyRainShowersNight
    case snow
    case thunderstormWithRain
    case thunderstormWithHail
    case sunrise
    case sunset
}

public struct Condition: Equatable, Hashable, Sendable, CustomStringConvertible {
    public let wmoCode: Int
    public let isDay: Bool

    public init(wmoCode: Int, isDay: Bool) {
        self.wmoCode = wmoCode
        self.isDay = isDay
    }

    public var iconKind: WeatherIconKind {
        switch wmoCode {
        case 0, 1:
            return isDay ? .clearDay : .clearNight
        case 2:
            return isDay ? .partlyCloudyDay : .partlyCloudyNight
        case 3:
            return .overcast
        case 45, 48:
            return .fog
        case 51, 53, 55, 56, 57:
            return .drizzle
        case 61, 63, 66:
            return .rain
        case 65, 67:
            return .heavyRain
        case 80, 81:
            return isDay ? .rainShowersDay : .rainShowersNight
        case 82:
            return isDay ? .heavyRainShowersDay : .heavyRainShowersNight
        case 71, 73, 75, 77, 85, 86:
            return .snow
        case 95:
            return .thunderstormWithRain
        case 96, 99:
            return .thunderstormWithHail
        default:
            return isDay ? .partlyCloudyDay : .partlyCloudyNight
        }
    }

    public var localizedDescription: String {
        switch wmoCode {
        case 0: return "Clear"
        case 1: return "Mostly clear"
        case 2: return "Partly cloudy"
        case 3: return "Overcast"
        case 45: return "Fog"
        case 48: return "Depositing rime fog"
        case 51: return "Light drizzle"
        case 53: return "Drizzle"
        case 55: return "Dense drizzle"
        case 56: return "Light freezing drizzle"
        case 57: return "Dense freezing drizzle"
        case 61: return "Light rain"
        case 63: return "Rain"
        case 65: return "Heavy rain"
        case 66: return "Light freezing rain"
        case 67: return "Heavy freezing rain"
        case 71: return "Light snow"
        case 73: return "Snow"
        case 75: return "Heavy snow"
        case 77: return "Snow grains"
        case 80: return "Light showers"
        case 81: return "Showers"
        case 82: return "Heavy showers"
        case 85: return "Light snow showers"
        case 86: return "Heavy snow showers"
        case 95: return "Thunderstorm"
        case 96: return "Thunderstorm with light hail"
        case 99: return "Thunderstorm with heavy hail"
        default: return "Weather"
        }
    }

    public var description: String {
        "\(wmoCode)\(isDay ? "d" : "n")"
    }
}

public final class ConditionMoment: Moment {
    public let condition: Condition

    public init(timeZdt: Date, zone: TimeZone, condition: Condition) {
        self.condition = condition
        super.init(timeZdt: timeZdt, zone: zone)
    }
}

public final class ConditionPeriod: HourPeriod<ConditionMoment> {
    public var day: Condition? { representative(isDay: true) }
    public var night: Condition? { representative(isDay: false) }

    public func periodFrom(hourInclusive: Date, take: Int? = nil) -> ConditionPeriod? {
        guard let list = momentsFrom(hourInclusive: hourInclusive, take: take) else { return nil }
        return try? ConditionPeriod(moments: list)
    }

    public func dayPeriodsFrom(_ dayInclusive: LocalDayKey, take: Int? = nil) -> [ConditionPeriod]? {
        guard let lists = dayMomentsFrom(dayInclusive, take: take) else { return nil }
        return lists.compactMap { try? ConditionPeriod(moments: $0) }
    }

    public func dayPeriodOn(_ day: LocalDayKey) -> ConditionPeriod? {
        guard let list = dayMomentsOn(day), let period = try? ConditionPeriod(moments: list) else { return nil }
        return period
    }

    private func representative(isDay: Bool) -> Condition? {
        let filtered = moments.filter { $0.condition.isDay == isDay }
        guard !filtered.isEmpty else { return nil }
        var counts: [Condition: Int] = [:]
        for m in filtered {
            counts[m.condition, default: 0] += 1
        }
        let hasSevereConditions = counts.keys.contains { $0.wmoCode >= 50 }
        let allTheSameCount = Set(counts.values).count == 1

        if hasSevereConditions || allTheSameCount {
            return counts.keys.max(by: { $0.wmoCode < $1.wmoCode })
        } else {
            return counts.max(by: { $0.value < $1.value })?.key
        }
    }
}
