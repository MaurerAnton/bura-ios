// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import BuraCore

// MARK: - Temperature / Generic Line Graph Canvas

public struct LineGraphCanvas: View {
    public struct Point: Identifiable {
        public let id: Int
        public let date: Date
        public let primaryValue: Double
        public let secondaryValue: Double?
        public let time: GraphTime?
        public let iconKind: WeatherIconKind?
        public let label: String
    }

    public let points: [Point]
    public let minValue: Double
    public let maxValue: Double
    public let timeZone: TimeZone
    public let theme: BuraThemeContext
    public let primaryColor: (Double) -> Color
    public let secondaryLineColor: Color?
    public let showGutterIcons: Bool
    public let showPastOverlay: Bool
    public let yAxisFormatter: (Double) -> String
    public let accentOverlayLabel: String?
    public let accentOverlayValue: Double?

    @State private var selectedIndex: Int? = nil

    public init(
        points: [Point],
        minValue: Double,
        maxValue: Double,
        timeZone: TimeZone,
        theme: BuraThemeContext,
        primaryColor: @escaping (Double) -> Color,
        secondaryLineColor: Color? = nil,
        showGutterIcons: Bool = false,
        showPastOverlay: Bool = true,
        yAxisFormatter: @escaping (Double) -> String = { String(format: "%.0f", $0) },
        accentOverlayLabel: String? = nil,
        accentOverlayValue: Double? = nil
    ) {
        self.points = points
        self.minValue = minValue
        self.maxValue = maxValue
        self.timeZone = timeZone
        self.theme = theme
        self.primaryColor = primaryColor
        self.secondaryLineColor = secondaryLineColor
        self.showGutterIcons = showGutterIcons
        self.showPastOverlay = showPastOverlay
        self.yAxisFormatter = yAxisFormatter
        self.accentOverlayLabel = accentOverlayLabel
        self.accentOverlayValue = accentOverlayValue
    }

