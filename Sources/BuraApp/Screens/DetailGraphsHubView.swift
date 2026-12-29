// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import BuraCore

public struct DaySelectorBar: View {
    public let days: [LocalDayKey]
    @Binding public var selectedIndex: Int
    public let timeZone: TimeZone
    public let theme: BuraThemeContext

    public init(days: [LocalDayKey], selectedIndex: Binding<Int>, timeZone: TimeZone, theme: BuraThemeContext) {
        self.days = days
        self._selectedIndex = selectedIndex
        self.timeZone = timeZone
        self.theme = theme
    }

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(days.enumerated()), id: \.offset) { idx, day in
                    let active = idx == selectedIndex
                    Button {
                        selectedIndex = idx
                    } label: {
                        Text(idx == 0 ? "Today" : WeatherFormatter.formatWeekday(day, in: timeZone))
                            .font(.caption.weight(active ? .bold : .medium))
                            .foregroundColor(active ? .white : theme.primaryText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                Capsule()
                                    .fill(active ? theme.accent : theme.cardSecondary)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("day_tab_\(idx)")
                }
            }
            .padding(.vertical, 4)
        }
    }
}

public struct DetailGraphsHubView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var vm: BuraAppViewModel
    let theme: BuraThemeContext
    let is24Hour: Bool

    @State private var selectedDayIndex: Int = 0

    public init(vm: BuraAppViewModel, theme: BuraThemeContext, is24Hour: Bool) {
        self.vm = vm
        self.theme = theme
        self.is24Hour = is24Hour
    }

    public var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            if let data = vm.detailData {
                ScrollView {
                    VStack(spacing: 16) {
                        dayHeaderCard(data)
                        essentialSection(data)
                        detailedGraphLinks(data)
                    }
                    .padding(14)
                }
            } else {
                ProgressView()
            }
        }
        .navigationTitle("Hourly & Graphs")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("screen_hourly")
    }

    private func dayHeaderCard(_ data: DetailScreenData) -> some View {
        let summaries = data.temperatureGraphSummaries ?? []
        let safeIdx = min(max(selectedDayIndex, 0), max(summaries.count - 1, 0))
        let summary = summaries.isEmpty ? nil : summaries[safeIdx]

        return VStack(alignment: .leading, spacing: 12) {
            if !summaries.isEmpty {
                DaySelectorBar(
                    days: summaries.map(\.day),
                    selectedIndex: $selectedDayIndex,
                    timeZone: data.timeZone,
                    theme: theme
                )
            }
            if let s = summary {
                HStack(spacing: 12) {
                    WeatherIconView(kind: s.condition.iconKind, size: 44, isDarkTheme: theme.isDark)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.condition.localizedDescription)
                            .font(.headline)
                            .foregroundColor(theme.primaryText)
                        Text("High \(WeatherFormatter.temperatureString(s.maxTemp)) · Low \(WeatherFormatter.temperatureString(s.minTemp))")
                            .font(.subheadline)
                            .foregroundColor(theme.secondaryText)
                    }
                    Spacer()
                    if let nowInfo = s.now {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(WeatherFormatter.temperatureString(nowInfo.temp))
                                .font(.title3.weight(.bold))
                                .foregroundColor(theme.primaryText)
                            Text("Feels \(WeatherFormatter.temperatureString(nowInfo.feelsLike))")
                                .font(.caption)
                                .foregroundColor(theme.secondaryText)
                        }
                    }
                }
            HStack {
                Text("Weather Advisories")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(theme.primaryText)
                Spacer()
                Text("Share")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(theme.accent)
            }
            if let summary = summaryFromData(data) {
                let advisories = buildWeatherAdvisories(from: summary)
                VStack(alignment: .leading, spacing: 6) {
                    Text(advisories.clothingSummary)
                        .font(.caption.weight(.medium))
                        .foregroundColor(theme.primaryText)
                    if advisories.items.isEmpty {
                        Text("No active weather hazards. Conditions look calm.")
                            .font(.caption2)
                            .foregroundColor(theme.secondaryText)
                    } else {
                        ForEach(advisories.items) { item in
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: item.severity >= 3 ? "exclamationmark.triangle.fill" : "info.circle")
                                    .font(.caption)
                                    .foregroundColor(item.severity >= 3 ? .orange : theme.accent)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.title)
                                        .font(.caption.weight(.bold))
                                        .foregroundColor(theme.primaryText)
                                    Text(item.detail)
                                        .font(.caption2)
                                        .foregroundColor(theme.secondaryText)
                                }
                            }
                        }
                    }
                }
                .padding(.top, 4)
            }
        }
        .buraCard(theme: theme)
    }

    private func summaryFromData(_ data: DetailScreenData) -> SummarySuccess? {
        guard let now = data.nowSummary,
              let hourly = data.hourlySummary,
              let daily = data.daily,
              let precip = data.precipSummary,
              let uv = data.uvSummary,
              let wind = data.windSummary,
              let pressure = data.pressureSummary,
              let humidity = data.humiditySummary,
              let vis = data.visibilitySummary,
              let sun = data.sunSummary,
              let feels = data.feelsLikeSummary else { return nil }
        return SummarySuccess(
            place: data.place,
            timeZone: data.timeZone,
            now: now,
            hourly: hourly,
            daily: daily,
            precip: precip,
            uvIndex: uv,
            wind: wind,
            pressure: pressure,
            humidity: humidity,
            vis: vis,
            sun: sun,
            feelsLike: feels,
            units: data.units
        )
    }

    private func essentialSection(_ data: DetailScreenData) -> some View {
        let summaries = data.temperatureGraphSummaries ?? []
        let safeIdx = min(max(selectedDayIndex, 0), max(summaries.count - 1, 0))

        return VStack(spacing: 16) {
            if let tGraphs = data.temperatureGraphs, let graph = tGraphs.graphs[safeItem: safeIdx] {
                let pts = graph.points.map { p in
                    LineGraphCanvas.Point(
                        id: 0,
                        date: p.time.value,
                        primaryValue: p.temperature.value,
                        secondaryValue: nil,
                        time: p.time,
                        iconKind: p.condition.iconKind,
                        label: WeatherFormatter.temperatureString(p.temperature)
                    )
                }
                EnumeratedPointsWrapper(points: pts) { indexed in
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Temperature")
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(theme.primaryText)
                        LineGraphCanvas(
                            points: indexed,
                            minValue: tGraphs.min.convert(to: .degreesCelsius).value,
                            maxValue: tGraphs.max.convert(to: .degreesCelsius).value,
                            timeZone: data.timeZone,
                            theme: theme,
                            primaryColor: { celsius in
                                theme.appColors.temperatureColor(for: Temperature(celsius, unit: .degreesCelsius)).swiftUIColor
                            },
                            showGutterIcons: false,
                            yAxisFormatter: { String(format: "%.0f°", $0) }
                        )
                        .accessibilityIdentifier("graph_temperature")
                    }
                    .buraCard(theme: theme)
                }
            }

            if let popGraphs = data.popGraphs, let popGraph = popGraphs.graphs[safeItem: safeIdx] {
                let popPts = popGraph.points.enumerated().map { idx, p in
                    LineGraphCanvas.Point(
                        id: idx,
                        date: p.time,
                        primaryValue: Double(p.pop.value),
                        secondaryValue: nil,
                        time: GraphTime(hour: p.time, zone: p.zone, now: data.now),
                        iconKind: p.condition.iconKind,
                        label: "\(p.pop.value)%"
                    )
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Chance of Precipitation")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(theme.primaryText)
                    LineGraphCanvas(
                        points: popPts,
                        minValue: 0,
                        maxValue: 100,
                        timeZone: data.timeZone,
                        theme: theme,
                        primaryColor: { _ in theme.appColors.popColor.swiftUIColor },
                        showGutterIcons: false,
                        yAxisFormatter: { String(format: "%.0f%%", $0) }
                    )
                    .accessibilityIdentifier("graph_pop")
                }
                .buraCard(theme: theme)
            }

            if let precipGraphs = data.precipitationGraphs, let precipGraph = precipGraphs.graphs[safeItem: safeIdx] {
                let bars = precipGraph.points.enumerated().map { idx, p in
                    PrecipitationBarCanvas.BarPoint(
                        id: idx,
                        date: p.time,
                        rainMM: p.precip.rain.convert(to: .millimeters).value,
                        showersMM: p.precip.showers.convert(to: .millimeters).value,
                        snowLiquidMM: p.precip.snow.liquidMillimeters,
                        popPercent: data.popGraphs?.graphs[safeItem: safeIdx]?.points[safeItem: idx]?.pop.value ?? 0,
                        time: GraphTime(hour: p.time, zone: p.zone, now: data.now)
                    )
                }
                let maxMM = precipGraphs.max.convert(to: .millimeters).value
                VStack(alignment: .leading, spacing: 8) {
                    Text("Precipitation Totals")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(theme.primaryText)
                    PrecipitationBarCanvas(points: bars, maxMM: maxMM, timeZone: data.timeZone, theme: theme)
                        .accessibilityIdentifier("graph_precipitation")
                    HStack(spacing: 12) {
                        Label("Rain", systemImage: "circle.fill")
                            .foregroundColor(theme.appColors.rainColor.swiftUIColor)
                        Label("Showers", systemImage: "circle.fill")
                            .foregroundColor(theme.appColors.showersColor.swiftUIColor)
                        Label("Snow", systemImage: "circle.fill")
                            .foregroundColor(theme.appColors.snowColor.swiftUIColor)
                        Label("PoP", systemImage: "circle.fill")
                            .foregroundColor(theme.appColors.popColor.swiftUIColor)
                    }
                    .font(.caption2.weight(.semibold))
                }
                .buraCard(theme: theme)
            }
        }
    }

    private func detailedGraphLinks(_ data: DetailScreenData) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Dedicated Parameter Graphs")
                .font(.subheadline.weight(.bold))
                .foregroundColor(theme.primaryText)

            detailRow(icon: "thermometer.medium", title: "Feels Like vs Actual", subtitle: WeatherFormatter.feelsLikeComparisonString(data.feelsLikeSummary?.vsActual ?? .similar), destination: .feelsLike)
            detailRow(icon: "cloud.rain", title: "Precipitation", subtitle: "24h summary and daily precipitation breakdown", destination: .precipitation)
            detailRow(icon: "sun.max", title: "UV Index", subtitle: "WHO risk scale and sun protection windows", destination: .uvIndex)
            detailRow(icon: "wind", title: "Wind & Gusts", subtitle: "Speed, gusts, compass direction and Beaufort scale", destination: .wind)
            detailRow(icon: "gauge", title: "Atmospheric Pressure", subtitle: "Trend, daily average and multi-day graph", destination: .pressure)
            detailRow(icon: "drop", title: "Humidity & Dew Point", subtitle: "Relative humidity and dew point curve", destination: .humidity)
            detailRow(icon: "eye", title: "Visibility", subtitle: "12-day visibility graph and Met Office scale", destination: .visibility)
            detailRow(icon: "sunrise", title: "Sun Arc & Daylight", subtitle: "Interactive solar arc, sunrise, sunset, solar noon", destination: .sun)
        }
        .buraCard(theme: theme)
    }

    private func detailRow(icon: String, title: String, subtitle: String, destination: DetailDestination) -> some View {
        NavigationLink(value: destination) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.body.weight(.semibold))
                    .foregroundColor(theme.accent)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(theme.primaryText)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(theme.secondaryText)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(theme.secondaryText)
            }
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("link_\(destination.accessibilityID)")
    }
}

private struct EnumeratedPointsWrapper<Content: View>: View {
    let points: [LineGraphCanvas.Point]
    let content: ([LineGraphCanvas.Point]) -> Content

    var body: some View {
        content(points.enumerated().map { idx, p in
            LineGraphCanvas.Point(
                id: idx,
                date: p.date,
                primaryValue: p.primaryValue,
                secondaryValue: p.secondaryValue,
                time: p.time,
                iconKind: p.iconKind,
                label: p.label
            )
        })
    }
}

private extension Array {
    subscript(safeItem index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

public extension DetailDestination {
    var accessibilityID: String {
        switch self {
        case .hourly: return "hourly"
        case .temperature: return "temperature"
        case .feelsLike: return "feels_like"
        case .precipitation: return "precipitation"
        case .uvIndex: return "uv"
        case .wind: return "wind"
        case .pressure: return "pressure"
        case .humidity: return "humidity"
        case .visibility: return "visibility"
        case .sun: return "sun"
        }
    }
}
