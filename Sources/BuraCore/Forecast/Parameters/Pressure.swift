// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public struct Pressure: Comparable, Hashable, Sendable, CustomStringConvertible {
    public enum Unit: String, CaseIterable, Codable, Sendable {
        case hectopascal
        case inchesOfMercury
        case millimetersOfMercury
    }

    public let value: Double
    public let unit: Unit
    public let hectopascal: Double

    public init(_ value: Double, unit: Unit) {
        self.value = value
        self.unit = unit
        switch unit {
        case .hectopascal:
            self.hectopascal = value
        case .inchesOfMercury:
            self.hectopascal = value * 33.86389
        case .millimetersOfMercury:
            self.hectopascal = value * 1.33322
        }
    }

    public func convert(to newUnit: Unit) -> Pressure {
        let factor: Double
        switch newUnit {
        case .hectopascal: factor = 1.0
        case .inchesOfMercury: factor = 0.02953
        case .millimetersOfMercury: factor = 0.750062
        }
        return Pressure(hectopascal * factor, unit: newUnit)
    }

    public static func + (lhs: Pressure, rhs: Pressure) -> Pressure {
        Pressure(lhs.hectopascal + rhs.hectopascal, unit: .hectopascal).convert(to: lhs.unit)
    }

    public static func / (lhs: Pressure, rhs: Int) -> Pressure {
        Pressure(lhs.hectopascal / Double(rhs), unit: .hectopascal).convert(to: lhs.unit)
    }

    public static func < (lhs: Pressure, rhs: Pressure) -> Bool {
        lhs.hectopascal < rhs.hectopascal
    }

    public static func == (lhs: Pressure, rhs: Pressure) -> Bool {
        abs(lhs.hectopascal - rhs.hectopascal) < 0.0001 && lhs.value == rhs.value && lhs.unit == rhs.unit
    }

    public var description: String {
        let suffix: String
        switch unit {
        case .hectopascal: suffix = "hPa"
        case .inchesOfMercury: suffix = "inHg"
        case .millimetersOfMercury: suffix = "mmHg"
        }
        return String(format: "%.2f %@", value, suffix)
    }
}

public final class PressureMoment: Moment {
    public let pressure: Pressure

    public init(timeZdt: Date, zone: TimeZone, pressure: Pressure) {
        self.pressure = pressure
        super.init(timeZdt: timeZdt, zone: zone)
    }
}

public final class PressurePeriod: HourPeriod<PressureMoment> {
    public var minimum: Pressure {
        moments.map(\.pressure).min()!
    }

    public var average: Pressure {
        let zero = Pressure(0, unit: moments[0].pressure.unit)
        return moments.map(\.pressure).reduce(zero, +) / count
    }

    public func periodUntil(hourExclusive: Date, takeLast: Int? = nil) -> PressurePeriod? {
        guard let list = momentsUntil(hourExclusive: hourExclusive, takeLast: takeLast) else { return nil }
        return try? PressurePeriod(moments: list)
    }

    public func periodFrom(hourInclusive: Date, take: Int? = nil) -> PressurePeriod? {
        guard let list = momentsFrom(hourInclusive: hourInclusive, take: take) else { return nil }
        return try? PressurePeriod(moments: list)
    }

    public func dayOn(_ day: LocalDayKey) -> PressurePeriod? {
        guard let list = dayMomentsOn(day), let period = try? PressurePeriod(moments: list) else { return nil }
        return period
    }

    public func dayPeriodsFrom(_ dayInclusive: LocalDayKey, take: Int? = nil) -> [PressurePeriod]? {
        guard let lists = dayMomentsFrom(dayInclusive, take: take) else { return nil }
        return lists.compactMap { try? PressurePeriod(moments: $0) }
    }

    public func convert(to unit: Pressure.Unit) -> PressurePeriod {
        if first.pressure.unit == unit { return self }
        let converted = moments.map {
            PressureMoment(timeZdt: $0.timeZdt, zone: $0.zone, pressure: $0.pressure.convert(to: unit))
        }
        return try! PressurePeriod(moments: converted)
    }
}