    public var body: some View {
        let activeIndex = selectedIndex ?? defaultHighlightIndex()
        VStack(alignment: .leading, spacing: 6) {
            if let idx = activeIndex, idx < points.count {
                let p = points[idx]
                HStack(spacing: 8) {
                    Circle()
                        .fill(primaryColor(p.primaryValue))
                        .frame(width: 10, height: 10)
                    Text(WeatherFormatter.formatHour(p.date, in: timeZone, is24Hour: true))
                        .font(.caption.weight(.semibold))
                        .foregroundColor(theme.secondaryText)
                    Text(p.label)
                        .font(.caption.weight(.bold))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    if let secondary = p.secondaryValue {
                        Text(String(format: "%@ (secondary %@)", yAxisFormatter(p.primaryValue), yAxisFormatter(secondary)))
                            .font(.caption2)
                            .foregroundColor(theme.secondaryText)
                    }
                }
                .accessibilityIdentifier("graph.readout")
            }

            GeometryReader { geo in
                let width = geo.size.width
                let height = geo.size.height
                let leftGutter: CGFloat = showGutterIcons ? 38 : 44
                let bottomGutter: CGFloat = 24
                let topGutter: CGFloat = 18
                let rightGutter: CGFloat = 10
                let plotRect = CGRect(
                    x: leftGutter,
                    y: topGutter,
                    width: max(width - leftGutter - rightGutter, 10),
                    height: max(height - topGutter - bottomGutter, 10)
                )
                let scale = NiceScale(min: minValue, max: maxValue, maxTicks: 4)
                let yMin = scale.niceMin
                let yMax = max(scale.niceMax, yMin + 1.0)

                Canvas { context, _ in
                    let yFor: (Double) -> CGFloat = { value in
                        let norm = (value - yMin) / (yMax - yMin)
                        return plotRect.maxY - CGFloat(norm) * plotRect.height
                    }
                    let xFor: (Int) -> CGFloat = { idx in
                        guard points.count > 1 else { return plotRect.midX }
                        return plotRect.minX + CGFloat(idx) / CGFloat(points.count - 1) * plotRect.width
                    }

                    // Horizontal gridlines & Y labels
                    for step in scale.niceSteps where step >= yMin - 0.01 && step <= yMax + 0.01 {
                        let y = yFor(step)
                        var line = Path()
                        line.move(to: CGPoint(x: plotRect.minX, y: y))
                        line.addLine(to: CGPoint(x: plotRect.maxX, y: y))
                        context.stroke(
                            line,
                            with: .color(theme.divider),
                            style: StrokeStyle(lineWidth: 0.8, dash: [4, 3])
                        )
                        context.draw(
                            Text(yAxisFormatter(step))
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(theme.secondaryText),
                            at: CGPoint(x: leftGutter - 6, y: y),
                            anchor: .trailing
                        )
                    }

                    // Past overlay
                    if showPastOverlay, let firstPresent = points.firstIndex(where: { ($0.time?.meta ?? .future) != .past }) {
                        let xCut = xFor(firstPresent)
                        let pastRect = CGRect(x: plotRect.minX, y: plotRect.minY, width: max(xCut - plotRect.minX, 0), height: plotRect.height)
                        context.fill(Path(pastRect), with: .color(Color.black.opacity(0.12)))
                    }

                    // Optional UV threshold band (value 3.0)
                    if let threshold = accentOverlayValue, let title = accentOverlayLabel, threshold > yMin && threshold < yMax {
                        let ty = yFor(threshold)
                        var tLine = Path()
                        tLine.move(to: CGPoint(x: plotRect.minX, y: ty))
                        tLine.addLine(to: CGPoint(x: plotRect.maxX, y: ty))
                        context.stroke(tLine, with: .color(Color.orange.opacity(0.75)), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                        context.draw(
                            Text(title).font(.system(size: 9, weight: .semibold)).foregroundColor(.orange),
                            at: CGPoint(x: plotRect.maxX - 4, y: ty - 8),
                            anchor: .trailing
                        )
                    }

                    // Secondary curve if any
                    if let secColor = secondaryLineColor, points.contains(where: { $0.secondaryValue != nil }) {
                        var secPath = Path()
                        var started = false
                        for (i, p) in points.enumerated() {
                            guard let sv = p.secondaryValue else { continue }
                            let pt = CGPoint(x: xFor(i), y: yFor(sv))
                            if !started {
                                secPath.move(to: pt)
                                started = true
                            } else {
                                secPath.addLine(to: pt)
                            }
                        }
                        context.stroke(secPath, with: .color(secColor), style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round))
                    }

                    // Primary curve + area fill
                    if points.count >= 2 {
                        var linePath = Path()
                        var fillPath = Path()
                        for (i, p) in points.enumerated() {
                            let pt = CGPoint(x: xFor(i), y: yFor(p.primaryValue))
                            if i == 0 {
                                linePath.move(to: pt)
                                fillPath.move(to: CGPoint(x: pt.x, y: plotRect.maxY))
                                fillPath.addLine(to: pt)
                            } else {
                                linePath.addLine(to: pt)
                                fillPath.addLine(to: pt)
                            }
                        }
                        fillPath.addLine(to: CGPoint(x: xFor(points.count - 1), y: plotRect.maxY))
                        fillPath.closeSubpath()

                        let avgVal = points.reduce(0.0) { $0 + $1.primaryValue } / Double(points.count)
                        context.fill(fillPath, with: .color(primaryColor(avgVal).opacity(0.22)))
                        context.stroke(linePath, with: .color(primaryColor(avgVal)), style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
                    }

                    // Points / line width bars (for temperature, draw short vertical thick segments per upstream design)
                    for (i, p) in points.enumerated() {
                        let px = xFor(i)
                        let py = yFor(p.primaryValue)
                        if showGutterIcons {
                            var segment = Path()
                            segment.move(to: CGPoint(x: px, y: yFor(yMax)))
                            segment.addLine(to: CGPoint(x: px, y: yFor(yMin)))
                            context.stroke(segment, with: .color(primaryColor(p.primaryValue).opacity(0.25)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        } else if i % 3 == 0 {
                            let dot = CGRect(x: px - 2.2, y: py - 2.2, width: 4.4, height: 4.4)
                            context.fill(Path(ellipseIn: dot), with: .color(theme.cardSurface))
                            context.fill(Path(ellipseIn: dot.insetBy(dx: 0.8, dy: 0.8)), with: .color(primaryColor(p.primaryValue)))
                        }
                        if i == activeIndex {
                            let ring = CGRect(x: px - 5.5, y: py - 5.5, width: 11, height: 11)
                            context.fill(Path(ellipseIn: ring), with: .color(theme.cardSurface))
                            context.fill(Path(ellipseIn: ring.insetBy(dx: 1.5, dy: 1.5)), with: .color(theme.primaryText))
                        }
                    }

                    // Time axis labels (every 6 hours)
                    for (i, p) in points.enumerated() where i % 6 == 0 {
                        let label = WeatherFormatter.formatHour(p.date, in: timeZone, is24Hour: true)
                        context.draw(
                            Text(label)
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundColor(theme.secondaryText),
                            at: CGPoint(x: xFor(i), y: plotRect.maxY + 11),
                            anchor: .center
                        )
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard !points.isEmpty else { return }
                            let rel = min(max((value.location.x - plotRect.minX) / plotRect.width, 0), 1)
                            let idx = Int((rel * CGFloat(max(points.count - 1, 1))).rounded())
                            selectedIndex = min(max(idx, 0), points.count - 1)
                        }
                        .onEnded { _ in
                            selectedIndex = nil
                        }
                )
            }
            .frame(height: 165)
        }
    }

    private func defaultHighlightIndex() -> Int? {
        if let nowIdx = points.firstIndex(where: { $0.time?.meta == .present }) {
            return nowIdx
        }
        return nil
    }
}

// MARK: - Precipitation Bar Graph Canvas

public struct PrecipitationBarCanvas: View {
    public struct BarPoint: Identifiable {
        public let id: Int
        public let date: Date
        public let rainMM: Double
        public let showersMM: Double
        public let snowLiquidMM: Double
        public let popPercent: Int
        public let time: GraphTime
    }

    public let points: [BarPoint]
    public let maxMM: Double
    public let timeZone: TimeZone
    public let theme: BuraThemeContext

    public init(points: [BarPoint], maxMM: Double, timeZone: TimeZone, theme: BuraThemeContext) {
        self.points = points
        self.maxMM = max(maxMM, 1.0)
        self.timeZone = timeZone
        self.theme = theme
    }

    public var body: some View {
        let scale = NiceScale(min: 0.0, max: maxMM, maxTicks: 4)
        let yMax = max(scale.niceMax, 1.0)

        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            let leftGutter: CGFloat = 40
            let bottomGutter: CGFloat = 24
            let topGutter: CGFloat = 18
            let plotRect = CGRect(
                x: leftGutter,
                y: topGutter,
                width: max(width - leftGutter - 10, 10),
                height: max(height - topGutter - bottomGutter, 10)
            )

            Canvas { context, _ in
                let yFor: (Double) -> CGFloat = { val in
                    plotRect.maxY - CGFloat(val / yMax) * plotRect.height
                }

                for step in scale.niceSteps where step >= 0 && step <= yMax + 0.01 {
                    let y = yFor(step)
                    var line = Path()
                    line.move(to: CGPoint(x: plotRect.minX, y: y))
                    line.addLine(to: CGPoint(x: plotRect.maxX, y: y))
                    context.stroke(line, with: .color(theme.divider), style: StrokeStyle(lineWidth: 0.8, dash: [4, 3]))
                    context.draw(
                        Text(WeatherFormatter.formatNumber(step, decimals: step.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 1))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(theme.secondaryText),
                        at: CGPoint(x: leftGutter - 6, y: y),
                        anchor: .trailing
                    )
                }

                let barSlot = plotRect.width / CGFloat(max(points.count, 1))
                let barWidth = max(barSlot * 0.68, 3.0)

                for (i, p) in points.enumerated() {
                    let x = plotRect.minX + CGFloat(i) * barSlot + (barSlot - barWidth) / 2.0
                    let baseY = plotRect.maxY
                    var currentTop = baseY

                    let segments: [(Double, Color)] = [
                        (p.rainMM, theme.appColors.rainColor.swiftUIColor),
                        (p.showersMM, theme.appColors.showersColor.swiftUIColor),
                        (p.snowLiquidMM, theme.appColors.snowColor.swiftUIColor)
                    ]
                    for (segVal, color) in segments where segVal > 0 {
                        let segH = max(CGFloat(segVal / yMax) * plotRect.height, 1.5)
                        let rect = CGRect(x: x, y: currentTop - segH, width: barWidth, height: segH)
                        context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(color))
                        currentTop -= segH
                    }

                    // PoP dashed line point
                    let popY = yFor(min(Double(p.popPercent), 100.0) * yMax / 100.0)
                    let popDot = CGRect(x: x + barWidth / 2 - 2, y: popY - 2, width: 4, height: 4)
                    context.fill(Path(ellipseIn: popDot), with: .color(theme.appColors.popColor.swiftUIColor.opacity(0.85)))

                    if i % 6 == 0 {
                        let label = WeatherFormatter.formatHour(p.date, in: timeZone, is24Hour: true)
                        context.draw(
                            Text(label).font(.system(size: 9.5, weight: .medium)).foregroundColor(theme.secondaryText),
                            at: CGPoint(x: x + barWidth / 2, y: plotRect.maxY + 11),
                            anchor: .center
                        )
                    }
                }
            }
        }
        .frame(height: 165)
    }
}

// MARK: - Wind Graph Canvas (Speed + Gust + Direction Arrows)

public struct WindGraphCanvas: View {
    public struct Point: Identifiable {
        public let id: Int
        public let date: Date
        public let speed: Double
        public let gust: Double
        public let directionDegrees: Double
        public let compass: WindDirection.Compass
        public let time: GraphTime
    }

