// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public enum MoonPhase: String, CaseIterable, Equatable, Sendable {
    case newMoon
    case waxingCrescent
    case firstQuarter
    case waxingGibbous
    case fullMoon
    case waningGibbous
    case lastQuarter
    case waningCrescent

    public var displayName: String {
        switch self {
        case .newMoon: return "New Moon"
        case .waxingCrescent: return "Waxing Crescent"
        case .firstQuarter: return "First Quarter"
        case .waxingGibbous: return "Waxing Gibbous"
        case .fullMoon: return "Full Moon"
        case .waningGibbous: return "Waning Gibbous"
        case .lastQuarter: return "Last Quarter"
        case .waningCrescent: return "Waning Crescent"
        }
    }

    public var symbolName: String {
        switch self {
        case .newMoon: return "moon"
        case .waxingCrescent: return "moon.circle"
        case .firstQuarter: return "moon.circle.fill"
        case .waxingGibbous: return "moon.fill"
        case .fullMoon: return "moon.circle.fill"
        case .waningGibbous: return "moon.fill"
        case .lastQuarter: return "moon.circle.fill"
        case .waningCrescent: return "moon.circle"
        }
    }
}

public struct MoonInfo: Equatable, Sendable {
    public let ageDays: Double
    public let phaseFraction: Double
    public let illuminationFraction: Double
    public let phase: MoonPhase

    public init(ageDays: Double, phaseFraction: Double, illuminationFraction: Double, phase: MoonPhase) {
        self.ageDays = ageDays
        self.phaseFraction = phaseFraction
        self.illuminationFraction = illuminationFraction
        self.phase = phase
    }
}

public struct SolarPosition: Equatable, Sendable {
    public let elevationDegrees: Double
    public let azimuthDegrees: Double
    public let isAboveHorizon: Bool
    public let twilightState: TwilightState

    public init(elevationDegrees: Double, azimuthDegrees: Double, isAboveHorizon: Bool, twilightState: TwilightState) {
        self.elevationDegrees = elevationDegrees
        self.azimuthDegrees = azimuthDegrees
        self.isAboveHorizon = isAboveHorizon
        self.twilightState = twilightState
    }
}

public enum TwilightState: String, Equatable, Sendable {
    case day
    case civilTwilight
    case nauticalTwilight
    case astronomicalTwilight
    case night

    public var label: String {
        switch self {
        case .day: return "Daylight"
        case .civilTwilight: return "Civil twilight"
        case .nauticalTwilight: return "Nautical twilight"
        case .astronomicalTwilight: return "Astronomical twilight"
        case .night: return "Night"
        }
    }
}

public enum AstronomyCalculator {
    /// Synodic month length in days.
    public static let synodicMonthDays = 29.53058867
    /// Reference New Moon on 2000-01-06 18:14 UTC (epoch 947182440 seconds).
    public static let referenceNewMoonEpoch = 947_182_440.0

    /// Calculates moon phase and illumination for a given UTC date.
    public static func moonInfo(at date: Date) -> MoonInfo {
        let daysSince = (date.timeIntervalSince1970 - referenceNewMoonEpoch) / 86400.0
        var fraction = (daysSince / synodicMonthDays).truncatingRemainder(dividingBy: 1.0)
        if fraction < 0 { fraction += 1.0 }
        let ageDays = fraction * synodicMonthDays
        let illumination = (1.0 - cos(fraction * 2.0 * Double.pi)) / 2.0

        let phase: MoonPhase
        switch fraction {
        case 0.0..<0.03125: phase = .newMoon
        case 0.03125..<0.21875: phase = .waxingCrescent
        case 0.21875..<0.28125: phase = .firstQuarter
        case 0.28125..<0.46875: phase = .waxingGibbous
        case 0.46875..<0.53125: phase = .fullMoon
        case 0.53125..<0.71875: phase = .waningGibbous
        case 0.71875..<0.78125: phase = .lastQuarter
        default: phase = .waningCrescent
        }

        return MoonInfo(ageDays: ageDays, phaseFraction: fraction, illuminationFraction: illumination, phase: phase)
    }

