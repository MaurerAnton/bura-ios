// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import BuraCore

public struct WeatherIconView: View {
    public let kind: WeatherIconKind
    public let size: CGFloat
    public let isDarkTheme: Bool

    public init(kind: WeatherIconKind, size: CGFloat = 32, isDarkTheme: Bool = false) {
        self.kind = kind
        self.size = size
        self.isDarkTheme = isDarkTheme
    }

    public var body: some View {
        Canvas { context, canvasSize in
            let w = canvasSize.width
            let h = canvasSize.height
            let scale = min(w, h) / 100.0

            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: x * scale, y: y * scale)
            }

            func sunDisc(center: CGPoint, radius: CGFloat, withRays: Bool) {
                if withRays {
                    let rayLength = radius * 0.55
                    for i in 0..<8 {
                        let angle = CGFloat(i) * (.pi / 4.0)
                        let inner = CGPoint(
                            x: center.x + cos(angle) * (radius + 5),
                            y: center.y + sin(angle) * (radius + 5)
                        )
                        let outer = CGPoint(
                            x: center.x + cos(angle) * (radius + 5 + rayLength),
                            y: center.y + sin(angle) * (radius + 5 + rayLength)
                        )
                        var rayPath = Path()
                        rayPath.move(to: inner)
                        rayPath.addLine(to: outer)
                        context.stroke(
                            rayPath,
                            with: .color(Color(red: 1.0, green: 0.76, blue: 0.16)),
                            style: StrokeStyle(lineWidth: 4.2, lineCap: .round)
                        )
                    }
                }
                let rect = CGRect(
                    x: center.x - radius,
                    y: center.y - radius,
                    width: radius * 2,
                    height: radius * 2
                )
                context.fill(Path(ellipseIn: rect), with: .color(Color(red: 1.0, green: 0.76, blue: 0.16)))
            }

            func moonCrescent(center: CGPoint, radius: CGFloat) {
                let outer = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                let cutout = Path(ellipseIn: CGRect(
                    x: center.x - radius * 0.55,
                    y: center.y - radius * 1.15,
                    width: radius * 2,
                    height: radius * 2
                ))
                context.fill(outer, with: .color(Color(red: 0.90, green: 0.93, blue: 1.0)))
                context.blendMode = .destinationOut
                context.fill(cutout, with: .color(.black))
                context.blendMode = .normal
                let starRect = CGRect(x: center.x + radius * 0.25, y: center.y - radius * 0.1, width: radius * 0.32, height: radius * 0.32)
                context.fill(Path(ellipseIn: starRect), with: .color(Color(red: 0.98, green: 0.92, blue: 0.62)))
            }

            func cloud(center: CGPoint, width: CGFloat, height: CGFloat, color: Color) {
                let x = center.x - width / 2
                let y = center.y - height / 2
                let path = Path { p in
                    p.addEllipse(in: CGRect(x: x + width * 0.02, y: y + height * 0.42, width: width * 0.42, height: height * 0.54))
                    p.addEllipse(in: CGRect(x: x + width * 0.18, y: y + height * 0.06, width: width * 0.48, height: height * 0.82))
                    p.addEllipse(in: CGRect(x: x + width * 0.45, y: y + height * 0.28, width: width * 0.45, height: height * 0.66))
                    p.addRoundedRect(
                        in: CGRect(x: x + width * 0.12, y: y + height * 0.54, width: width * 0.76, height: height * 0.42),
                        cornerSize: CGSize(width: height * 0.2, height: height * 0.2)
                    )
                }
                context.fill(path, with: .color(color))
            }

            func rainDrops(xRange: ClosedRange<CGFloat>, yTop: CGFloat, yBottom: CGFloat, count: Int, color: Color) {
                let step = (xRange.upperBound - xRange.lowerBound) / CGFloat(max(count - 1, 1))
                for i in 0..<count {
                    let startX = xRange.lowerBound + CGFloat(i) * step
                    var drop = Path()
                    drop.move(to: pt(startX, yTop))
                    drop.addLine(to: pt(startX - 5, yBottom))
                    context.stroke(drop, with: .color(color), style: StrokeStyle(lineWidth: 3.8, lineCap: .round))
                }
            }