    public let points: [Point]
    public let maxSpeed: Double
    public let unitLabel: String
    public let timeZone: TimeZone
    public let theme: BuraThemeContext

    public init(points: [Point], maxSpeed: Double, unitLabel: String, timeZone: TimeZone, theme: BuraThemeContext) {
        self.points = points
        self.maxSpeed = max(maxSpeed, 1.0)
        self.unitLabel = unitLabel
        self.timeZone = timeZone
        self.theme = theme
    }

    public var body: some View {
        let scale = NiceScale(min: 0, max: maxSpeed, maxTicks: 4)
        let yMax = max(scale.niceMax, 1.0)
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let plotRect = CGRect(x: 40, y: 24, width: max(w - 50, 10), height: max(h - 54, 10))

            Canvas { context, _ in
                let yFor: (Double) -> CGFloat = { plotRect.maxY - CGFloat($0 / yMax) * plotRect.height }
                let xFor: (Int) -> CGFloat = { idx in
                    guard points.count > 1 else { return plotRect.midX }
                    return plotRect.minX + CGFloat(idx) / CGFloat(points.count - 1) * plotRect.width
                }

                for step in scale.niceSteps where step >= 0 && step <= yMax + 0.01 {
                    let y = yFor(step)
                    var line = Path()
                    line.move(to: CGPoint(x: plotRect.minX, y: y))
                    line.addLine(to: CGPoint(x: plotRect.maxX, y: y))
                    context.stroke(line, with: .color(theme.divider), style: StrokeStyle(lineWidth: 0.8, dash: [4, 3]))
                    context.draw(
                        Text(WeatherFormatter.formatNumber(step, decimals: 0))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(theme.secondaryText),
                        at: CGPoint(x: 34, y: y),
                        anchor: .trailing
                    )
                }

                if points.count >= 2 {
                    var speedPath = Path()
                    var gustPath = Path()
                    var fillPath = Path()
                    for (i, p) in points.enumerated() {
                        let sx = xFor(i)
                        let sy = yFor(p.speed)
                        let gy = yFor(p.gust)
                        if i == 0 {
                            speedPath.move(to: CGPoint(x: sx, y: sy))
                            gustPath.move(to: CGPoint(x: sx, y: gy))
                            fillPath.move(to: CGPoint(x: sx, y: plotRect.maxY))
                            fillPath.addLine(to: CGPoint(x: sx, y: sy))
                        } else {
                            speedPath.addLine(to: CGPoint(x: sx, y: sy))
                            gustPath.addLine(to: CGPoint(x: sx, y: gy))
                            fillPath.addLine(to: CGPoint(x: sx, y: sy))
                        }
                    }
                    fillPath.addLine(to: CGPoint(x: xFor(points.count - 1), y: plotRect.maxY))
                    fillPath.closeSubpath()
                    context.fill(fillPath, with: .color(Color.teal.opacity(0.20)))
                    context.stroke(gustPath, with: .color(Color.orange.opacity(0.85)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 3]))
                    context.stroke(speedPath, with: .color(Color.teal), style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
                }

                // Direction arrows above points
                for (i, p) in points.enumerated() where i % 2 == 0 {
                    let cx = xFor(i)
                    let cy: CGFloat = 12
                    // Arrow points in direction wind blows toward; degrees is where wind comes from
                    let rad = CGFloat((p.directionDegrees + 180.0) * .pi / 180.0)
                    let len: CGFloat = 6.5
                    let tip = CGPoint(x: cx + sin(rad) * len, y: cy - cos(rad) * len)
                    let tail = CGPoint(x: cx - sin(rad) * len, y: cy + cos(rad) * len)
                    var arrow = Path()
                    arrow.move(to: tail)
                    arrow.addLine(to: tip)
                    context.stroke(arrow, with: .color(theme.secondaryText), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    context.draw(
                        Text(p.compass.rawValue)
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(theme.secondaryText),
                        at: CGPoint(x: cx, y: cy - 12),
                        anchor: .center
                    )
                }

                for (i, p) in points.enumerated() where i % 6 == 0 {
                    context.draw(
                        Text(WeatherFormatter.formatHour(p.date, in: timeZone, is24Hour: true))
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(theme.secondaryText),
                        at: CGPoint(x: xFor(i), y: plotRect.maxY + 12),
                        anchor: .center
                    )
                }
            }
        }
        .frame(height: 170)
    }
}

// MARK: - Sun Arc Canvas

public struct SunArcCanvas: View {
    public let day: SunArcDay
    public let now: Date
    public let timeZone: TimeZone
    public let theme: BuraThemeContext
    public let is24Hour: Bool

