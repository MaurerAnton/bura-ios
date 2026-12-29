// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import BuraCore

public struct SettingsScreen: View {
    @ObservedObject var vm: BuraAppViewModel
    let theme: BuraThemeContext
    let onOpenAbout: () -> Void

    public init(vm: BuraAppViewModel, theme: BuraThemeContext, onOpenAbout: @escaping () -> Void) {
        self.vm = vm
        self.theme = theme
        self.onOpenAbout = onOpenAbout
    }

    public var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            Form {
                Section("Units") {
                    Picker("Temperature", selection: Binding(
                        get: { vm.units.temperature },
                        set: { vm.setTemperatureUnit($0) }
                    )) {
                        Text("°C (Celsius)").tag(Temperature.Unit.degreesCelsius)
                        Text("°F (Fahrenheit)").tag(Temperature.Unit.degreesFahrenheit)
                    }
                    .accessibilityIdentifier("picker_temperature_unit")

                    Picker("Wind Speed", selection: Binding(
                        get: { vm.units.windSpeed },
                        set: { vm.setWindSpeedUnit($0) }
                    )) {
                        Text("m/s (Meters per second)").tag(WindSpeed.Unit.metersPerSecond)
                        Text("km/h (Kilometers per hour)").tag(WindSpeed.Unit.kilometersPerHour)
                        Text("mi/h (Miles per hour)").tag(WindSpeed.Unit.milesPerHour)
                        Text("kn (Knots)").tag(WindSpeed.Unit.knots)
                    }
                    .accessibilityIdentifier("picker_wind_unit")

                    Picker("Precipitation", selection: Binding(
                        get: { vm.units.precipitation },
                        set: { vm.setPrecipitationUnit($0) }
                    )) {
                        Text("mm (Millimeters)").tag(Precipitation.Unit.millimeters)
                        Text("cm (Centimeters)").tag(Precipitation.Unit.centimeters)
                        Text("in (Inches)").tag(Precipitation.Unit.inches)
                    }
                    .accessibilityIdentifier("picker_precipitation_unit")

                    Picker("Snow", selection: Binding(
                        get: { vm.units.snow },
                        set: { vm.setSnowUnit($0) }
                    )) {
                        Text("mm").tag(Precipitation.Unit.millimeters)
                        Text("cm").tag(Precipitation.Unit.centimeters)
                        Text("in").tag(Precipitation.Unit.inches)
                    }
                    .accessibilityIdentifier("picker_snow_unit")

                    Picker("Pressure", selection: Binding(
                        get: { vm.units.pressure },
                        set: { vm.setPressureUnit($0) }
                    )) {
                        Text("hPa (Hectopascal)").tag(Pressure.Unit.hectopascal)
                        Text("inHg (Inches of mercury)").tag(Pressure.Unit.inchesOfMercury)
                        Text("mmHg (Millimeters of mercury)").tag(Pressure.Unit.millimetersOfMercury)
                    }
                    .accessibilityIdentifier("picker_pressure_unit")

                    Picker("Visibility", selection: Binding(
                        get: { vm.units.visibility },
                        set: { vm.setVisibilityUnit($0) }
                    )) {
                        Text("km (Kilometers)").tag(Visibility.Unit.kilometers)
                        Text("mi (Miles)").tag(Visibility.Unit.miles)
                        Text("m (Meters)").tag(Visibility.Unit.meters)
                        Text("ft (Feet)").tag(Visibility.Unit.feet)
                    }
                    .accessibilityIdentifier("picker_visibility_unit")
                }

                Section("Appearance") {
                    Picker("Theme", selection: Binding(
                        get: { vm.theme },
                        set: { vm.setTheme($0) }
                    )) {
                        Text("Follow system").tag(ThemeMode.followSystem)
                        Text("Light").tag(ThemeMode.light)
                        Text("Dark").tag(ThemeMode.dark)
                    }
                    .pickerStyle(.inline)
                    .accessibilityIdentifier("picker_theme")
                }

                Section("Credits & License") {
                    Button {
                        onOpenAbout()
                    } label: {
                        HStack {
                            Label("About Bura & GPLv3 License", systemImage: "info.circle")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(theme.secondaryText)
                        }
                    }
                    .accessibilityIdentifier("btn_open_about")

                    Text("Weather data by Open-Meteo.com")
                        .font(.caption)
                        .foregroundColor(theme.secondaryText)
                    Text("Geocoding data by Open-Meteo.com")
                        .font(.caption)
                        .foregroundColor(theme.secondaryText)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("screen_settings")
    }
}

public struct AboutLicenseScreen: View {
    let theme: BuraThemeContext

    public init(theme: BuraThemeContext) {
        self.theme = theme
    }

    public var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Bura for iOS")
                            .font(.title2.weight(.bold))
                            .foregroundColor(theme.primaryText)
                        Text("Version 1.0.0 · GPL-3.0-only")
                            .font(.subheadline)
                            .foregroundColor(theme.accent)
                        Text("A native Swift, SwiftUI, CoreLocation, and Canvas weather app port of davidtakac/bura (commit 5812bb2).")
                            .font(.subheadline)
                            .foregroundColor(theme.secondaryText)
                    }
                    .buraCard(theme: theme)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Data Attribution")
                            .font(.headline)
                            .foregroundColor(theme.primaryText)
                        Text("Weather forecast data is fetched from Open-Meteo.com and geocoding search results are provided by Open-Meteo Geocoding API. All weather icons are rendered with native SwiftUI vector graphics.")
                            .font(.subheadline)
                            .foregroundColor(theme.secondaryText)
                    }
                    .buraCard(theme: theme)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("GNU General Public License v3.0")
                            .font(.headline)
                            .foregroundColor(theme.primaryText)
                        Text("Copyright (C) 2026 Anton Maurer (iOS port)\nCopyright (C) 2024 David Takac and Bura contributors (Android upstream)\n\nUpstream: https://github.com/davidtakac/bura\nLicense: GNU General Public License v3.0 only (GPL-3.0-only)\n\nThis program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, version 3 of the License only.\n\nThis program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the LICENSE file distributed with this application for full license text.")
                            .font(.caption)
                            .foregroundColor(theme.secondaryText)
                    }
                    .buraCard(theme: theme)
                }
                .padding(14)
            }
        }
        .navigationTitle("About & License")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("screen_about")
    }
}
