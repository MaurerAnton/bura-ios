// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public struct TimeZoneOption: Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let offsetSeconds: Int
    public let displayName: String
    public let currentLocalTime: String

    public init(id: String, offsetSeconds: Int, displayName: String, currentLocalTime: String) {
        self.id = id
        self.offsetSeconds = offsetSeconds
        self.displayName = displayName
        self.currentLocalTime = currentLocalTime
    }

    public var formattedOffset: String {
        let sign = offsetSeconds >= 0 ? "+" : "-"
        let absSec = abs(offsetSeconds)
        let hrs = absSec / 3600
        let mins = (absSec % 3600) / 60
        return String(format: "UTC%@%02d:%02d", sign, hrs, mins)
    }
}

public enum TimeZoneCatalog {
    public static func allOptions(at date: Date = Date()) -> [TimeZoneOption] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm"

        return TimeZone.knownTimeZoneIdentifiers.compactMap { id in
            guard let tz = TimeZone(identifier: id) else { return nil }
            formatter.timeZone = tz
            let city = id.split(separator: "/").last.map { String($0).replacingOccurrences(of: "_", with: " ") } ?? id
            return TimeZoneOption(
                id: id,
                offsetSeconds: tz.secondsFromGMT(for: date),
                displayName: city,
                currentLocalTime: formatter.string(from: date)
            )
        }.sorted { a, b in
            if a.offsetSeconds != b.offsetSeconds { return a.offsetSeconds < b.offsetSeconds }
            return a.id < b.id
        }
    }

    public static func search(_ query: String, date: Date = Date()) -> [TimeZoneOption] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let options = allOptions(at: date)
        guard !trimmed.isEmpty else { return options }
        return options.filter { opt in
            opt.id.lowercased().contains(trimmed)
                || opt.displayName.lowercased().contains(trimmed)
                || opt.formattedOffset.lowercased().contains(trimmed)
        }
    }
}

public enum DstTransitionKind: String, Equatable, Sendable {
    case none
    case springForward
    case fallBack

    public var summary: String {
        switch self {
        case .none: return "No clock change on this day."
        case .springForward: return "Daylight saving time begins (clocks spring forward)."
        case .fallBack: return "Daylight saving time ends (clocks fall back)."
        }
    }
}

public func detectDstTransition(on day: LocalDayKey, in timeZone: TimeZone) -> DstTransitionKind {
    let dayStart = day.startOfDay(in: timeZone)
    let dayEnd = day.nextDay(offset: 1, in: timeZone).startOfDay(in: timeZone)
    let offsetStart = timeZone.secondsFromGMT(for: dayStart)
    let offsetEnd = timeZone.secondsFromGMT(for: dayEnd.addingTimeInterval(-60))
    if offsetEnd > offsetStart { return .springForward }
    if offsetEnd < offsetStart { return .fallBack }
    return .none
}

/// Checks if an hour offset exists in the local day (handles 23h / 25h DST days and non-whole UTC offsets).
public func localHourExists(_ hour: Int, on day: LocalDayKey, in timeZone: TimeZone) -> Bool {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = timeZone
    let dayStart = day.startOfDay(in: timeZone)
    guard let candidate = cal.date(byAdding: .hour, value: hour, to: dayStart) else { return false }
    let comps = cal.dateComponents([.hour], from: candidate)
    return comps.hour == hour
}

public func localDayLengthHours(on day: LocalDayKey, in timeZone: TimeZone) -> Double {
    let start = day.startOfDay(in: timeZone)
    let end = day.nextDay(offset: 1, in: timeZone).startOfDay(in: timeZone)
    return end.timeIntervalSince(start) / 3600.0
}

public enum RelativeTimeFormatter {
    public static func relativeDescription(from reference: Date, to target: Date) -> String {
        let diff = target.timeIntervalSince(reference)
        let absDiff = abs(diff)
        if absDiff < 60 {
            return diff >= 0 ? "now" : "just now"
        }
        let minutes = Int((absDiff / 60.0).rounded())
        let hours = minutes / 60
        let days = hours / 24
        let suffix = diff >= 0 ? "from now" : "ago"
        if days >= 2 {
            return "\(days)d \(suffix)"
        } else if hours >= 1 {
            let remMin = minutes % 60
            return remMin > 0 ? "\(hours)h \(remMin)m \(suffix)" : "\(hours)h \(suffix)"
        } else {
            return "\(minutes)m \(suffix)"
        }
    }

    public static func ageDescription(forecastTimestamp: Date, now: Date) -> String {
        let age = max(0, now.timeIntervalSince(forecastTimestamp))
        let minutes = Int(age / 60.0)
        if minutes < 1 { return "Updated just now" }
        if minutes == 1 { return "Updated 1 minute ago" }
        if minutes < 60 { return "Updated \(minutes) minutes ago" }
        let hours = minutes / 60
        if hours == 1 { return "Updated 1 hour ago" }
        return "Updated \(hours) hours ago"
    }
}

public enum CoordinateFormatter {
    public static func formatted(_ coord: Coordinates) -> String {
        let latDir = coord.latitude >= 0 ? "N" : "S"
        let lonDir = coord.longitude >= 0 ? "E" : "W"
        return String(format: "%.2f°%@, %.2f°%@", abs(coord.latitude), latDir, abs(coord.longitude), lonDir)
    }

    public static func rounded(_ coord: Coordinates) -> Coordinates {
        Coordinates(
            latitude: (coord.latitude * 100.0).rounded() / 100.0,
            longitude: (coord.longitude * 100.0).rounded() / 100.0
        )
    }
}
