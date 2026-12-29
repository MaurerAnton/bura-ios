// SPDX-License-Identifier: GPL-3.0-only
import Foundation

private func metersTo(_ meters: Double, _ unit: Visibility.Unit) -> Double {
    switch unit {
    case .meters: return meters
    case .feet: return meters * 3.28084
    case .kilometers: return meters * 0.001
    case .miles: return meters * 0.000621371
    }
}

public struct Visibility: Comparable, Hashable, Sendable, CustomStringConvertible {
    public enum Unit: String, CaseIterable, Codable, Sendable {
        case meters
        case feet
        case kilometers
        case miles
    }

    public enum Description: String, Equatable, Sendable {
        case veryPoor
        case poor
        case moderate
        case good
        case veryGood
        case excellent
    }

    public let value: Double
    public let unit: Unit
    public let meters: Double

    public init(_ value: Double, unit: Unit) {
        self.value = value
        self.unit = unit
        switch unit {
        case .meters:
            self.meters = value
        case .feet:
            self.meters = value * 3.28084
        case .kilometers:
            self.meters = value * 1000.0
        case .miles:
            self.meters = value / 0.00062137
        }
    }

    public var descriptionText: Description {
        switch meters {
        case ...1_000: return .veryPoor
        case ...4_000: return .poor
        case ...10_000: return .moderate
        case ...20_000: return .good
        case ...40_000: return .veryGood
        default: return .excellent
        }
    }

    public func convert(to targetUnit: Unit) -> Visibility {
        var newUnit = targetUnit
        var newValue = metersTo(meters, newUnit)

        if newValue < 0.1 && targetUnit == .kilometers {
            newUnit = .meters
            newValue = metersTo(meters, newUnit)
        }
        if newValue < 0.1 && targetUnit == .miles {
            newUnit = .feet
            newValue = metersTo(meters, newUnit)
        }

        return Visibility(newValue, unit: newUnit)
    }

    public static func < (lhs: Visibility, rhs: Visibility) -> Bool {
        lhs.meters < rhs.meters
    }

    public static func == (lhs: Visibility, rhs: Visibility) -> Bool {
        abs(lhs.meters - rhs.meters) < 0.0001 && lhs.value == rhs.value && lhs.unit == rhs.unit
    }

    public var description: String {
        let suffix: String
        switch unit {
        case .meters: suffix = "m"
        case .feet: suffix = "ft"
        case .kilometers: suffix = "km"
        case .miles: suffix = "mi"
        }
        return String(format: "%.2f %@ (%@)", value, suffix, descriptionText.rawValue)
    }
}

public final class VisibilityMoment: Moment {
    public let visibility: Visibility

    public init(timeZdt: Date, zone: TimeZone, visibility: Visibility) {
        self.visibility = visibility
        super.init(timeZdt: timeZdt, zone: zone)
    }
}

public final class VisibilityPeriod: HourPeriod<VisibilityMoment> {
    public var minimum: Visibility {
        moments.map(\.visibility).min()!
    }

    public var maximum: Visibility {
        moments.map(\.visibility).max()!
    }

    public func dayPeriodsFrom(_ dayInclusive: LocalDayKey, take: Int? = nil) -> [VisibilityPeriod]? {
        guard let lists = dayMomentsFrom(dayInclusive, take: take) else { return nil }
        return lists.compactMap { try? VisibilityPeriod(moments: $0) }
    }

    public func convert(to unit: Visibility.Unit) -> VisibilityPeriod {
        if first.visibility.unit == unit { return self }
        let converted = moments.map {
            VisibilityMoment(timeZdt: $0.timeZdt, zone: $0.zone, visibility: $0.visibility.convert(to: unit))
        }
        return try! VisibilityPeriod(moments: converted)
    }
}
