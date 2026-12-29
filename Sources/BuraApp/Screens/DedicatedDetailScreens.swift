// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import BuraCore

public struct DedicatedDetailScreen: View {
    @ObservedObject var vm: BuraAppViewModel
    let theme: BuraThemeContext
    let is24Hour: Bool
    let destination: DetailDestination

    @State private var selectedDayIndex: Int = 0

    public init(vm: BuraAppViewModel, theme: BuraThemeContext, is24Hour: Bool, destination: DetailDestination) {
        self.vm = vm
        self.theme = theme
        self.is24Hour = is24Hour
        self.destination = destination
    }

    public var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            if let data = vm.detailData {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        switch destination {
                        case .hourly: temperatureDetail(data)
                        case .temperature: temperatureDetail(data)
                        case .feelsLike: feelsLikeDetail(data)
                        case .precipitation: precipitationDetail(data)
                        case .uvIndex: uvIndexDetail(data)
                        case .wind: windDetail(data)
                        case .pressure: pressureDetail(data)
                        case .humidity: humidityDetail(data)
                        case .visibility: visibilityDetail(data)
                        case .sun: sunDetail(data)
                        }
                    }
                    .padding(14)
                }
            } else {
                ProgressView()
            }
        }
        .navigationTitle(screenTitle)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("screen_\(destination.accessibilityID)")
    }

    private var screenTitle: String {
        switch destination {
        case .hourly: return "Hourly & Temperature"
        case .temperature: return "Temperature"
        case .feelsLike: return "Feels Like"
        case .precipitation: return "Precipitation"
        case .uvIndex: return "UV Index"
        case .wind: return "Wind"
        case .pressure: return "Pressure"
        case .humidity: return "Humidity & Dew Point"
        case .visibility: return "Visibility"
        case .sun: return "Sun Arc & Daylight"
        }
    }

    private func daySelector(_ days: [LocalDayKey], _ tz: TimeZone) -> some View {
        DaySelectorBar(days: days, selectedIndex: $selectedDayIndex, timeZone: tz, theme: theme)
    }

    private func safeIndex(_ count: Int) -> Int {
        min(max(selectedDayIndex, 0), max(count - 1, 0))
    }

    // MARK: - Temperature & Hourly Detail

    private func temperatureDetail(_ data: DetailScreenData) -> some View {
        let summaries = data.temperatureGraphSummaries ?? []
        let idx = safeIndex(summaries.count)

        return Group {
            if !summaries.isEmpty {
                daySelector(summaries.map(\.day), data.timeZone)
                let s = summaries[idx]
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        WeatherIconView(kind: s.condition.iconKind, size: 40, isDarkTheme: theme.isDark)
                        VStack(alignment: .leading) {
                            Text(s.condition.localizedDescription)
                                .font(.headline)
                                .foregroundColor(theme.primaryText)
                            Text("High \(WeatherFormatter.temperatureString(s.maxTemp)) · Low \(WeatherFormatter.temperatureString(s.minTemp))")
                                .font(.subheadline)
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                    }
                }
                .buraCard(theme: theme)
            }

            if let tGraphs = data.temperatureGraphs, let graph = tGraphs.graphs[safeItem: idx] {
                let pts = graph.points.enumerated().map { i, p in
                    LineGraphCanvas.Point(
                        id: i,
                        date: p.time.value,
                        primaryValue: p.temperature.value,
                        secondaryValue: nil,
                        time: p.time,
                        iconKind: p.condition.iconKind,
                        label: WeatherFormatter.temperatureString(p.temperature)
                    )
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Temperature by Hour")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(theme.primaryText)
                    LineGraphCanvas(
                        points: pts,
                        minValue: tGraphs.min.convert(to: .degreesCelsius).value,
                        maxValue: tGraphs.max.convert(to: .degreesCelsius).value,
                        timeZone: data.timeZone,
                        theme: theme,
                        primaryColor: { c in
                            theme.appColors.temperatureColor(for: Temperature(c, unit: .degreesCelsius)).swiftUIColor
                        },
                        showGutterIcons: true,
                        yAxisFormatter: { String(format: "%.0f°", $0) }
                    )
                }
                .buraCard(theme: theme)
            }

            if let popGraphs = data.popGraphs, let graph = popGraphs.graphs[safeItem: idx] {
                let pts = graph.points.enumerated().map { i, p in
                    LineGraphCanvas.Point(
                        id: i,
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
                        points: pts,
                        minValue: 0,
                        maxValue: 100,
                        timeZone: data.timeZone,
                        theme: theme,
                        primaryColor: { _ in theme.appColors.popColor.swiftUIColor },
                        yAxisFormatter: { String(format: "%.0f%%", $0) }
                    )
                }
                .buraCard(theme: theme)
            }

            if let precipGraphs = data.precipitationGraphs, let graph = precipGraphs.graphs[safeItem: idx] {
                let bars = graph.points.enumerated().map { i, p in
                    PrecipitationBarCanvas.BarPoint(
                        id: i,
                        date: p.time,
                        rainMM: p.precip.rain.convert(to: .millimeters).value,
                        showersMM: p.precip.showers.convert(to: .millimeters).value,
                        snowLiquidMM: p.precip.snow.liquidMillimeters,
                        popPercent: data.popGraphs?.graphs[safeItem: idx]?.points[safeItem: i]?.pop.value ?? 0,
                        time: GraphTime(hour: p.time, zone: p.zone, now: data.now)
                    )
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Precipitation Totals")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(theme.primaryText)
                    PrecipitationBarCanvas(
                        points: bars,
                        maxMM: precipGraphs.max.convert(to: .millimeters).value,
                        timeZone: data.timeZone,
                        theme: theme
                    )
                }
                .buraCard(theme: theme)
            }
        }
    }

    // MARK: - Feels Like Detail

    private func feelsLikeDetail(_ data: DetailScreenData) -> some View {
        let summaries = data.temperatureGraphSummaries ?? []
        let idx = safeIndex(summaries.count)

        return Group {
            if let f = data.feelsLikeSummary {
                VStack(alignment: .leading, spacing: 8) {
                    Text(WeatherFormatter.feelsLikeString(f.feelsLikeNow))
                        .font(.title2.weight(.bold))
                        .foregroundColor(theme.primaryText)
                    Text(WeatherFormatter.actualString(f.actualNow))
                        .font(.headline)
                        .foregroundColor(theme.accent)
                    Text(WeatherFormatter.feelsLikeComparisonString(f.vsActual))
                        .font(.subheadline)
                        .foregroundColor(theme.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .buraCard(theme: theme)
            }

            if let fg = data.feelsLikeGraphs {
                if !fg.graphs.isEmpty {
                    daySelector(fg.graphs.map(\.day), data.timeZone)
                }
                if let graph = fg.graphs[safeItem: idx] {
                    let pts = graph.points.enumerated().map { i, p in
                        LineGraphCanvas.Point(
                            id: i,
                            date: p.time.value,
                            primaryValue: p.temperature.value,
                            secondaryValue: p.feelsLike.value,
                            time: p.time,
                            iconKind: p.condition.iconKind,
                            label: "Actual \(WeatherFormatter.temperatureString(p.temperature)) · Feels \(WeatherFormatter.temperatureString(p.feelsLike))"
                        )
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Actual vs Feels Like")
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(theme.primaryText)
                        LineGraphCanvas(
                            points: pts,
                            minValue: fg.minTemp.convert(to: .degreesCelsius).value,
                            maxValue: fg.maxTemp.convert(to: .degreesCelsius).value,
                            timeZone: data.timeZone,
                            theme: theme,
                            primaryColor: { c in
                                theme.appColors.temperatureColor(for: Temperature(c, unit: .degreesCelsius)).swiftUIColor
                            },
                            secondaryLineColor: theme.accent,
                            yAxisFormatter: { String(format: "%.0f°", $0) }
                        )
                        HStack(spacing: 16) {
                            Label("Actual", systemImage: "circle.fill").foregroundColor(theme.appColors.temperatureColor(for: Temperature(20, unit: .degreesCelsius)).swiftUIColor)
                            Label("Feels Like", systemImage: "line.diagonal").foregroundColor(theme.accent)
                        }
                        .font(.caption2.weight(.semibold))
                    }
                    .buraCard(theme: theme)
                }
            }
        }
    }

    // MARK: - Precipitation Detail

    private func precipitationDetail(_ data: DetailScreenData) -> some View {
        let totalsCount = data.precipitationTotals?.count ?? 0
        let idx = safeIndex(totalsCount)

        return Group {
            if let p = data.precipSummary {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Summary")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(theme.primaryText)
                    Text("In last \(p.past.inHours)h: \(WeatherFormatter.precipitationString(p.past.total))")
                        .font(.headline)
                        .foregroundColor(theme.primaryText)
                    Text(futureText(p.future))
                        .font(.subheadline)
                        .foregroundColor(theme.accent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .buraCard(theme: theme)
            }

            if let pg = data.precipitationGraphs {
                if !pg.graphs.isEmpty {
                    daySelector(pg.graphs.map(\.day), data.timeZone)
                }
                if let graph = pg.graphs[safeItem: idx] {
                    let bars = graph.points.enumerated().map { i, p in
                        PrecipitationBarCanvas.BarPoint(
                            id: i,
                            date: p.time,
                            rainMM: p.precip.rain.convert(to: .millimeters).value,
                            showersMM: p.precip.showers.convert(to: .millimeters).value,
                            snowLiquidMM: p.precip.snow.liquidMillimeters,
                            popPercent: data.popGraphs?.graphs[safeItem: idx]?.points[safeItem: i]?.pop.value ?? 0,
                            time: GraphTime(hour: p.time, zone: p.zone, now: data.now)
                        )
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Hourly Precipitation")
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(theme.primaryText)
                        PrecipitationBarCanvas(
                            points: bars,
                            maxMM: pg.max.convert(to: .millimeters).value,
                            timeZone: data.timeZone,
                            theme: theme
                        )
                    }
                    .buraCard(theme: theme)
                }
            }

            if let totals = data.precipitationTotals {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Daily Totals")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(theme.primaryText)
                    ForEach(Array(totals.enumerated()), id: \.offset) { _, total in
                        HStack {
                            Text(total.day == localDayKey(for: data.now, in: data.timeZone) ? "Today" : WeatherFormatter.formatWeekday(total.day, in: data.timeZone))
                                .font(.subheadline.weight(.medium))
                                .foregroundColor(theme.primaryText)
                            Spacer()
                            switch total {
                            case .today(_, let past, let future):
                                Text("Past \(WeatherFormatter.precipitationString(past.total)) · Next \(WeatherFormatter.precipitationString(future.total))")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(theme.secondaryText)
                            case .otherDay(_, let value):
                                Text(WeatherFormatter.precipitationString(value))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(theme.accent)
                            }
                        }
                        Divider().background(theme.divider)
                    }
                }
                .buraCard(theme: theme)
            }
        }
    }

    private func futureText(_ future: FuturePrecipitation) -> String {
        switch future {
        case .inHours(let hrs, let total):
            return "Next \(hrs) hours: \(WeatherFormatter.precipitationString(total))"
        case .onDay(let day, let total):
            return "Next expected: \(WeatherFormatter.precipitationString(total)) on \(WeatherFormatter.formatShortDate(day, in: TimeZone(secondsFromGMT: 0)!))"
        case .none(let days):
            return "None expected in next \(days) days."
        }
    }

    // MARK: - UV Index Detail

    private func uvIndexDetail(_ data: DetailScreenData) -> some View {
        let uvGraphs = data.uvGraphs
        let idx = safeIndex(uvGraphs?.graphs.count ?? 0)

        return Group {
            if let u = data.uvSummary {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(u.now.value)")
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .foregroundColor(theme.appColors.uvIndexColor(for: u.now).swiftUIColor)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(WeatherFormatter.uvIndexRiskString(u.now.risk))
                                .font(.title3.weight(.semibold))
                                .foregroundColor(theme.primaryText)
                            Text(WeatherFormatter.uvProtectionString(u.useProtection, is24Hour: is24Hour))
                                .font(.caption)
                                .foregroundColor(theme.secondaryText)
                        }
                    }
                    // WHO scale bar
                    GeometryReader { geo in
                        HStack(spacing: 3) {
                            ForEach(0..<12, id: \.self) { step in
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(theme.appColors.uvIndexColor(for: step).swiftUIColor.opacity(step <= u.now.value ? 1.0 : 0.25))
                                    .frame(height: 10)
                            }
                        }
                        .frame(width: geo.size.width * min(1.0, max(0.15, Double(u.now.value + 1) / 12.0)), alignment: .leading)
                    }
                    .frame(height: 12)
                    HStack {
                        Text("Low (0-2)").font(.caption2).foregroundColor(theme.secondaryText)
                        Spacer()
                        Text("Moderate (3-5)").font(.caption2).foregroundColor(theme.secondaryText)
                        Spacer()
                        Text("High (6-7)").font(.caption2).foregroundColor(theme.secondaryText)
                        Spacer()
                        Text("Very High (8-10)").font(.caption2).foregroundColor(theme.secondaryText)
                        Spacer()
                        Text("Extreme (11+)").font(.caption2).foregroundColor(theme.secondaryText)
                    }
                }
                .buraCard(theme: theme)
            }

            if let ug = uvGraphs {
                if !ug.graphs.isEmpty {
                    daySelector(ug.graphs.map(\.day), data.timeZone)
                }
                if let graph = ug.graphs[safeItem: idx] {
                    let pts = graph.points.enumerated().map { i, p in
                        LineGraphCanvas.Point(
                            id: i,
                            date: p.time.value,
                            primaryValue: p.uvIndex.preciseValue,
                            secondaryValue: nil,
                            time: p.time,
                            iconKind: nil,
                            label: "UV \(p.uvIndex.value) (\(WeatherFormatter.uvIndexRiskString(p.uvIndex.risk)))"
                        )
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("UV Index Curve")
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(theme.primaryText)
                        LineGraphCanvas(
                            points: pts,
                            minValue: 0,
                            maxValue: max(12.0, Double(ug.maxUv.value)),
                            timeZone: data.timeZone,
                            theme: theme,
                            primaryColor: { uv in theme.appColors.uvIndexColor(for: uv).swiftUIColor },
                            yAxisFormatter: { String(format: "%.0f", $0) },
                            accentOverlayLabel: "Protection threshold (3)",
                            accentOverlayValue: 3.0
                        )
                    }
                    .buraCard(theme: theme)
                }
            }
        }
    }

    // MARK: - Wind Detail

    private func windDetail(_ data: DetailScreenData) -> some View {
        let wg = data.windGraphs
        let idx = safeIndex(wg?.graphs.count ?? 0)

        return Group {
            if let w = data.windSummary {
                let hazard = classifyWindHazard(w)
                HStack(spacing: 16) {
                    Image(systemName: "location.north.fill")
                        .font(.system(size: 32))
                        .foregroundColor(theme.accent)
                        .rotationEffect(.degrees(w.windNow.from.degrees))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(WeatherFormatter.windSpeedString(w.windNow.speed)) \(w.windNow.from.compass.rawValue)")
                            .font(.title3.weight(.bold))
                            .foregroundColor(theme.primaryText)
                        Text("\(WeatherFormatter.beaufortString(w.windNow.speed.beaufort)) (Bft \(w.windNow.speed.beaufort)) · \(hazard.title)")
                            .font(.subheadline)
                            .foregroundColor(theme.secondaryText)
                        Text("Gusts \(WeatherFormatter.windSpeedString(w.gustNow))")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(theme.accent)
                    }
                    Spacer()
                }
                .buraCard(theme: theme)
            }

            if let wg {
                if !wg.graphs.isEmpty {
                    daySelector(wg.graphs.map(\.day), data.timeZone)
                }
                if let graph = wg.graphs[safeItem: idx] {
                    let pts = graph.points.enumerated().map { i, p in
                        WindGraphCanvas.Point(
                            id: i,
                            date: p.time.value,
                            speed: p.wind.speed.value,
                            gust: p.gust.value,
                            directionDegrees: p.wind.from.degrees,
                            compass: p.wind.from.compass,
                            time: p.time
                        )
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Wind Speed, Gusts & Direction")
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(theme.primaryText)
                        WindGraphCanvas(
                            points: pts,
                            maxSpeed: wg.maxSpeed.value,
                            unitLabel: WeatherFormatter.windSpeedUnitString(wg.maxSpeed.unit),
                            timeZone: data.timeZone,
                            theme: theme
                        )
                        HStack(spacing: 16) {
                            Label("Wind", systemImage: "circle.fill").foregroundColor(.teal)
                            Label("Gusts", systemImage: "circle.fill").foregroundColor(.orange)
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(theme.secondaryText)
                    }
                    .buraCard(theme: theme)
                }
            }

            if let rosePeriod = data.forecast.wind.periodFrom(hourInclusive: data.now, take: 72) {
                let sectors = computeWindRose(period: rosePeriod)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Wind Rose Distribution")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(theme.primaryText)
                    WindCompassRoseView(
                        sectors: sectors,
                        unitLabel: WeatherFormatter.windSpeedUnitString(rosePeriod.first.wind.speed.unit),
                        theme: theme
                    )
                    if let dominant = dominantWindSector(period: rosePeriod) {
                        Text("Prevailing wind: \(dominant.compass.rawValue) (\(dominant.sampleCount)h, avg \(WeatherFormatter.windSpeedString(dominant.averageSpeed)))")
                            .font(.caption)
                            .foregroundColor(theme.secondaryText)
                    }
                }
                .buraCard(theme: theme)
            }
        }
    }

    // MARK: - Pressure Detail

    private func pressureDetail(_ data: DetailScreenData) -> some View {
        let pg = data.pressureGraphs
        let idx = safeIndex(pg?.graphs.count ?? 0)

        return Group {
            if let p = data.pressureSummary {
                let outlook = classifyPressureOutlook(current: p.now, trend: p.trend)
                VStack(alignment: .leading, spacing: 6) {
                    Text(WeatherFormatter.pressureString(p.now))
                        .font(.title2.weight(.bold))
                        .foregroundColor(theme.primaryText)
                    Text("\(WeatherFormatter.pressureTrendString(p.trend)) · Average: \(WeatherFormatter.pressureString(p.average))")
                        .font(.subheadline)
                        .foregroundColor(theme.accent)
                    Text(outlook.headline + ". " + outlook.summary)
                        .font(.caption)
                        .foregroundColor(theme.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .buraCard(theme: theme)
            }

            if let pg {
                if !pg.graphs.isEmpty {
                    daySelector(pg.graphs.map(\.day), data.timeZone)
                }
                if let graph = pg.graphs[safeItem: idx] {
                    let pts = graph.points.enumerated().map { i, p in
                        LineGraphCanvas.Point(
                            id: i,
                            date: p.time.value,
                            primaryValue: p.pressure.value,
                            secondaryValue: nil,
                            time: p.time,
                            iconKind: nil,
                            label: WeatherFormatter.pressureString(p.pressure)
                        )
                    }
                    let minVal = pg.minPressure.value
                    let maxVal = pg.maxPressure.value
                    let pad = max((maxVal - minVal) * 0.15, 4.0)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Pressure Trend")
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(theme.primaryText)
                        LineGraphCanvas(
                            points: pts,
                            minValue: minVal - pad,
                            maxValue: maxVal + pad,
                            timeZone: data.timeZone,
                            theme: theme,
                            primaryColor: { _ in Color.purple },
                            yAxisFormatter: { String(format: "%.0f", $0) }
                        )
                    }
                    .buraCard(theme: theme)
                }
            }
        }
    }

    // MARK: - Humidity & Dew Point Detail

    private func humidityDetail(_ data: DetailScreenData) -> some View {
        let hg = data.humidityGraphs
        let idx = safeIndex(hg?.graphs.count ?? 0)

        return Group {
            if let h = data.humiditySummary {
                let comfort = classifyDewPointComfort(h.dewPointNow)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(WeatherFormatter.humidityString(h.humidityNow))
                            .font(.title2.weight(.bold))
                            .foregroundColor(theme.primaryText)
                        Spacer()
                        Text(comfort.title)
                            .font(.caption.weight(.bold))
                            .foregroundColor(theme.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(theme.cardSecondary))
                    }
                    Text(WeatherFormatter.dewPointString(h.dewPointNow))
                        .font(.subheadline)
                        .foregroundColor(theme.accent)
                    Text(comfort.detail)
                        .font(.caption)
                        .foregroundColor(theme.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .buraCard(theme: theme)
            }

            if let hg {
                if !hg.graphs.isEmpty {
                    daySelector(hg.graphs.map(\.day), data.timeZone)
                }
                if let graph = hg.graphs[safeItem: idx] {
                    let pts = graph.points.enumerated().map { i, p in
                        LineGraphCanvas.Point(
                            id: i,
                            date: p.time.value,
                            primaryValue: p.humidity.value,
                            secondaryValue: nil,
                            time: p.time,
                            iconKind: nil,
                            label: WeatherFormatter.humidityString(p.humidity)
                        )
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Relative Humidity (%)")
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(theme.primaryText)
                        LineGraphCanvas(
                            points: pts,
                            minValue: 0,
                            maxValue: 100,
                            timeZone: data.timeZone,
                            theme: theme,
                            primaryColor: { _ in theme.appColors.precipitationColor.swiftUIColor },
                            yAxisFormatter: { String(format: "%.0f%%", $0) }
                        )
                    }
                    .buraCard(theme: theme)
                }
            }
        }
    }

    // MARK: - Visibility Detail

    private func visibilityDetail(_ data: DetailScreenData) -> some View {
        let vg = data.visibilityGraphs
        let idx = safeIndex(vg?.graphs.count ?? 0)

        return Group {
            if let v = data.visibilitySummary {
                VStack(alignment: .leading, spacing: 6) {
                    Text(WeatherFormatter.visibilityString(v.now))
                        .font(.title2.weight(.bold))
                        .foregroundColor(theme.primaryText)
                    Text(WeatherFormatter.visibilityDescriptionString(v.now.descriptionText))
                        .font(.subheadline)
                        .foregroundColor(theme.accent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .buraCard(theme: theme)
            }

            if let vg {
                if !vg.graphs.isEmpty {
                    daySelector(vg.graphs.map(\.day), data.timeZone)
                }
                if let graph = vg.graphs[safeItem: idx] {
                    let pts = graph.points.enumerated().map { i, p in
                        LineGraphCanvas.Point(
                            id: i,
                            date: p.time.value,
                            primaryValue: p.visibility.value,
                            secondaryValue: nil,
                            time: p.time,
                            iconKind: nil,
                            label: WeatherFormatter.visibilityString(p.visibility)
                        )
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Visibility Trend")
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(theme.primaryText)
                        LineGraphCanvas(
                            points: pts,
                            minValue: 0,
                            maxValue: vg.maxVisibility.value * 1.1,
                            timeZone: data.timeZone,
                            theme: theme,
                            primaryColor: { _ in Color.cyan },
                            yAxisFormatter: { String(format: "%.0f", $0) }
                        )
                    }
                    .buraCard(theme: theme)
                }
            }
        }
    }

    // MARK: - Sun Arc Detail

    private func sunDetail(_ data: DetailScreenData) -> some View {
        let days = data.sunArcDays
        let idx = safeIndex(days.count)
        let moon = AstronomyCalculator.moonInfo(at: data.now)
        let solar = AstronomyCalculator.solarPosition(
            at: data.now,
            latitude: data.place.latitude,
            longitude: data.place.longitude
        )
        let daylightDelta = computeDaylightDelta(days: days)

        return Group {
            if !days.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Solar Daylight Arc")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(theme.primaryText)
                    SunArcCanvas(
                        day: days[idx],
                        now: data.now,
                        timeZone: data.timeZone,
                        theme: theme,
                        is24Hour: is24Hour
                    )
                    if let delta = daylightDelta {
                        Text(delta.trendDescription)
                            .font(.caption.weight(.medium))
                            .foregroundColor(theme.secondaryText)
                    }
                }
                .buraCard(theme: theme)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Sun & Moon Now")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(theme.primaryText)
                HStack {
                    Label(solar.twilightState.label, systemImage: solar.isAboveHorizon ? "sun.max.fill" : "moon.stars.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(theme.accent)
                    Spacer()
                    Text(String(format: "Elevation %.1f° · Azimuth %.1f°", solar.elevationDegrees, solar.azimuthDegrees))
                        .font(.caption)
                        .foregroundColor(theme.secondaryText)
                }
                Divider().background(theme.divider)
                HStack {
                    Label(moon.phase.displayName, systemImage: moon.phase.symbolName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    Text(String(format: "%.0f%% illuminated · %.1f days old", moon.illuminationFraction * 100.0, moon.ageDays))
                        .font(.caption)
                        .foregroundColor(theme.secondaryText)
                }
            }
            .buraCard(theme: theme)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Upcoming Days")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(theme.primaryText)
                    ForEach(Array(days.enumerated()), id: \.offset) { offset, arcDay in
                        HStack {
                            Text(offset == 0 ? "Today" : WeatherFormatter.formatWeekday(arcDay.day, in: data.timeZone))
                                .font(.subheadline.weight(.medium))
                                .foregroundColor(theme.primaryText)
                            Spacer()
                            if let rise = arcDay.sunrise, let set = arcDay.sunset {
                                Text("\(WeatherFormatter.formatTime(rise, in: data.timeZone, is24Hour: is24Hour)) – \(WeatherFormatter.formatTime(set, in: data.timeZone, is24Hour: is24Hour))")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(theme.secondaryText)
                                if let dur = arcDay.daylightDuration {
                                    let hrs = Int(dur / 3600)
                                    let mins = Int((dur.truncatingRemainder(dividingBy: 3600)) / 60)
                                    Text("\(hrs)h \(mins)m")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundColor(theme.accent)
                                        .frame(width: 54, alignment: .trailing)
                                }
                            } else {
                                Text("No sunrise / sunset")
                                    .font(.caption)
                                    .foregroundColor(theme.secondaryText)
                            }
                        }
                        Divider().background(theme.divider)
                    }
                }
                .buraCard(theme: theme)
            }
        }
    }
}

private extension Array {
    subscript(safeItem index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