    /// Calculates solar elevation and azimuth using NOAA solar position algorithm.
    public static func solarPosition(at date: Date, latitude: Double, longitude: Double) -> SolarPosition {
        let jd = julianDay(from: date)
        let t = (jd - 2451545.0) / 36525.0

        let geomMeanLong = normalizedDegrees(280.46646 + t * (36000.76983 + 0.0003032 * t))
        let geomMeanAnom = 357.52911 + t * (35999.05029 - 0.0001537 * t)
        let eccent = 0.016708634 - t * (0.000042037 + 0.0000001267 * t)
        let eqOfCenter = sin(deg2rad(geomMeanAnom)) * (1.914602 - t * (0.004817 + 0.000014 * t))
            + sin(deg2rad(2.0 * geomMeanAnom)) * (0.019993 - 0.000101 * t)
            + sin(deg2rad(3.0 * geomMeanAnom)) * 0.000289
        let trueLong = geomMeanLong + eqOfCenter
        let omega = 125.04 - 1934.136 * t
        let appLong = trueLong - 0.00569 - 0.00478 * sin(deg2rad(omega))
        let meanObliq = 23.0 + (26.0 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60.0) / 60.0
        let obliqCorr = meanObliq + 0.00256 * cos(deg2rad(omega))
        let declination = rad2deg(asin(sin(deg2rad(obliqCorr)) * sin(deg2rad(appLong))))

        let y = pow(tan(deg2rad(obliqCorr / 2.0)), 2.0)
        let eqTime = 4.0 * rad2deg(
            y * sin(2.0 * deg2rad(geomMeanLong))
                - 2.0 * eccent * sin(deg2rad(geomMeanAnom))
                + 4.0 * eccent * y * sin(deg2rad(geomMeanAnom)) * cos(2.0 * deg2rad(geomMeanLong))
                - 0.5 * y * y * sin(4.0 * deg2rad(geomMeanLong))
                - 1.25 * eccent * eccent * sin(2.0 * deg2rad(geomMeanAnom))
        )

        let utcMinutes = utcMinutesOfDay(from: date)
        var trueSolarTime = utcMinutes + eqTime + 4.0 * longitude
        trueSolarTime = ((trueSolarTime.truncatingRemainder(dividingBy: 1440.0)) + 1440.0).truncatingRemainder(dividingBy: 1440.0)
        let hourAngle = trueSolarTime / 4.0 - 180.0

        let latRad = deg2rad(latitude)
        let declRad = deg2rad(declination)
        let haRad = deg2rad(hourAngle)

        let sinElev = sin(latRad) * sin(declRad) + cos(latRad) * cos(declRad) * cos(haRad)
        let elevation = rad2deg(asin(min(max(sinElev, -1.0), 1.0)))

        let cosAz = ((sin(declRad) - sin(latRad) * sin(deg2rad(elevation))) / max(cos(latRad) * cos(deg2rad(elevation)), 0.000001))
        var azimuth = rad2deg(acos(min(max(cosAz, -1.0), 1.0)))
        if hourAngle > 0 {
            azimuth = 360.0 - azimuth
        } else {
            azimuth = azimuth + 180.0
        }
        azimuth = normalizedDegrees(azimuth)

        let twilight: TwilightState
        switch elevation {
        case 0.0...: twilight = .day
        case -6.0..<0.0: twilight = .civilTwilight
        case -12.0..<(-6.0): twilight = .nauticalTwilight
        case -18.0..<(-12.0): twilight = .astronomicalTwilight
        default: twilight = .night
        }

        return SolarPosition(
            elevationDegrees: elevation,
            azimuthDegrees: azimuth,
            isAboveHorizon: elevation > 0,
            twilightState: twilight
        )
    }

    /// Approximate fraction of the day's arc elapsed between sunrise and sunset (0..1), or nil outside daylight.
    public static func daylightProgress(now: Date, sunrise: Date, sunset: Date) -> Double? {
        guard sunset > sunrise, now >= sunrise, now <= sunset else { return nil }
        return now.timeIntervalSince(sunrise) / sunset.timeIntervalSince(sunrise)
    }

    private static func julianDay(from date: Date) -> Double {
        date.timeIntervalSince1970 / 86400.0 + 2440587.5
    }

    private static func utcMinutesOfDay(from date: Date) -> Double {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let comps = cal.dateComponents([.hour, .minute, .second], from: date)
        return Double(comps.hour ?? 0) * 60.0 + Double(comps.minute ?? 0) + Double(comps.second ?? 0) / 60.0
    }

    private static func normalizedDegrees(_ deg: Double) -> Double {
        let m = deg.truncatingRemainder(dividingBy: 360.0)
        return m < 0 ? m + 360.0 : m
    }

    private static func deg2rad(_ deg: Double) -> Double { deg * .pi / 180.0 }
    private static func rad2deg(_ rad: Double) -> Double { rad * 180.0 / .pi }
}
