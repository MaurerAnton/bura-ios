// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import BuraCore

public enum DetailDestination: Hashable {
    case hourly
    case temperature
    case feelsLike
    case precipitation
    case uvIndex
    case wind
    case pressure
    case humidity
    case visibility
    case sun
}

public struct SummaryScreen: View {
    @ObservedObject var vm: BuraAppViewModel
    let theme: BuraThemeContext
    let is24Hour: Bool
    let onOpenPlacePicker: () -> Void
    let onOpenSettings: () -> Void
    let onNavigate: (DetailDestination) -> Void

    public init(
        vm: BuraAppViewModel,
        theme: BuraThemeContext,
        is24Hour: Bool,
        onOpenPlacePicker: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void,
        onNavigate: @escaping (DetailDestination) -> Void
    ) {
        self.vm = vm
        self.theme = theme
        self.is24Hour = is24Hour
        self.onOpenPlacePicker = onOpenPlacePicker
        self.onOpenSettings = onOpenSettings
        self.onNavigate = onNavigate
    }

    public var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            switch vm.summaryState {
            case .initial, .loading:
                loadingView
            case .success(let data):
                summaryGrid(data)
            case .failedToDownload, .outdated, .noSelectedPlace:
                errorView
            }
        }
        .navigationTitle(vm.currentPlace?.name ?? "Bura")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(action: onOpenPlacePicker) {
                    Label("Places", systemImage: "mappin.and.ellipse")
                }
                .accessibilityIdentifier("btn_open_places")
            }
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                if case .success(let summary) = vm.summaryState {
                    ShareLink(item: ForecastExporter.exportTextBulletin(from: summary, is24Hour: is24Hour)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier("btn_share_forecast")
                }

                Button {
                    Task { await vm.refreshAll() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .accessibilityIdentifier("btn_refresh")

                Button(action: onOpenSettings) {
                    Image(systemName: "gearshape")
                }
                .accessibilityIdentifier("btn_open_settings")
            }
        }
    }

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
            Text("Loading forecast...")
                .font(.subheadline)
                .foregroundColor(theme.secondaryText)
        }
        .accessibilityIdentifier("summary.loading")
    }

    private var errorView: some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 42))
                .foregroundColor(.orange)
            Text(errorTitle)
                .font(.headline)
                .foregroundColor(theme.primaryText)
            Text(errorSubtitle)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundColor(theme.secondaryText)
                .padding(.horizontal, 24)
            Button("Try again") {
                Task { await vm.refreshAll() }
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("btn_try_again")

            Button("Select place", action: onOpenPlacePicker)
                .accessibilityIdentifier("btn_select_place")
        }
        .accessibilityIdentifier("summary.error")
    }

    private var errorTitle: String {
        switch vm.summaryState {
        case .noSelectedPlace: return "No selected place."
        case .outdated: return "Forecast data expired"
        default: return "Unable to load forecast"
        }
    }

    private var errorSubtitle: String {
        switch vm.summaryState {
        case .noSelectedPlace: return "Choose a location to see its weather forecast."
        case .outdated: return "Your forecast data has expired. Connect to the Internet and try again."
        default: return "Failed to download forecast. Connect to the Internet and try again."
        }
    }

    private func summaryGrid(_ data: SummarySuccess) -> some View {
        ScrollView {
            VStack(spacing: 14) {
                nowHeroCard(data)
                hourlyStripCard(data)
                dailyListCard(data)

                VStack(spacing: 14) {
                    HStack(alignment: .top, spacing: 14) {
                        precipitationTile(data)
                        uvIndexTile(data)
                    }
                    HStack(alignment: .top, spacing: 14) {
                        windTile(data)
                        pressureTile(data)
                    }
                    HStack(alignment: .top, spacing: 14) {
                        humidityTile(data)
                        visibilityTile(data)
                    }
                    HStack(alignment: .top, spacing: 14) {
                        sunTile(data)
                        feelsLikeTile(data)
                    }
                }

                Text("Weather data by Open-Meteo.com")
                    .font(.caption)
                    .foregroundColor(theme.secondaryText)
                    .padding(.top, 4)
                    .padding(.bottom, 24)
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
        }
        .accessibilityIdentifier("summary.scroll")
    }

    // MARK: - Now Hero Card

    private func nowHeroCard(_ data: SummarySuccess) -> some View {
        VStack(spacing: 10) {
            Text(WeatherFormatter.formatDateTime(data.nowDate, in: data.timeZone, is24Hour: is24Hour))
                .font(.subheadline.weight(.medium))
                .foregroundColor(.white.opacity(0.85))

            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(WeatherFormatter.temperatureValueString(data.now.temp))
                        .font(.system(size: 64, weight: .thin, design: .rounded))
                        .foregroundColor(.white)
                        .accessibilityIdentifier("summary.now_temp")
                    Text(data.now.cond.localizedDescription)
                        .font(.headline)
                        .foregroundColor(.white.opacity(0.95))
                        .accessibilityIdentifier("summary.now_condition")
                    Text("H:\(WeatherFormatter.temperatureValueString(data.now.maxTemp))  L:\(WeatherFormatter.temperatureValueString(data.now.minTemp))")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.white.opacity(0.86))
                }
                Spacer()
                WeatherIconView(kind: data.now.cond.iconKind, size: 96, isDarkTheme: theme.isDark)
            }

            HStack {
                Text(WeatherFormatter.feelsLikeString(data.now.feelsLike))
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white.opacity(0.9))
                Spacer()
                Text(data.place.subtitle.isEmpty ? data.timeZone.identifier : data.place.subtitle)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.8))
                    .lineLimit(1)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(theme.heroGradient)
                .shadow(color: Color.black.opacity(0.18), radius: 10, x: 0, y: 4)
        )
    }

    // MARK: - Hourly Strip

    private func hourlyStripCard(_ data: SummarySuccess) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Hourly Forecast")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(theme.primaryText)
                Spacer()
                Button {
                    onNavigate(.hourly)
                } label: {
                    HStack(spacing: 4) {
                        Text("Details")
                        Image(systemName: "chevron.right")
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundColor(theme.accent)
                }
                .accessibilityIdentifier("btn_open_hourly")
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(Array(data.hourly.prefix(25).enumerated()), id: \.offset) { _, item in
                        switch item {
                        case .weather(let time, let zone, let isNow, let temp, let pop, let desc):
                            VStack(spacing: 5) {
                                Text(isNow ? "Now" : WeatherFormatter.formatHour(time, in: zone, is24Hour: is24Hour))
                                    .font(.caption.weight(isNow ? .bold : .medium))
                                    .foregroundColor(isNow ? theme.accent : theme.secondaryText)
                                WeatherIconView(kind: desc.iconKind, size: 28, isDarkTheme: theme.isDark)
                                Text(WeatherFormatter.temperatureValueString(temp))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(theme.primaryText)
                                if let pop {
                                    Text("\(pop.value)%")
                                        .font(.caption2.weight(.medium))
                                        .foregroundColor(theme.appColors.popColor.swiftUIColor)
                                } else {
                                    Text(" ")
                                        .font(.caption2)
                                }
                            }
                            .frame(width: 52)
                        case .sun(let time, let zone, let event):
                            VStack(spacing: 5) {
                                Text(event == .rise ? "Sunrise" : "Sunset")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundColor(.orange)
                                WeatherIconView(kind: event == .rise ? .sunrise : .sunset, size: 28, isDarkTheme: theme.isDark)
                                Text(WeatherFormatter.formatTime(time, in: zone, is24Hour: is24Hour))
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(theme.primaryText)
                                Text(" ")
                                    .font(.caption2)
                            }
                            .frame(width: 58)
                        }
                    }
                }
                .padding(.vertical, 2)
            }
            .accessibilityIdentifier("summary.hourly_strip")
        }
        .buraCard(theme: theme)
    }

    // MARK: - Daily Forecast List

    private func dailyListCard(_ data: SummarySuccess) -> some View {
        let globalMin = data.daily.minTemp.convert(to: .degreesCelsius).value
        let globalMax = data.daily.maxTemp.convert(to: .degreesCelsius).value
        let span = max(globalMax - globalMin, 1.0)

        return VStack(alignment: .leading, spacing: 10) {
            Text("Daily Forecast")
                .font(.subheadline.weight(.bold))
                .foregroundColor(theme.primaryText)

            ForEach(Array(data.daily.days.enumerated()), id: \.offset) { _, day in
                Button {
                    onNavigate(.temperature)
                } label: {
                    HStack(spacing: 10) {
                        Text(day.isToday ? "Today" : WeatherFormatter.formatWeekday(day.time, in: day.timeZone))
                            .font(.subheadline.weight(day.isToday ? .bold : .medium))
                            .foregroundColor(theme.primaryText)
                            .frame(width: 56, alignment: .leading)

                        WeatherIconView(kind: day.desc.iconKind, size: 28, isDarkTheme: theme.isDark)

                        Text(day.pop != nil ? "\(day.pop?.value ?? 0)%" : "")
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(theme.appColors.popColor.swiftUIColor)
                            .frame(width: 30, alignment: .leading)

                        Text(WeatherFormatter.temperatureValueString(day.min))
                            .font(.subheadline)
                            .foregroundColor(theme.secondaryText)
                            .frame(width: 34, alignment: .trailing)

                        // Range bar
                        GeometryReader { geo in
                            let dMin = day.min.convert(to: .degreesCelsius).value
                            let dMax = day.max.convert(to: .degreesCelsius).value
                            let startFrac = CGFloat((dMin - globalMin) / span)
                            let widthFrac = max(CGFloat((dMax - dMin) / span), 0.08)
                            let totalW = geo.size.width
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(theme.divider)
                                    .frame(height: 5)
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [
                                                theme.appColors.temperatureColor(for: day.min).swiftUIColor,
                                                theme.appColors.temperatureColor(for: day.max).swiftUIColor
                                            ],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: max(totalW * widthFrac, 8), height: 5)
                                    .offset(x: totalW * min(max(startFrac, 0), 0.92))
                            }
                            .frame(maxHeight: .infinity, alignment: .center)
                        }
                        .frame(height: 16)

                        Text(WeatherFormatter.temperatureValueString(day.max))
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(theme.primaryText)
                            .frame(width: 34, alignment: .trailing)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("daily.row")
                if day.time != data.daily.days.last?.time {
                    Divider().background(theme.divider)
                }
            }
        }
        .buraCard(theme: theme)
        .accessibilityIdentifier("summary.daily_list")
    }

    // MARK: - 2-Column Metric Tiles

    private func precipitationTile(_ data: SummarySuccess) -> some View {
        Button {
            onNavigate(.precipitation)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Precipitation", systemImage: "cloud.rain")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(theme.secondaryText)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundColor(theme.secondaryText)
                }
                Text(WeatherFormatter.precipitationString(data.precip.past.total))
                    .font(.title3.weight(.bold))
                    .foregroundColor(theme.primaryText)
                Text("In last \(data.precip.past.inHours)h")
                    .font(.caption2)
                    .foregroundColor(theme.secondaryText)
                Text(futurePrecipSummaryText(data.precip.future))
                    .font(.caption2)
                    .foregroundColor(theme.accent)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .buraCard(theme: theme, padding: 12)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tile_precipitation")
    }

    private func futurePrecipSummaryText(_ future: FuturePrecipitation) -> String {
        switch future {
        case .inHours(let hrs, let total):
            return "Next \(hrs)h: \(WeatherFormatter.precipitationString(total))"
        case .onDay(let day, let total):
            return "Next: \(WeatherFormatter.precipitationString(total))"
        case .none(let days):
            return "None expected in next \(days)d"
        }
    }

    private func uvIndexTile(_ data: SummarySuccess) -> some View {
        Button {
            onNavigate(.uvIndex)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("UV Index", systemImage: "sun.max")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(theme.secondaryText)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundColor(theme.secondaryText)
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(data.uvIndex.now.value)")
                        .font(.title2.weight(.bold))
                        .foregroundColor(theme.primaryText)
                    Text(WeatherFormatter.uvIndexRiskString(data.uvIndex.now.risk))
                        .font(.caption.weight(.semibold))
                        .foregroundColor(theme.appColors.uvIndexColor(for: data.uvIndex.now).swiftUIColor)
                }
                Text(WeatherFormatter.uvProtectionString(data.uvIndex.useProtection, is24Hour: is24Hour))
                    .font(.caption2)
                    .foregroundColor(theme.secondaryText)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .buraCard(theme: theme, padding: 12)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tile_uv")
    }

    private func windTile(_ data: SummarySuccess) -> some View {
        Button {
            onNavigate(.wind)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Wind", systemImage: "wind")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(theme.secondaryText)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundColor(theme.secondaryText)
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(WeatherFormatter.windSpeedString(data.wind.windNow.speed))
                        .font(.title3.weight(.bold))
                        .foregroundColor(theme.primaryText)
                    Text(data.wind.windNow.from.compass.rawValue)
                        .font(.caption.weight(.bold))
                        .foregroundColor(theme.accent)
                }
                Text(WeatherFormatter.beaufortString(data.wind.windNow.speed.beaufort))
                    .font(.caption2)
                    .foregroundColor(theme.secondaryText)
                Text("Gusts \(WeatherFormatter.windSpeedString(data.wind.gustNow))")
                    .font(.caption2)
                    .foregroundColor(theme.secondaryText)
            }
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .buraCard(theme: theme, padding: 12)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tile_wind")
    }

    private func pressureTile(_ data: SummarySuccess) -> some View {
        Button {
            onNavigate(.pressure)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Pressure", systemImage: "gauge")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(theme.secondaryText)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundColor(theme.secondaryText)
                }
                Text(WeatherFormatter.pressureString(data.pressure.now))
                    .font(.title3.weight(.bold))
                    .foregroundColor(theme.primaryText)
                HStack(spacing: 4) {
                    Image(systemName: pressureTrendIcon(data.pressure.trend))
                        .font(.caption)
                    Text(WeatherFormatter.pressureTrendString(data.pressure.trend))
                        .font(.caption.weight(.semibold))
                }
                .foregroundColor(theme.accent)
                Text("Average: \(WeatherFormatter.pressureString(data.pressure.average))")
                    .font(.caption2)
                    .foregroundColor(theme.secondaryText)
            }
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .buraCard(theme: theme, padding: 12)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tile_pressure")
    }

    private func pressureTrendIcon(_ trend: PressureTrend) -> String {
        switch trend {
        case .rising: return "arrow.up.right"
        case .falling: return "arrow.down.right"
        case .stable: return "arrow.right"
        }
    }

    private func humidityTile(_ data: SummarySuccess) -> some View {
        Button {
            onNavigate(.humidity)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Humidity", systemImage: "drop")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(theme.secondaryText)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundColor(theme.secondaryText)
                }
                Text(WeatherFormatter.humidityString(data.humidity.humidityNow))
                    .font(.title3.weight(.bold))
                    .foregroundColor(theme.primaryText)
                Text(WeatherFormatter.dewPointString(data.humidity.dewPointNow))
                    .font(.caption2)
                    .foregroundColor(theme.secondaryText)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .buraCard(theme: theme, padding: 12)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tile_humidity")
    }

    private func visibilityTile(_ data: SummarySuccess) -> some View {
        Button {
            onNavigate(.visibility)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Visibility", systemImage: "eye")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(theme.secondaryText)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundColor(theme.secondaryText)
                }
                Text(WeatherFormatter.visibilityString(data.vis.now))
                    .font(.title3.weight(.bold))
                    .foregroundColor(theme.primaryText)
                Text(WeatherFormatter.visibilityDescriptionString(data.vis.now.descriptionText))
                    .font(.caption2)
                    .foregroundColor(theme.secondaryText)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .buraCard(theme: theme, padding: 12)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tile_visibility")
    }

    private func sunTile(_ data: SummarySuccess) -> some View {
        Button {
            onNavigate(.sun)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Sun", systemImage: "sunrise")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(theme.secondaryText)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundColor(theme.secondaryText)
                }
                Text(sunTileHeadline(data.sun))
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(theme.primaryText)
                    .lineLimit(1)
                Text(sunTileSubline(data.sun))
                    .font(.caption2)
                    .foregroundColor(theme.secondaryText)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .buraCard(theme: theme, padding: 12)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tile_sun")
    }

    private func sunTileHeadline(_ sun: SunSummary) -> String {
        switch sun {
        case .sunrise(.withSunsetSoon(let t, let z, _)):
            return "Rise \(WeatherFormatter.formatTime(t, in: z, is24Hour: is24Hour))"
        case .sunrise(.withSunsetLater(let t, let z, _, _)):
            return "Rise \(WeatherFormatter.formatTime(t, in: z, is24Hour: is24Hour))"
        case .sunrise(.later(let t, let z)):
            return "Rise \(WeatherFormatter.formatDateTime(t, in: z, is24Hour: is24Hour))"
        case .sunrise(.outOfSight):
            return "Sunrise unavailable"
        case .sunset(.withSunriseSoon(let t, let z, _)):
            return "Set \(WeatherFormatter.formatTime(t, in: z, is24Hour: is24Hour))"
        case .sunset(.withSunriseLater(let t, let z, _, _)):
            return "Set \(WeatherFormatter.formatTime(t, in: z, is24Hour: is24Hour))"
        case .sunset(.later(let t, let z)):
            return "Set \(WeatherFormatter.formatDateTime(t, in: z, is24Hour: is24Hour))"
        case .sunset(.outOfSight):
            return "Sunset unavailable"
        }
    }

    private func sunTileSubline(_ sun: SunSummary) -> String {
        switch sun {
        case .sunrise(.withSunsetSoon(_, let z, let set)):
            return "Sunset \(WeatherFormatter.formatTime(set, in: z, is24Hour: is24Hour))"
        case .sunrise(.withSunsetLater(_, _, let set, let setZ)):
            return "Sunset \(WeatherFormatter.formatDateTime(set, in: setZ, is24Hour: is24Hour))"
        case .sunset(.withSunriseSoon(_, let z, let rise)):
            return "Sunrise \(WeatherFormatter.formatTime(rise, in: z, is24Hour: is24Hour))"
        case .sunset(.withSunriseLater(_, _, let rise, let riseZ)):
            return "Sunrise \(WeatherFormatter.formatDateTime(rise, in: riseZ, is24Hour: is24Hour))"
        case .sunrise(.later), .sunset(.later):
            return "Tap for solar daylight arc"
        case .sunrise(.outOfSight), .sunset(.outOfSight):
            return "No sunrise/sunset today"
        }
    }

    private func feelsLikeTile(_ data: SummarySuccess) -> some View {
        Button {
            onNavigate(.feelsLike)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Feels like", systemImage: "thermometer.medium")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(theme.secondaryText)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundColor(theme.secondaryText)
                }
                Text(WeatherFormatter.temperatureString(data.feelsLike.feelsLikeNow))
                    .font(.title3.weight(.bold))
                    .foregroundColor(theme.primaryText)
                Text(WeatherFormatter.actualString(data.feelsLike.actualNow))
                    .font(.caption2)
                    .foregroundColor(theme.accent)
                Text(WeatherFormatter.feelsLikeComparisonString(data.feelsLike.vsActual))
                    .font(.caption2)
                    .foregroundColor(theme.secondaryText)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .buraCard(theme: theme, padding: 12)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tile_feels_like")
    }
}
