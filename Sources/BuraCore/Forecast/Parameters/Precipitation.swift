// SPDX-License-Identifier: GPL-3.0-only
import Foundation

private func toMillimeters(_ value: Double, _ unit: Precipitation.Unit) -> Double {
    switch unit {
    case .millimeters: return value
    case .centimeters: return value * 10.0
    case .inches: return value * 25.4
    }
}

private func millimetersTo(_ millimeters: Double, _ unit: Precipitation.Unit) -> Double {
    switch unit {
    case .millimeters: return millimeters
    case .centimeters: return millimeters / 10.0
    case .inches: return millimeters / 25.4
    }
}

public class Precipitation: Comparable, Equatable, CustomStringConvertible {
    public enum Unit: String, CaseIterable, Codable, Sendable {
        case millimeters
        case centimeters
        case inches
    }

    public let value: Double
    public let unit: Unit
    public let millimeters: Double

    public init(_ value: Double, unit: Unit) {
        self.value = value
        self.unit = unit
        self.millimeters = toMillimeters(value, unit)
    }

    public static func < (lhs: Precipitation, rhs: Precipitation) -> Bool {
        lhs.millimeters < rhs.millimeters
    }

    public static func == (lhs: Precipitation, rhs: Precipitation) -> Bool {
        lhs.millimeters == rhs.millimeters
    }

    public var description: String {
        let unitStr: String
        switch unit {
        case .millimeters: unitStr = "mm"
        case .centimeters: unitStr = "cm"
        case .inches: unitStr = "in"
        }
        return String(format: "%.2f %@", value, unitStr)
    }
}

public final class Rain: Precipitation {
    public init(rainValue: Double, unit: Unit) {
        super.init(rainValue, unit: unit)
    }

    public override init(_ value: Double, unit: Unit) {
        super.init(value, unit: unit)
    }

    public static var zeroMillimeters: Rain { Rain(rainValue: 0.0, unit: .millimeters) }

    public func convert(to newUnit: Unit) -> Rain {
        Rain(rainValue: millimetersTo(millimeters, newUnit), unit: newUnit)
    }

    public static func + (lhs: Rain, rhs: Rain) -> Rain {
        Rain(rainValue: lhs.millimeters + rhs.millimeters, unit: .millimeters).convert(to: lhs.unit)
    }

    public override func isEqual(_ object: Any?) -> Bool {
        guard let other = object as? Rain else { return false }
        return other.millimeters == millimeters && other.value == value && other.unit == unit
    }

    public static func == (lhs: Rain, rhs: Rain) -> Bool {
        lhs.millimeters == rhs.millimeters && lhs.value == rhs.value && lhs.unit == rhs.unit
    }
}

public final class Showers: Precipitation {
    public init(showersValue: Double, unit: Unit) {
        super.init(showersValue, unit: unit)
    }

    public override init(_ value: Double, unit: Unit) {
        super.init(value, unit: unit)
    }

    public static var zeroMillimeters: Showers { Showers(showersValue: 0.0, unit: .millimeters) }

    public func convert(to newUnit: Unit) -> Showers {
        Showers(showersValue: millimetersTo(millimeters, newUnit), unit: newUnit)
    }

    public static func + (lhs: Showers, rhs: Showers) -> Showers {
        Showers(showersValue: lhs.millimeters + rhs.millimeters, unit: .millimeters).convert(to: lhs.unit)
    }

    public static func == (lhs: Showers, rhs: Showers) -> Bool {
        lhs.millimeters == rhs.millimeters && lhs.value == rhs.value && lhs.unit == rhs.unit
    }
}

public final class Snow: Precipitation {
    public let liquidValue: Double
    public let liquidMillimeters: Double

    public init(snowValue: Double, unit: Unit) {
        let mm = toMillimeters(snowValue, unit)
        self.liquidMillimeters = mm / 7.0
        self.liquidValue = millimetersTo(mm / 7.0, unit)
        super.init(snowValue, unit: unit)
    }

    public override init(_ value: Double, unit: Unit) {
        let mm = toMillimeters(value, unit)
        self.liquidMillimeters = mm / 7.0
        self.liquidValue = millimetersTo(mm / 7.0, unit)
        super.init(value, unit: unit)
    }

    public static var zeroMillimeters: Snow { Snow(snowValue: 0.0, unit: .millimeters) }