    public init(day: SunArcDay, now: Date, timeZone: TimeZone, theme: BuraThemeContext, is24Hour: Bool) {
        self.day = day
        self.now = now
        self.timeZone = timeZone
        self.theme = theme
        self.is24Hour = is24Hour
    }

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let horizonY = h * 0.78
            let radius = min(w * 0.40, h * 0.62)
            let center = CGPoint(x: w * 0.5, y: horizonY)

            Canvas { context, _ in
                // Horizon line
                var horizon = Path()
                horizon.move(to: CGPoint(x: 16, y: horizonY))
                horizon.addLine(to: CGPoint(x: w - 16, y: horizonY))
                context.stroke(horizon, with: .color(theme.secondaryText.opacity(0.5)), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))

                // Semicircular arc path (from PI to 2*PI, i.e. left to right over top)
                var arc = Path()
                arc.addArc(center: center, radius: radius, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
                context.stroke(arc, with: .color(theme.secondaryText.opacity(0.35)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))

                guard let sunrise = day.sunrise, let sunset = day.sunset, sunset > sunrise else {
                    context.draw(
                        Text("Polar day or night — no sunrise/sunset today.")
                            .font(.caption)
                            .foregroundColor(theme.secondaryText),
                        at: CGPoint(x: w / 2, y: h / 2)
                    )
                    return
                }

                let total = sunset.timeIntervalSince(sunrise)
                let fraction = (now.timeIntervalSince(sunrise)) / total
                let clamped = min(max(fraction, 0.0), 1.0)
                let angleDeg = 180.0 + clamped * 180.0
                let angleRad = CGFloat(angleDeg * .pi / 180.0)
                let isDaylight = now >= sunrise && now <= sunset

                // Daylight progress arc
                if isDaylight {
                    var progressArc = Path()
                    progressArc.addArc(center: center, radius: radius, startAngle: .degrees(180), endAngle: .degrees(angleDeg), clockwise: false)
                    context.stroke(
                        progressArc,
                        with: .color(Color(red: 1.0, green: 0.74, blue: 0.18)),
                        style: StrokeStyle(lineWidth: 4.0, lineCap: .round)
                    )
                }

                // Sunrise and sunset markers
                for (x, isRise) in [(center.x - radius, true), (center.x + radius, false)] {
                    let rect = CGRect(x: x - 5, y: horizonY - 5, width: 10, height: 10)
                    context.fill(Path(ellipseIn: rect), with: .color(isRise ? Color.orange : Color.red.opacity(0.85)))
                }

                // Sun disc along arc
                let sunX = center.x + cos(angleRad) * radius
                let sunY = center.y + sin(angleRad) * radius
                let sunRadius: CGFloat = 11
                if isDaylight {
                    let glow = CGRect(x: sunX - sunRadius * 1.6, y: sunY - sunRadius * 1.6, width: sunRadius * 3.2, height: sunRadius * 3.2)
                    context.fill(Path(ellipseIn: glow), with: .color(Color.yellow.opacity(0.28)))
                    let disc = CGRect(x: sunX - sunRadius, y: sunY - sunRadius, width: sunRadius * 2, height: sunRadius * 2)
                    context.fill(Path(ellipseIn: disc), with: .color(Color(red: 1.0, green: 0.78, blue: 0.18)))
                } else {
                    let disc = CGRect(x: center.x - 6, y: horizonY + 8, width: 12, height: 12)
                    context.fill(Path(ellipseIn: disc), with: .color(Color.blue.opacity(0.45)))
                }

                // Raw sunset/sunrise times
                let riseLabel = WeatherFormatter.formatTime(sunrise, in: timeZone, is24Hour: is24Hour)
                let setLabel = WeatherFormatter.formatTime(sunset, in: timeZone, is24Hour: is24Hour)
                context.draw(
                    Text(riseLabel).font(.system(size: 11, weight: .semibold)).foregroundColor(theme.primaryText),
                    at: CGPoint(x: center.x - radius + 14, y: horizonY + 18),
                    anchor: .center
                )
                context.draw(
                    Text(setLabel).font(.system(size: 11, weight: .semibold)).foregroundColor(theme.primaryText),
                    at: CGPoint(x: center.x + radius - 14, y: horizonY + 18),
                    anchor: .center
                )
                if let noon = day.solarNoon, let duration = day.daylightDuration {
                    let noonText = WeatherFormatter.formatTime(noon, in: timeZone, is24Hour: is24Hour)
                    let hrs = Int(duration / 3600)
                    let mins = Int((duration.truncatingRemainder(dividingBy: 3600)) / 60)
                    context.draw(
                        Text("Solar noon \(noonText) · \(hrs)h \(mins)m daylight")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(theme.secondaryText),
                        at: CGPoint(x: center.x, y: max(14, center.y - radius - 12)),
                        anchor: .center
                    )
                }
            }
        }
        .frame(height: 190)
    }
}
