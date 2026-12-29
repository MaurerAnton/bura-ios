// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public struct Temperature: Comparable, Hashable, Sendable, CustomStringConvertible {
    public enum Unit: String, CaseIterable, Codable, Sendable {
        case degreesCelsius
        case degreesFahrenheit
    }

    public let value: Double
    public let unit: Unit
    public let degreesCelsius: Double

    public init(_ value: Double, unit: Unit) {
        self.value = value
        self.unit = unit
        switch unit {
        case .degreesCelsius:
            self.degreesCelsius = value
        case .degreesFahrenheit:
            self.degreesCelsius = (value - 32.0) * 5.0 / 9.0
        }
    }

    public func convert(to newUnit: Unit) -> Temperature {
        switch newUnit {
        case .degreesCelsius:
            return Temperature(degreesCelsius, unit: .degreesCelsius)
        case .degreesFahrenheit:
            return Temperature(degreesCelsius * 1.8 + 32.0, unit: .degreesFahrenheit)
        }
    }

    public static func + (lhs: Temperature, rhs: Temperature) -> Temperature {
        Temperature(lhs.degreesCelsius + rhs.degreesCelsius, unit: .degreesCelsius).convert(to: lhs.unit)
    }

    public static func < (lhs: Temperature, rhs: Temperature) -> Bool {
        lhs.degreesCelsius < rhs.degreesCelsius
    }

    public static func == (lhs: Temperature, rhs: Temperature) -> Bool {
        abs(lhs.degreesCelsius - rhs.degreesCelsius) < 0.0001 && lhs.value == rhs.value && lhs.unit == rhs.unit
    }

    public var description: String {
        let suffix = unit == .degreesCelsius ? "°C" : "°F"
        return String(format: "%.2f%@", value, suffix)
    }
}

public final class TemperatureMoment: Moment {
    public let temperature: Temperature

    public init(timeZdt: Date, zone: TimeZone, temperature: Temperature) {
        self.temperature = temperature
        super.init(timeZdt: timeZdt, zone: zone)
    }
}

public final class TemperaturePeriod: HourPeriod<TemperatureMoment> {
    public var minimum: Temperature {
        moments.map(\.temperature).min()!
    }

    public var maximum: Temperature {
        moments.map(\.temperature).max()!
    }

    public func dayPeriodOn(_ day: LocalDayKey) -> TemperaturePeriod? {
        guard let list = dayMomentsOn(day), let period = try? TemperaturePeriod(moments: list) else {
            return nil
        }
        return period
    }

    public func periodFrom(hourInclusive: Date, take: Int? = nil) -> TemperaturePeriod? {
        guard let list = momentsFrom(hourInclusive: hourInclusive, take: take), let period = try? TemperaturePeriod(moments: list) else {
            return nil
        }
        return period
    }

    public func dayPeriodsFrom(_ dayInclusive: LocalDayKey, take: Int? = nil) -> [TemperaturePeriod]? {
        guard let lists = dayMomentsFrom(dayInclusive, take: take) else { return nil }
        return lists.compactMap { try? TemperaturePeriod(moments: $0) }
    }

    public func convert(to unit: Temperature.Unit) -> TemperaturePeriod {
        if first.temperature.unit == unit { return self }
        let converted = moments.map {
            TemperatureMoment(timeZdt: $0.timeZdt, zone: $0.zone, temperature: $0.temperature.convert(to: unit))
        }
        return try! TemperaturePeriod(moments: converted)
    }
}
