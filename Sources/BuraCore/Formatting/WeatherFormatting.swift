// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public enum WeatherFormatter {
    public static func formatNumber(_ value: Double, decimals: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = decimals
        formatter.maximumFractionDigits = decimals
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.\(decimals)f", value)
    }

    public static func temperatureValueString(_ temp: Temperature) -> String {
        "\(Int(temp.value.rounded()))°"
    }

    public static func temperatureString(_ temp: Temperature) -> String {
        let suffix = temp.unit == .degreesCelsius ? "°C" : "°F"
        return "\(Int(temp.value.rounded()))\(suffix)"
    }

    public static func feelsLikeString(_ temp: Temperature) -> String {
        "Feels like \(temperatureString(temp))"
    }

    public static func actualString(_ temp: Temperature) -> String {
        "Actual \(temperatureString(temp))"
    }

    public static func dewPointString(_ temp: Temperature) -> String {
        "The dew point is \(temperatureString(temp)) right now."
    }

    public static func windSpeedUnitString(_ unit: WindSpeed.Unit) -> String {
        switch unit {
        case .metersPerSecond: return "m/s"
        case .kilometersPerHour: return "km/h"
        case .milesPerHour: return "mi/h"
        case .knots: return "kn"
        }
    }

    public static func windSpeedValueString(_ speed: WindSpeed) -> String {
        "\(Int(speed.value.rounded()))"
    }

    public static func windSpeedString(_ speed: WindSpeed) -> String {
        "\(Int(speed.value.rounded())) \(windSpeedUnitString(speed.unit))"
    }

    public static func beaufortString(_ level: Int) -> String {
        switch min(max(level, 0), 12) {
        case 0: return "Calm"
        case 1: return "Light air"
        case 2: return "Light breeze"
        case 3: return "Gentle breeze"
        case 4: return "Moderate breeze"
        case 5: return "Fresh breeze"
        case 6: return "Strong breeze"
        case 7: return "Near gale"
        case 8: return "Fresh gale"
        case 9: return "Strong gale"
        case 10: return "Whole gale"
        case 11: return "Violent storm"
        case 12: return "Hurricane force"
        default: return "Calm"
        }
    }

    public static func gustsAtString(_ timeString: String) -> String {
        "Gusts at \(timeString)."
    }

    public static func precipitationUnitString(_ unit: Precipitation.Unit) -> String {
        switch unit {
        case .millimeters: return "mm"
        case .centimeters: return "cm"
        case .inches: return "″"
        }
    }

    public static func precipitationValueString(_ precip: Precipitation) -> String {
        let decimals: Int
        switch precip.unit {
        case .millimeters, .centimeters: decimals = 1
        case .inches: decimals = 2
        }
        return formatNumber(precip.value, decimals: decimals)
    }

    public static func precipitationString(_ precip: Precipitation) -> String {
        if precip.unit == .inches {
            return "\(precipitationValueString(precip))″"
        }
        return "\(precipitationValueString(precip)) \(precipitationUnitString(precip.unit))"
    }

    public static func precipitationIntensityLabel(mmPerHour: Double) -> String {
        if mmPerHour < 2.5 { return "Light" }
        if mmPerHour < 10.0 { return "Moderate" }
        return "Heavy"
    }

    public static func popString(_ pop: Pop) -> String {
        "\(pop.value)%"
    }

    public static func pressureUnitString(_ unit: Pressure.Unit) -> String {
        switch unit {
        case .hectopascal: return "hPa"
        case .inchesOfMercury: return "inHg"
        case .millimetersOfMercury: return "mmHg"
        }
    }

    public static func pressureValueString(_ pressure: Pressure) -> String {
        let decimals: Int
        switch pressure.unit {
        case .hectopascal, .millimetersOfMercury: decimals = 0
        case .inchesOfMercury: decimals = 2
        }
        return formatNumber(pressure.value, decimals: decimals)
    }

    public static func pressureString(_ pressure: Pressure) -> String {
        "\(pressureValueString(pressure)) \(pressureUnitString(pressure.unit))"
    }

    public static func pressureTrendString(_ trend: PressureTrend) -> String {
        switch trend {
        case .rising: return "Rising"
        case .falling: return "Falling"
        case .stable: return "Steady"
        }
    }

    public static func humidityString(_ humidity: Humidity) -> String {
        "\(Int(humidity.value.rounded()))%"
    }

    public static func visibilityUnitString(_ unit: Visibility.Unit) -> String {
        switch unit {
        case .meters: return "m"
        case .feet: return "ft"
        case .kilometers: return "km"
        case .miles: return "mi"
        }
    }

    public static func visibilityValueString(_ vis: Visibility) -> String {
        let decimals: Int
        switch vis.unit {
        case .meters, .feet: decimals = 0
        case .kilometers, .miles: decimals = 1
        }
        return formatNumber(vis.value, decimals: decimals)
    }

    public static func visibilityString(_ vis: Visibility) -> String {
        "\(visibilityValueString(vis)) \(visibilityUnitString(vis.unit))"
    }

    public static func visibilityDescriptionString(_ desc: Visibility.Description) -> String {
        switch desc {
        case .excellent: return "Exceptionally clear visibility."
        case .veryGood: return "Very clear visibility."
        case .good: return "Fairly clear visibility for most activities."
        case .moderate: return "Slightly reduced visibility with minor disruption."
        case .poor: return "Reduced visibility that may affect travel."
        case .veryPoor: return "Hazardous visibility for travel."
        }
    }

    public static func uvIndexRiskString(_ risk: UvIndex.Risk) -> String {
        switch risk {
        case .low: return "Low"
        case .moderate: return "Moderate"
        case .high: return "High"
        case .veryHigh: return "Very high"
        case .extreme: return "Extreme"
        }
    }

    public static func uvProtectionString(_ protection: UseProtection, is24Hour: Bool) -> String {
        switch protection {
        case .none:
            return "Low for the rest of the day."
        case .untilEndOfDay:
            return "Use sun protection rest of the day."
        case .fromUntil(let start, let end, let zone):
            return "Use sun protection \(formatTime(start, in: zone, is24Hour: is24Hour))-\(formatTime(end, in: zone, is24Hour: is24Hour))."
        case .until(let end, let zone):
            return "Use sun protection until \(formatTime(end, in: zone, is24Hour: is24Hour))."
        case .fromUntilEndOfDay(let start, let zone):
            return "Use sun protection from \(formatTime(start, in: zone, is24Hour: is24Hour))."
        }
    }

    public static func feelsLikeComparisonString(_ comparison: FeelsVsActual) -> String {
        switch comparison {
        case .cooler: return "It feels cooler than the actual temperature."
        case .colder: return "It feels colder than the actual temperature."
        case .warmer: return "It feels warmer than the actual temperature."
        case .hotter: return "It feels hotter than the actual temperature."
        case .similar: return "Similar to the actual temperature."
        }
    }

    public static func formatTime(_ date: Date, in timeZone: TimeZone, is24Hour: Bool) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = is24Hour ? "HH:mm" : "h:mm a"
        return formatter.string(from: date)
    }

    public static func formatHour(_ date: Date, in timeZone: TimeZone, is24Hour: Bool) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = is24Hour ? "HH" : "h a"
        return formatter.string(from: date)
    }

    public static func formatWeekday(_ day: LocalDayKey, in timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE"
        return formatter.string(from: day.date(in: timeZone))
    }

    public static func formatShortDate(_ day: LocalDayKey, in timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM d"
        return formatter.string(from: day.date(in: timeZone))
    }

    public static func formatDateTime(_ date: Date, in timeZone: TimeZone, is24Hour: Bool) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = is24Hour ? "EEE, HH:mm" : "EEE, h:mm a"
        return formatter.string(from: date)
    }
}
