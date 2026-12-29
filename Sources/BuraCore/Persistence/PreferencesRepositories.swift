// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public final class SelectedUnitsRepository {
    private let prefs: UserDefaults
    private let tempKey = "temp_unit"
    private let rainKey = "rain_unit"
    private let showersKey = "showers_unit"
    private let snowKey = "snow_unit"
    private let precipKey = "precip_unit"
    private let pressureKey = "pressure_unit"
    private let visKey = "vis_unit"
    private let windKey = "wind_unit"

    public init(prefs: UserDefaults = .standard) {
        self.prefs = prefs
    }

    public func getSelectedUnits() -> Units {
        let defaults = Units.default
        return Units(
            temperature: prefs.string(forKey: tempKey).flatMap(Temperature.Unit.init(rawValue:)) ?? defaults.temperature,
            rain: prefs.string(forKey: rainKey).flatMap(Precipitation.Unit.init(rawValue:)) ?? defaults.rain,
            showers: prefs.string(forKey: showersKey).flatMap(Precipitation.Unit.init(rawValue:)) ?? defaults.showers,
            snow: prefs.string(forKey: snowKey).flatMap(Precipitation.Unit.init(rawValue:)) ?? defaults.snow,
            precipitation: prefs.string(forKey: precipKey).flatMap(Precipitation.Unit.init(rawValue:)) ?? defaults.precipitation,
            windSpeed: prefs.string(forKey: windKey).flatMap(WindSpeed.Unit.init(rawValue:)) ?? defaults.windSpeed,
            pressure: prefs.string(forKey: pressureKey).flatMap(Pressure.Unit.init(rawValue:)) ?? defaults.pressure,
            visibility: prefs.string(forKey: visKey).flatMap(Visibility.Unit.init(rawValue:)) ?? defaults.visibility
        )
    }

    public func selectTemperatureUnit(_ unit: Temperature.Unit) { prefs.set(unit.rawValue, forKey: tempKey) }
    public func selectWindSpeedUnit(_ unit: WindSpeed.Unit) { prefs.set(unit.rawValue, forKey: windKey) }
    public func selectMixedPrecipitationUnit(_ unit: Precipitation.Unit) { prefs.set(unit.rawValue, forKey: precipKey) }
    public func selectRainUnit(_ unit: Precipitation.Unit) { prefs.set(unit.rawValue, forKey: rainKey) }
    public func selectShowersUnit(_ unit: Precipitation.Unit) { prefs.set(unit.rawValue, forKey: showersKey) }
    public func selectSnowUnit(_ unit: Precipitation.Unit) { prefs.set(unit.rawValue, forKey: snowKey) }
    public func selectPressureUnit(_ unit: Pressure.Unit) { prefs.set(unit.rawValue, forKey: pressureKey) }
    public func selectVisibilityUnit(_ unit: Visibility.Unit) { prefs.set(unit.rawValue, forKey: visKey) }
}

public enum ThemeMode: String, CaseIterable, Codable, Sendable {
    case dark
    case light
    case followSystem
}

public final class ThemeRepository {
    private let prefs: UserDefaults
    private let darkModeKey = "dark_mode"

    public init(prefs: UserDefaults = .standard) {
        self.prefs = prefs
    }

    public func getTheme() -> ThemeMode {
        prefs.string(forKey: darkModeKey).flatMap(ThemeMode.init(rawValue:)) ?? .followSystem
    }

    public func setTheme(_ mode: ThemeMode) {
        prefs.set(mode.rawValue, forKey: darkModeKey)
    }
}