    public func convert(to newUnit: Unit) -> Snow {
        Snow(snowValue: millimetersTo(millimeters, newUnit), unit: newUnit)
    }

    public static func + (lhs: Snow, rhs: Snow) -> Snow {
        Snow(snowValue: lhs.millimeters + rhs.millimeters, unit: .millimeters).convert(to: lhs.unit)
    }

    public static func == (lhs: Snow, rhs: Snow) -> Bool {
        lhs.millimeters == rhs.millimeters
            && lhs.value == rhs.value
            && lhs.unit == rhs.unit
            && lhs.liquidMillimeters == rhs.liquidMillimeters
            && lhs.liquidValue == rhs.liquidValue
    }
}

public final class MixedPrecipitation: Precipitation {
    public let rain: Rain
    public let showers: Showers
    public let snow: Snow

    public init(rain: Rain, showers: Showers, snow: Snow, unit: Unit) {
        self.rain = rain
        self.showers = showers
        self.snow = snow
        let total = rain.convert(to: unit).value + showers.convert(to: unit).value + snow.convert(to: unit).liquidValue
        super.init(total, unit: unit)
    }

    public func convert(to newUnit: Unit) -> MixedPrecipitation {
        MixedPrecipitation(rain: rain, showers: showers, snow: snow, unit: newUnit)
    }

    public func reduce() -> Precipitation {
        var contributors: [Precipitation] = []
        if rain.value > 0 { contributors.append(rain) }
        if showers.value > 0 { contributors.append(showers) }
        if snow.value > 0 { contributors.append(snow) }
        if contributors.count == 1 {
            return contributors[0]
        }
        return self
    }

    public static func + (lhs: MixedPrecipitation, rhs: MixedPrecipitation) -> MixedPrecipitation {
        MixedPrecipitation(
            rain: lhs.rain + rhs.rain,
            showers: lhs.showers + rhs.showers,
            snow: lhs.snow + rhs.snow,
            unit: .millimeters
        ).convert(to: lhs.unit)
    }

    public static func == (lhs: MixedPrecipitation, rhs: MixedPrecipitation) -> Bool {
        lhs.value == rhs.value
            && lhs.unit == rhs.unit
            && lhs.rain == rhs.rain
            && lhs.showers == rhs.showers
            && lhs.snow == rhs.snow
    }

    public override var description: String {
        "\(super.description) (Rain: \(rain), Showers: \(showers), Snow: \(snow))"
    }
}

public final class PrecipitationMoment: Moment {
    public let precipitation: MixedPrecipitation

    public init(timeZdt: Date, zone: TimeZone, precipitation: MixedPrecipitation) {
        self.precipitation = precipitation
        super.init(timeZdt: timeZdt, zone: zone)
    }
}

public final class PrecipitationPeriod: HourPeriod<PrecipitationMoment> {
    public var total: MixedPrecipitation {
        moments.map(\.precipitation).reduce(moments[0].precipitation) { $0 + $1 }
    }

    public var max: MixedPrecipitation {
        moments.map(\.precipitation).max()!
    }

    public func periodUntil(hourExclusive: Date, takeLast: Int? = nil) -> PrecipitationPeriod? {
        guard let list = momentsUntil(hourExclusive: hourExclusive, takeLast: takeLast) else { return nil }
        return try? PrecipitationPeriod(moments: list)
    }

    public func periodFrom(hourInclusive: Date, take: Int? = nil) -> PrecipitationPeriod? {
        guard let list = momentsFrom(hourInclusive: hourInclusive, take: take) else { return nil }
        return try? PrecipitationPeriod(moments: list)
    }

    public func dayPeriodsFrom(_ dayInclusive: LocalDayKey, take: Int? = nil) -> [PrecipitationPeriod]? {
        guard let lists = dayMomentsFrom(dayInclusive, take: take) else { return nil }
        return lists.compactMap { try? PrecipitationPeriod(moments: $0) }
    }

    public func convert(to unit: Unit) -> PrecipitationPeriod {
        if first.precipitation.unit == unit { return self }
        let converted = moments.map {
            PrecipitationMoment(
                timeZdt: $0.timeZdt,
                zone: $0.zone,
                precipitation: $0.precipitation.convert(to: unit)
            )
        }
        return try! PrecipitationPeriod(moments: converted)
    }
}
