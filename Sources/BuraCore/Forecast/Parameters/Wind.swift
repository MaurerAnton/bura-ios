// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public struct WindSpeed: Comparable, Hashable, Sendable, CustomStringConvertible {
    public enum Unit: String, CaseIterable, Codable, Sendable {
        case metersPerSecond
        case kilometersPerHour
        case milesPerHour
        case knots
    }

    public let value: Double
    public let unit: Unit
    public let metersPerSecond: Double

    public init(_ value: Double, unit: Unit) {
        self.value = value
        self.unit = unit
        switch unit {
        case .metersPerSecond:
            self.metersPerSecond = value
        case .kilometersPerHour:
            self.metersPerSecond = value / 3.6
        case .milesPerHour:
            self.metersPerSecond = value / 2.23694
        case .knots:
            self.metersPerSecond = value / 1.94384
        }
    }

    public var beaufort: Int {
        let mps = metersPerSecond
        switch mps {
        case ..<0.3: return 0
        case ...1.5: return 1
        case ...3.3: return 2
        case ...5.5: return 3
        case ...7.9: return 4
        case ...10.7: return 5
        case ...13.8: return 6
        case ...17.1: return 7
        case ...20.7: return 8
        case ...24.4: return 9
        case ...28.4: return 10
        case ...32.6: return 11
        default: return 12
        }
    }

    public func convert(to newUnit: Unit) -> WindSpeed {
        let factor: Double
        switch newUnit {
        case .metersPerSecond: factor = 1.0
        case .kilometersPerHour: factor = 3.6
        case .milesPerHour: factor = 2.2369
        case .knots: factor = 1.94384
        }
        return WindSpeed(metersPerSecond * factor, unit: newUnit)
    }

    public static func < (lhs: WindSpeed, rhs: WindSpeed) -> Bool {
        lhs.metersPerSecond < rhs.metersPerSecond
    }

    public static func == (lhs: WindSpeed, rhs: WindSpeed) -> Bool {
        abs(lhs.metersPerSecond - rhs.metersPerSecond) < 0.0001 && lhs.value == rhs.value && lhs.unit == rhs.unit
    }

    public var description: String {
        let suffix: String
        switch unit {
        case .metersPerSecond: suffix = "m/s"
        case .kilometersPerHour: suffix = "km/h"
        case .milesPerHour: suffix = "mi/h"
        case .knots: suffix = "kn"
        }
        return String(format: "%.2f %@ (%d bft)", value, suffix, beaufort)
    }
}

public struct WindDirection: Equatable, Hashable, Sendable, CustomStringConvertible {
    public enum Compass: String, CaseIterable, Codable, Sendable {
        case n = "N", nne = "NNE", ne = "NE", ene = "ENE"
        case e = "E", ese = "ESE", se = "SE", sse = "SSE"
        case s = "S", ssw = "SSW", sw = "SW", wsw = "WSW"
        case w = "W", wnw = "WNW", nw = "NW", nnw = "NNW"
    }

    public let degrees: Double
    public let compass: Compass

    public init(degrees: Double) {
        let normalized = degrees + ceil(-degrees / 360.0) * 360.0
        self.degrees = normalized
        let rawIndex = Int((normalized / 22.5 + 0.5).rounded(.towardZero)) % 16
        let safeIndex = ((rawIndex % 16) + 16) % 16
        self.compass = Compass.allCases[safeIndex]
    }

    public static func == (lhs: WindDirection, rhs: WindDirection) -> Bool {
        abs(lhs.degrees - rhs.degrees) < 0.0001
    }

    public var description: String {
        String(format: "%.2f° (%@)", degrees, compass.rawValue)
    }
}

public struct Wind: Equatable, Hashable, Sendable, CustomStringConvertible {
    public let speed: WindSpeed
    public let from: WindDirection
    public let to: WindDirection

    public init(speed: WindSpeed, from: WindDirection) {
        self.speed = speed
        self.from = from
        self.to = WindDirection(degrees: from.degrees + 180.0)
    }

    public var description: String {
        "\(speed) from \(from)"
    }
}

public final class WindMoment: Moment {
    public let wind: Wind

    public init(timeZdt: Date, zone: TimeZone, wind: Wind) {
        self.wind = wind
        super.init(timeZdt: timeZdt, zone: zone)
    }
}

public final class WindPeriod: HourPeriod<WindMoment> {
    public var minimumSpeed: WindSpeed {
        moments.map(\.wind.speed).min()!
    }

    public var maximumSpeed: WindSpeed {
        moments.map(\.wind.speed).max()!
    }

    public func periodFrom(hourInclusive: Date, take: Int? = nil) -> WindPeriod? {
        guard let list = momentsFrom(hourInclusive: hourInclusive, take: take) else { return nil }
        return try? WindPeriod(moments: list)
    }

    public func dayPeriodsFrom(_ dayInclusive: LocalDayKey, take: Int? = nil) -> [WindPeriod]? {
        guard let lists = dayMomentsFrom(dayInclusive, take: take) else { return nil }
        return lists.compactMap { try? WindPeriod(moments: $0) }
    }

    public func convert(to unit: WindSpeed.Unit) -> WindPeriod {
        if first.wind.speed.unit == unit { return self }
        let converted = moments.map {
            WindMoment(
                timeZdt: $0.timeZdt,
                zone: $0.zone,
                wind: Wind(speed: $0.wind.speed.convert(to: unit), from: $0.wind.from)
            )
        }
        return try! WindPeriod(moments: converted)
    }
}

public final class GustMoment: Moment {
    public let speed: WindSpeed

    public init(timeZdt: Date, zone: TimeZone, speed: WindSpeed) {
        self.speed = speed
        super.init(timeZdt: timeZdt, zone: zone)
    }
}

public final class GustPeriod: HourPeriod<GustMoment> {
    public var maximum: WindSpeed {
        moments.map(\.speed).max()!
    }

    public func dayPeriodsFrom(_ dayInclusive: LocalDayKey, take: Int? = nil) -> [GustPeriod]? {
        guard let lists = dayMomentsFrom(dayInclusive, take: take) else { return nil }
        return lists.compactMap { try? GustPeriod(moments: $0) }
    }

    public func convert(to unit: WindSpeed.Unit) -> GustPeriod {
        if first.speed.unit == unit { return self }
        let converted = moments.map {
            GustMoment(timeZdt: $0.timeZdt, zone: $0.zone, speed: $0.speed.convert(to: unit))
        }
        return try! GustPeriod(moments: converted)
    }
}
