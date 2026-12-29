// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import BuraCore

public struct WindCompassRoseView: View {
    public let sectors: [WindRoseSector]
    public let unitLabel: String
    public let theme: BuraThemeContext

    public init(sectors: [WindRoseSector], unitLabel: String, theme: BuraThemeContext) {
        self.sectors = sectors
        self.unitLabel = unitLabel
        self.theme = theme
    }

    public var body: some View {
        let maxFreq = max(sectors.map(\.frequencyFraction).max() ?? 0.01, 0.01)

        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let center = CGPoint(x: w / 2, y: h / 2)
            let maxRadius = min(w, h) * 0.40

            Canvas { context, _ in
                // Concentric rings
                for ring in [0.25, 0.5, 0.75, 1.0] {
                    let r = maxRadius * CGFloat(ring)
                    let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                    context.stroke(
                        Path(ellipseIn: rect),
                        with: .color(theme.divider),
                        style: StrokeStyle(lineWidth: 1, dash: ring == 1.0 ? [] : [3, 3])
                    )
                }

                // Compass labels (N, E, S, W + intercardinals)
                let labels: [(String, CGFloat)] = [
                    ("N", 0), ("NE", 45), ("E", 90), ("SE", 135),
                    ("S", 180), ("SW", 225), ("W", 270), ("NW", 315)
                ]
                for (text, deg) in labels {
                    let rad = (deg - 90) * .pi / 180.0
                    let pos = CGPoint(
                        x: center.x + cos(rad) * (maxRadius + 18),
                        y: center.y + sin(rad) * (maxRadius + 18)
                    )
                    context.draw(
                        Text(text)
                            .font(.system(size: 10, weight: deg.truncatingRemainder(dividingBy: 90) == 0 ? .bold : .medium))
                            .foregroundColor(deg == 0 ? .red : theme.secondaryText),
                        at: pos,
                        anchor: .center
                    )
                }

                // 16 directional wedges/bars
                for (idx, sector) in sectors.enumerated() {
                    let deg = Double(idx) * 22.5
                    let rad = CGFloat((deg - 90.0) * .pi / 180.0)
                    let normFreq = min(max(sector.frequencyFraction / maxFreq, 0.0), 1.0)
                    let barLen = max(maxRadius * CGFloat(normFreq), sector.sampleCount > 0 ? 8.0 : 0.0)
                    guard barLen > 0 else { continue }

                    let windColor = theme.appColors.temperatureColor(
                        for: Temperature(12.0 + sector.averageSpeed.metersPerSecond * 1.5, unit: .degreesCelsius)
                    ).swiftUIColor

                    let startC = CGPoint(x: center.x + cos(rad) * 14, y: center.y + sin(rad) * 14)
                    let endC = CGPoint(x: center.x + cos(rad) * (14 + barLen), y: center.y + sin(rad) * (14 + barLen))

                    var bar = Path()
                    bar.move(to: startC)
                    bar.addLine(to: endC)
                    context.stroke(
                        bar,
                        with: .color(windColor),
                        style: StrokeStyle(lineWidth: 7.0, lineCap: .round)
                    )
                }

                // Center hub
                let hub = CGRect(x: center.x - 8, y: center.y - 8, width: 16, height: 16)
                context.fill(Path(ellipseIn: hub), with: .color(theme.cardSurface))
                context.stroke(Path(ellipseIn: hub), with: .color(theme.accent), style: StrokeStyle(lineWidth: 2))
            }
        }
        .frame(height: 210)
        .accessibilityIdentifier("wind_compass_rose")
    }
}
