// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public enum SunEvent: String, Equatable, Codable, Sendable {
    case rise
    case set
}

public final class SunMoment: Moment, Equatable, CustomStringConvertible {
    public let event: SunEvent

    public init(timeZdt: Date, zone: TimeZone, event: SunEvent) {
        self.event = event
        super.init(timeZdt: timeZdt, zone: zone)
    }

    public static func == (lhs: SunMoment, rhs: SunMoment) -> Bool {
        abs(lhs.timeZdt.timeIntervalSince1970 - rhs.timeZdt.timeIntervalSince1970) < 0.001 &&
            lhs.zone.identifier == rhs.zone.identifier &&
            lhs.event == rhs.event
    }

    public var description: String {
        "\(timeZdt): \(event.rawValue)"
    }
}

public enum SunPeriodError: Error, Equatable {
    case empty
    case notAscending
}

public final class SunPeriod {
    public let moments: [SunMoment]

    public var count: Int { moments.count }
    public var first: SunMoment { moments[0] }
    public var last: SunMoment { moments[moments.count - 1] }

    public init(moments: [SunMoment]) throws {
        guard !moments.isEmpty else {
            throw SunPeriodError.empty
        }
        if moments.count > 1 {
            var previous = moments[0]
            for i in 1..<moments.count {
                let next = moments[i]
                guard previous.timeInstant < next.timeInstant else {
                    throw SunPeriodError.notAscending
                }
                previous = next
            }
        }
        self.moments = moments
    }

    public subscript(index: Int) -> SunMoment {
        moments[index]
    }

    public func momentsFrom(time: Date, takeMomentsUpToHoursInFuture: Int? = nil) -> [SunMoment]? {
        let maxHours = takeMomentsUpToHoursInFuture ?? Int.max
        let filtered = moments.filter { m in
            let duration = m.timeInstant.timeIntervalSince(time)
            if duration < 0 { return false }
            let hours = Int(duration / 3600.0)
            return hours >= 0 && hours <= maxHours
        }
        return filtered.isEmpty ? nil : filtered
    }
}
