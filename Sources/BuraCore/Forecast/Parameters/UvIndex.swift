// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public struct UvIndex: Comparable, Hashable, Sendable, CustomStringConvertible {
    public enum Risk: String, Equatable, Sendable {
        case low
        case moderate
        case high
        case veryHigh
        case extreme
    }

    public let preciseValue: Double
    public let value: Int
    public let risk: Risk

    public init(_ preciseValue: Double) {
        self.preciseValue = preciseValue
        let rounded = Int(preciseValue.rounded())
        self.value = rounded
        switch rounded {
        case ..<3: self.risk = .low
        case ..<6: self.risk = .moderate
        case ..<8: self.risk = .high
        case ..<11: self.risk = .veryHigh
        default: self.risk = .extreme
        }
    }

    public static func < (lhs: UvIndex, rhs: UvIndex) -> Bool {
        lhs.value < rhs.value
    }

    public static func == (lhs: UvIndex, rhs: UvIndex) -> Bool {
        lhs.value == rhs.value
    }

    public var description: String {
        String(format: "%.2f (%@)", preciseValue, risk.rawValue)
    }
}

public final class UvIndexMoment: Moment {
    public let uvIndex: UvIndex

    public init(timeZdt: Date, zone: TimeZone, uvIndex: UvIndex) {
        self.uvIndex = uvIndex
        super.init(timeZdt: timeZdt, zone: zone)
    }
}

public struct SunProtectionWindow: Equatable, CustomStringConvertible {
    public let startInclusive: Date
    public let startZone: TimeZone
    public let endExclusive: Date?
    public let endZone: TimeZone?

    public init(startInclusive: Date, startZone: TimeZone, endExclusive: Date?, endZone: TimeZone?) {
        self.startInclusive = startInclusive
        self.startZone = startZone
        self.endExclusive = endExclusive
        self.endZone = endZone
    }

    public var description: String {
        "\(startInclusive) until \(String(describing: endExclusive))"
    }
}

public final class UvIndexPeriod: HourPeriod<UvIndexMoment> {
    public var minimum: UvIndex {
        moments.map(\.uvIndex).min()!
    }

    public var maximum: UvIndex {
        moments.map(\.uvIndex).max()!
    }

    public var protectionWindows: [SunProtectionWindow] {
        protectionWindows(dangerousUvIndex: UvIndex(3.0))
    }

    public func periodFrom(hourInclusive: Date, take: Int? = nil) -> UvIndexPeriod? {
        guard let list = momentsFrom(hourInclusive: hourInclusive, take: take) else { return nil }
        return try? UvIndexPeriod(moments: list)
    }

    public func dayPeriodOn(_ day: LocalDayKey) -> UvIndexPeriod? {
        guard let list = dayMomentsOn(day), let period = try? UvIndexPeriod(moments: list) else { return nil }
        return period
    }

    public func dayPeriodsFrom(_ dayInclusive: LocalDayKey, take: Int? = nil) -> [UvIndexPeriod]? {
        guard let lists = dayMomentsFrom(dayInclusive, take: take) else { return nil }
        return lists.compactMap { try? UvIndexPeriod(moments: $0) }
    }

    public func protectionWindows(dangerousUvIndex: UvIndex) -> [SunProtectionWindow] {
        var windows: [SunProtectionWindow] = []
        var idx = 0
        while idx < moments.count {
            var startMoment: UvIndexMoment? = nil
            while idx < moments.count {
                let curr = moments[idx]
                idx += 1
                if curr.uvIndex >= dangerousUvIndex {
                    startMoment = curr
                    break
                }
            }
            guard let start = startMoment else { break }

            var endMoment: UvIndexMoment? = nil
            while idx < moments.count {
                let curr = moments[idx]
                idx += 1
                if curr.uvIndex < dangerousUvIndex {
                    endMoment = curr
                    break
                }
            }

            windows.append(
                SunProtectionWindow(
                    startInclusive: start.timeZdt,
                    startZone: start.zone,
                    endExclusive: endMoment?.timeZdt,
                    endZone: endMoment?.zone
                )
            )
            if endMoment == nil { break }
        }
        return windows
    }
}
