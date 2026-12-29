// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public enum HourPeriodError: Error, Equatable {
    case empty
    case notAscending
    case notComplete
    case invalidTake
    case mismatchedPeriods
}

public struct LocalDayKey: Hashable, Comparable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(date: Date, in timeZone: TimeZone) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let comps = cal.dateComponents([.year, .month, .day], from: date)
        self.year = comps.year ?? 1970
        self.month = comps.month ?? 1
        self.day = comps.day ?? 1
    }

    public static func < (lhs: LocalDayKey, rhs: LocalDayKey) -> Bool {
        if lhs.year != rhs.year { return lhs.year < rhs.year }
        if lhs.month != rhs.month { return lhs.month < rhs.month }
        return lhs.day < rhs.day
    }

    public func date(in timeZone: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = 0
        comps.minute = 0
        comps.second = 0
        return cal.date(from: comps) ?? Date(timeIntervalSince1970: 0)
    }

    public func startOfDay(in timeZone: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal.startOfDay(for: date(in: timeZone))
    }

    public func nextDay(offset: Int = 1, in timeZone: TimeZone) -> LocalDayKey {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let d = date(in: timeZone)
        let next = cal.date(byAdding: .day, value: offset, to: d) ?? d
        return LocalDayKey(date: next, in: timeZone)
    }
}

public func truncatedToHour(_ date: Date) -> Date {
    floor(date.timeIntervalSince1970 / 3600.0) * 3600.0
}

public func hoursBetween(_ from: Date, _ to: Date) -> Int {
    let delta = to.timeIntervalSince(from)
    return Int(delta / 3600.0)
}

public func localDayKey(for date: Date, in timeZone: TimeZone) -> LocalDayKey {
    LocalDayKey(date: date, in: timeZone)
}

public protocol AnyHourPeriod {
    var anyMoments: [Moment] { get }
    func matchesAny(_ other: AnyHourPeriod) -> Bool
}

public class HourPeriod<T: Moment>: AnyHourPeriod {
    public let moments: [T]

    public var anyMoments: [Moment] { moments }

    public var count: Int { moments.count }
    public var isEmpty: Bool { moments.isEmpty }
    public var first: T { moments[0] }
    public var last: T { moments[moments.count - 1] }

    public init(moments: [T]) throws {
        guard !moments.isEmpty else {
            throw HourPeriodError.empty
        }
        if moments.count > 1 {
            var previous = moments[0]
            for i in 1..<moments.count {
                let next = moments[i]
                let diff = next.timeInstant.timeIntervalSince(previous.timeInstant)
                guard abs(diff - 3600.0) < 0.001 else {
                    throw HourPeriodError.notComplete
                }
                previous = next
            }
        }
        self.moments = moments
    }

    public subscript(index: Int) -> T {
        moments[index]
    }

    public subscript(instant: Date) -> T? {
        momentsFrom(hourInclusive: instant, take: 1)?.first
    }

    public func momentsUntil(hourExclusive: Date, takeLast: Int? = nil) -> [T]? {
        if let takeLast, takeLast <= 0 { return nil }
        let requestedInstantAtHourBefore = truncatedToHour(hourExclusive).addingTimeInterval(-3600.0)
        guard let idx = moments.firstIndex(where: { abs(truncatedToHour($0.timeInstant).timeIntervalSince(requestedInstantAtHourBefore)) < 0.001 }) else {
            return nil
        }
        let sliced = Array(moments[0...idx])
        if let takeLast {
            return Array(sliced.suffix(takeLast))
        }
        return sliced
    }

    public func momentsFrom(hourInclusive: Date, take: Int? = nil) -> [T]? {
        if let take, take <= 0 { return nil }
        let requestedInstantAtHour = truncatedToHour(hourInclusive)
        guard let idx = moments.firstIndex(where: { abs(truncatedToHour($0.timeInstant).timeIntervalSince(requestedInstantAtHour)) < 0.001 }) else {
            return nil
        }
        let sub = Array(moments[idx...])
        if let take {
            return Array(sub.prefix(take))
        }
        return sub
    }

    public func dayMomentsOn(_ day: LocalDayKey) -> [T]? {
        dayMomentsFrom(day, take: 1)?.first
    }

    public func dayPeriodsFrom(_ dayInclusive: LocalDayKey, take: Int? = nil) -> [HourPeriod<T>]? {
        guard let lists = dayMomentsFrom(dayInclusive, take: take) else { return nil }
        return lists.compactMap { try? HourPeriod<T>(moments: $0) }
    }

    public func dayPeriodOn(_ day: LocalDayKey) -> HourPeriod<T>? {
        guard let list = dayMomentsOn(day) else { return nil }
        return try? HourPeriod<T>(moments: list)
    }

    public func dayMomentsFrom(_ dayInclusive: LocalDayKey, take: Int? = nil) -> [[T]]? {
        if let take, take <= 0 { return nil }
        var grouped: [(LocalDayKey, [T])] = []
        for m in moments {
            let key = LocalDayKey(date: m.timeZdt, in: m.zone)
            if let lastIdx = grouped.indices.last, grouped[lastIdx].0 == key {
                grouped[lastIdx].1.append(m)
            } else {
                grouped.append((key, [m]))
            }
        }
        guard let dayIdx = grouped.firstIndex(where: { $0.0 == dayInclusive }) else {
            return nil
        }
        let days = grouped[dayIdx...].map { $0.1 }
        if let take {
            return Array(days.prefix(take))
        }
        return Array(days)
    }

    public func matches(_ other: HourPeriod<T>) -> Bool {
        guard count == other.count else { return false }
        return zip(moments, other.moments).allSatisfy { pair in
            abs(pair.0.timeZdt.timeIntervalSince1970 - pair.1.timeZdt.timeIntervalSince1970) < 0.001
        }
    }

    public func matchesAny(_ other: AnyHourPeriod) -> Bool {
        guard count == other.anyMoments.count else { return false }
        return zip(moments, other.anyMoments).allSatisfy { pair in
            abs(pair.0.timeZdt.timeIntervalSince1970 - pair.1.timeZdt.timeIntervalSince1970) < 0.001
        }
    }
}

public func requireMatching(_ periods: [AnyHourPeriod]) throws {
    guard let first = periods.first else { return }
    for p in periods.dropFirst() {
        guard first.matchesAny(p) else {
            throw HourPeriodError.mismatchedPeriods
        }
    }
}