            func snowflakes(xRange: ClosedRange<CGFloat>, yRange: ClosedRange<CGFloat>, count: Int, color: Color) {
                let step = (xRange.upperBound - xRange.lowerBound) / CGFloat(max(count - 1, 1))
                for i in 0..<count {
                    let cx = xRange.lowerBound + CGFloat(i) * step
                    let cy = yRange.lowerBound + CGFloat((i % 2)) * (yRange.upperBound - yRange.lowerBound) * 0.45
                    let r: CGFloat = 4.2
                    for j in 0..<3 {
                        let a = CGFloat(j) * (.pi / 3.0)
                        var spoke = Path()
                        spoke.move(to: CGPoint(x: cx - cos(a) * r, y: cy - sin(a) * r))
                        spoke.addLine(to: CGPoint(x: cx + cos(a) * r, y: cy + sin(a) * r))
                        context.stroke(spoke, with: .color(color), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    }
                }
            }

            func lightning(offsetX: CGFloat, color: Color) {
                var bolt = Path()
                bolt.move(to: pt(50 + offsetX, 52))
                bolt.addLine(to: pt(42 + offsetX, 74))
                bolt.addLine(to: pt(52 + offsetX, 74))
                bolt.addLine(to: pt(45 + offsetX, 94))
                bolt.addLine(to: pt(63 + offsetX, 68))
                bolt.addLine(to: pt(53 + offsetX, 68))
                bolt.addLine(to: pt(59 + offsetX, 52))
                bolt.closeSubpath()
                context.fill(bolt, with: .color(color))
            }

            let cloudLight = isDarkTheme ? Color(red: 0.84, green: 0.88, blue: 0.95) : Color(red: 0.92, green: 0.95, blue: 0.99)
            let cloudMid = isDarkTheme ? Color(red: 0.64, green: 0.69, blue: 0.78) : Color(red: 0.76, green: 0.81, blue: 0.88)
            let rainBlue = Color(red: 0.26, green: 0.68, blue: 0.96)
            let snowWhite = Color(red: 0.85, green: 0.95, blue: 1.0)
            let boltGold = Color(red: 1.0, green: 0.80, blue: 0.18)

            switch kind {
            case .clearDay:
                sunDisc(center: pt(50, 50), radius: 20 * scale, withRays: true)
            case .clearNight:
                moonCrescent(center: pt(50, 50), radius: 23 * scale)
            case .partlyCloudyDay:
                sunDisc(center: pt(65, 35), radius: 15 * scale, withRays: true)
                cloud(center: pt(46, 62), width: 62 * scale, height: 44 * scale, color: cloudLight)
            case .partlyCloudyNight:
                moonCrescent(center: pt(64, 35), radius: 18 * scale)
                cloud(center: pt(46, 62), width: 62 * scale, height: 44 * scale, color: cloudMid)
            case .overcast:
                cloud(center: pt(60, 44), width: 50 * scale, height: 36 * scale, color: cloudMid)
                cloud(center: pt(46, 58), width: 64 * scale, height: 46 * scale, color: cloudLight)
            case .fog:
                cloud(center: pt(50, 40), width: 62 * scale, height: 42 * scale, color: cloudMid)
                for i in 0..<3 {
                    let y = 66 + CGFloat(i) * 10
                    var line = Path()
                    line.move(to: pt(18 + CGFloat(i % 2) * 8, y))
                    line.addLine(to: pt(80 - CGFloat(i % 2) * 6, y))
                    context.stroke(line, with: .color(cloudLight.opacity(0.9)), style: StrokeStyle(lineWidth: 4.2, lineCap: .round))
                }
            case .drizzle:
                cloud(center: pt(50, 42), width: 64 * scale, height: 44 * scale, color: cloudLight)
                rainDrops(xRange: 30...66, yTop: 70, yBottom: 86, count: 4, color: rainBlue.opacity(0.85))
            case .rain:
                cloud(center: pt(50, 40), width: 64 * scale, height: 44 * scale, color: cloudLight)
                rainDrops(xRange: 26...72, yTop: 68, yBottom: 90, count: 5, color: rainBlue)
            case .heavyRain:
                cloud(center: pt(50, 38), width: 66 * scale, height: 44 * scale, color: cloudMid)
                rainDrops(xRange: 20...78, yTop: 66, yBottom: 92, count: 7, color: rainBlue)
            case .rainShowersDay:
                sunDisc(center: pt(74, 25), radius: 11 * scale, withRays: true)
                cloud(center: pt(45, 44), width: 56 * scale, height: 38 * scale, color: cloudLight)
                rainDrops(xRange: 28...62, yTop: 68, yBottom: 88, count: 4, color: rainBlue)
            case .rainShowersNight:
                moonCrescent(center: pt(74, 26), radius: 14 * scale)
                cloud(center: pt(45, 44), width: 56 * scale, height: 38 * scale, color: cloudMid)
                rainDrops(xRange: 28...62, yTop: 68, yBottom: 88, count: 4, color: rainBlue)
            case .heavyRainShowersDay:
                sunDisc(center: pt(74, 25), radius: 11 * scale, withRays: true)
                cloud(center: pt(45, 42), width: 60 * scale, height: 40 * scale, color: cloudMid)
                rainDrops(xRange: 22...68, yTop: 68, yBottom: 92, count: 6, color: rainBlue)
            case .heavyRainShowersNight:
                moonCrescent(center: pt(74, 26), radius: 14 * scale)
                cloud(center: pt(45, 42), width: 60 * scale, height: 40 * scale, color: cloudMid)
                rainDrops(xRange: 22...68, yTop: 68, yBottom: 92, count: 6, color: rainBlue)
            case .snow:
                cloud(center: pt(50, 40), width: 64 * scale, height: 44 * scale, color: cloudLight)
                snowflakes(xRange: 28...72, yRange: 70...88, count: 3, color: snowWhite)
            case .thunderstormWithRain:
                cloud(center: pt(50, 38), width: 64 * scale, height: 42 * scale, color: cloudMid)
                rainDrops(xRange: 26...72, yTop: 67, yBottom: 88, count: 4, color: rainBlue)
                lightning(offsetX: 0, color: boltGold)
            case .thunderstormWithHail:
                cloud(center: pt(50, 38), width: 64 * scale, height: 42 * scale, color: cloudMid)
                lightning(offsetX: -6, color: boltGold)
                rainDrops(xRange: 34...68, yTop: 67, yBottom: 88, count: 3, color: snowWhite)
            case .sunrise:
                sunDisc(center: pt(50, 62), radius: 18 * scale, withRays: true)
                var horizon = Path()
                horizon.move(to: pt(14, 62))
                horizon.addLine(to: pt(86, 62))
                context.stroke(horizon, with: .color(Color(red: 0.98, green: 0.62, blue: 0.22)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                var arrow = Path()
                arrow.move(to: pt(50, 44))
                arrow.addLine(to: pt(50, 16))
                arrow.move(to: pt(41, 25))
                arrow.addLine(to: pt(50, 15))
                arrow.addLine(to: pt(59, 25))
                context.stroke(arrow, with: .color(Color(red: 0.98, green: 0.62, blue: 0.22)), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            case .sunset:
                sunDisc(center: pt(50, 62), radius: 18 * scale, withRays: true)
                var horizon = Path()
                horizon.move(to: pt(14, 62))
                horizon.addLine(to: pt(86, 62))
                context.stroke(horizon, with: .color(Color(red: 0.95, green: 0.42, blue: 0.36)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                var arrow = Path()
                arrow.move(to: pt(50, 16))
                arrow.addLine(to: pt(50, 44))
                arrow.move(to: pt(41, 35))
                arrow.addLine(to: pt(50, 45))
                arrow.addLine(to: pt(59, 35))
                context.stroke(arrow, with: .color(Color(red: 0.95, green: 0.42, blue: 0.36)), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
