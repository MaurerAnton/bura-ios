// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public struct Humidity: Comparable, Hashable, Sendable, CustomStringConvertible {
    public let value: Double

    public init(_ value: Double) {
        self.value = value
    }

    public static func + (lhs: Humidity, rhs: Humidity) -> Humidity {
        Humidity(lhs.value + rhs.value)
    }

    public static func / (lhs: Humidity, rhs: Int) -> Humidity {
        Humidity(lhs.value / Double(rhs))
    }

    public static func < (lhs: Humidity, rhs: Humidity) -> Bool {
        lhs.value < rhs.value
    }

    public var description: String {
        String(format: "%.2f%%", value)
    }
}

public final class HumidityMoment: Moment {
    public let humidity: Humidity

    public init(timeZdt: Date, zone: TimeZone, humidity: Humidity) {
        self.humidity = humidity
        super.init(timeZdt: timeZdt, zone: zone)
    }
}

public final class HumidityPeriod: HourPeriod<HumidityMoment> {
    public var average: Humidity {
        moments.map(\.humidity).reduce(moments[0].humidity, +) / count
    }

    public func dayPeriodsFrom(_ dayInclusive: LocalDayKey, take: Int? = nil) -> [HumidityPeriod]? {
        guard let lists = dayMomentsFrom(dayInclusive, take: take) else { return nil }
        return lists.compactMap { try? HumidityPeriod(moments: $0) }
    }
}

public struct Pop: Comparable, Hashable, Sendable, CustomStringConvertible {
    public let preciseValue: Double
    public let value: Int

    public init(_ preciseValue: Double) {
        self.preciseValue = preciseValue
        self.value = Int((preciseValue / 5.0).rounded()) * 5
    }

    public static func < (lhs: Pop, rhs: Pop) -> Bool {
        lhs.value < rhs.value
    }

    public var description: String {
        "\(value)%"
    }
}

public final class PopMoment: Moment {
    public let pop: Pop

    public init(timeZdt: Date, zone: TimeZone, pop: Pop) {
        self.pop = pop
        super.init(timeZdt: timeZdt, zone: zone)
    }
}

public final class PopPeriod: HourPeriod<PopMoment> {
    public var maximum: Pop {
        moments.map(\.pop).max()!
    }

    public var minimum: Pop {
        moments.map(\.pop).min()!
    }

    public func periodFrom(hourInclusive: Date, take: Int? = nil) -> PopPeriod? {
        guard let list = momentsFrom(hourInclusive: hourInclusive, take: take) else { return nil }
        return try? PopPeriod(moments: list)
    }

    public func dayPeriodsFrom(_ dayInclusive: LocalDayKey, take: Int? = nil) -> [PopPeriod]? {
        guard let lists = dayMomentsFrom(dayInclusive, take: take) else { return nil }
        return lists.compactMap { try? PopPeriod(moments: $0) }
    }

    public func dayPeriodOn(_ day: LocalDayKey) -> PopPeriod? {
        guard let list = dayMomentsOn(day), let period = try? PopPeriod(moments: list) else { return nil }
        return period
    }
}
