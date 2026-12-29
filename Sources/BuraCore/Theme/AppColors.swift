// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import SwiftUI

public struct RGBColor: Equatable, Hashable, Sendable {
    public let r: Double
    public let g: Double
    public let b: Double
    public let a: Double

    public init(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1.0) {
        self.r = r / 255.0
        self.g = g / 255.0
        self.b = b / 255.0
        self.a = a
    }

    public init(hex: UInt32, alpha: Double = 1.0) {
        self.r = Double((hex >> 16) & 0xFF) / 255.0
        self.g = Double((hex >> 8) & 0xFF) / 255.0
        self.b = Double(hex & 0xFF) / 255.0
        self.a = alpha
    }

    public var swiftUIColor: Color {
        Color(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

public struct AppColors: Equatable, Sendable {
    public let temperatureColors: [RGBColor]
    public let uvIndexColors: [RGBColor]
    public let popColor: RGBColor
    public let rainColor: RGBColor
    public let showersColor: RGBColor
    public let snowColor: RGBColor
    public let precipitationColor: RGBColor

    public init(
        temperatureColors: [RGBColor],
        uvIndexColors: [RGBColor],
        popColor: RGBColor,
        rainColor: RGBColor,
        showersColor: RGBColor,
        snowColor: RGBColor,
        precipitationColor: RGBColor
    ) {
        self.temperatureColors = temperatureColors
        self.uvIndexColors = uvIndexColors
        self.popColor = popColor
        self.rainColor = rainColor
        self.showersColor = showersColor
        self.snowColor = snowColor
        self.precipitationColor = precipitationColor
    }

    public static let forDarkTheme = AppColors(
        temperatureColors: darkTemperatureColors,
        uvIndexColors: darkUvIndexColors,
        popColor: RGBColor(hex: 0x64B5F6),
        rainColor: RGBColor(hex: 0x64B5F6),
        showersColor: RGBColor(hex: 0x4DB6AC),
        snowColor: RGBColor(hex: 0xE0E0E0),
        precipitationColor: RGBColor(hex: 0x9575CD)
    )

    public static let forLightTheme = AppColors(
        temperatureColors: darkTemperatureColors,
        uvIndexColors: darkUvIndexColors,
        popColor: RGBColor(hex: 0x2196F3),
        rainColor: RGBColor(hex: 0x2196F3),
        showersColor: RGBColor(hex: 0x009688),
        snowColor: RGBColor(hex: 0x9E9E9E),
        precipitationColor: RGBColor(hex: 0x3F51B5)
    )

    public static func forScheme(_ scheme: ThemeMode) -> AppColors {
        switch scheme {
        case .light: return .forLightTheme
        case .dark: return .forDarkTheme
        case .followSystem: return .forDarkTheme
        }
    }

    public func temperatureColors(from: Temperature, to: Temperature) -> [RGBColor] {
        let fromCelsius = from.convert(to: .degreesCelsius).value
        let toCelsius = to.convert(to: .degreesCelsius).value
        let start = indexOfNearestColor(celsius: fromCelsius)
        let end = indexOfNearestColor(celsius: toCelsius)
        if end <= start {
            let idx = min(max(start, 0), temperatureColors.count - 1)
            return [temperatureColors[idx]]
        }
        return Array(temperatureColors[start..<min(end, temperatureColors.count)])
    }

    public func temperatureColor(for temperature: Temperature) -> RGBColor {
        let celsius = temperature.convert(to: .degreesCelsius).value
        return temperatureColors[indexOfNearestColor(celsius: celsius)]
    }

    public func uvIndexColor(for index: Int) -> RGBColor {
        let clamped = min(max(index, 0), uvIndexColors.count - 1)
        return uvIndexColors[clamped]
    }

    public func uvIndexColor(for value: UvIndex) -> RGBColor {
        uvIndexColor(for: value.value)
    }

    public func uvIndexColor(for uv: Double, maxScale: Double = 12.0) -> RGBColor {
        let norm = min(max(uv / max(maxScale, 1.0), 0.0), 1.0)
        let idx = Int((norm * Double(uvIndexColors.count - 1)).rounded())
        return uvIndexColor(for: idx)
    }

    private func indexOfNearestColor(celsius: Double) -> Int {
        40 + Int(min(max(celsius.rounded(), -40.0), 55.0))
    }
}

private let darkUvIndexColors: [RGBColor] = [
    RGBColor(hex: 0x4FC253),
    RGBColor(hex: 0x82C93D),
    RGBColor(hex: 0xC6CC31),
    RGBColor(hex: 0xFBC42F),
    RGBColor(hex: 0xFAAC30),
    RGBColor(hex: 0xF89334),
    RGBColor(hex: 0xF6783C),
    RGBColor(hex: 0xF55B47),
    RGBColor(hex: 0xF44153),
    RGBColor(hex: 0xEA3979),
    RGBColor(hex: 0xDB3CAD),
    RGBColor(hex: 0xC641DD),
]

// Exact 96-stop temperature gradient reversed to match AppColors.kt
private let darkTemperatureColorsRaw: [RGBColor] = [
    RGBColor(109, 22, 12), RGBColor(108, 21, 11), RGBColor(109, 23, 10), RGBColor(109, 22, 13),
    RGBColor(109, 22, 13), RGBColor(112, 22, 11), RGBColor(142, 34, 22), RGBColor(157, 44, 30),
    RGBColor(181, 58, 43), RGBColor(202, 65, 49), RGBColor(230, 77, 59), RGBColor(233, 81, 58),
    RGBColor(236, 86, 59), RGBColor(236, 94, 56), RGBColor(236, 99, 55), RGBColor(237, 102, 54),
    RGBColor(238, 108, 56), RGBColor(235, 121, 51), RGBColor(240, 130, 55), RGBColor(240, 138, 56),
    RGBColor(237, 147, 51), RGBColor(239, 156, 54), RGBColor(241, 164, 58), RGBColor(242, 179, 63),
    RGBColor(245, 187, 64), RGBColor(245, 194, 67), RGBColor(248, 201, 69), RGBColor(244, 208, 70),
    RGBColor(243, 207, 71), RGBColor(240, 206, 73), RGBColor(236, 206, 72), RGBColor(235, 207, 72),
    RGBColor(230, 206, 74), RGBColor(225, 206, 78), RGBColor(215, 206, 85), RGBColor(208, 205, 90),
    RGBColor(202, 206, 96), RGBColor(192, 206, 108), RGBColor(187, 206, 114), RGBColor(182, 207, 123),
    RGBColor(172, 208, 136), RGBColor(167, 208, 142), RGBColor(160, 207, 152), RGBColor(156, 208, 159),
    RGBColor(148, 208, 174), RGBColor(143, 209, 182), RGBColor(138, 209, 193), RGBColor(133, 210, 204),
    RGBColor(131, 209, 209), RGBColor(130, 208, 210), RGBColor(128, 207, 212), RGBColor(128, 206, 216),
    RGBColor(128, 206, 218), RGBColor(129, 207, 219), RGBColor(126, 203, 221), RGBColor(126, 203, 223),
    RGBColor(127, 203, 227), RGBColor(125, 202, 228), RGBColor(123, 203, 230), RGBColor(122, 201, 232),
    RGBColor(121, 200, 233), RGBColor(123, 201, 237), RGBColor(121, 199, 238), RGBColor(121, 198, 240),
    RGBColor(121, 198, 242), RGBColor(121, 198, 244), RGBColor(120, 197, 243), RGBColor(121, 198, 244),
    RGBColor(120, 198, 247), RGBColor(109, 186, 242), RGBColor(98, 175, 243), RGBColor(82, 157, 248),
    RGBColor(72, 145, 248), RGBColor(59, 129, 243), RGBColor(53, 117, 243), RGBColor(53, 114, 239),
    RGBColor(52, 110, 235), RGBColor(56, 106, 229), RGBColor(66, 100, 223), RGBColor(69, 95, 218),
    RGBColor(73, 95, 217), RGBColor(74, 93, 214), RGBColor(77, 93, 214), RGBColor(79, 91, 213),
    RGBColor(83, 89, 211), RGBColor(84, 89, 209), RGBColor(85, 87, 208), RGBColor(86, 84, 207),
    RGBColor(81, 73, 182), RGBColor(73, 62, 167), RGBColor(68, 53, 156), RGBColor(63, 40, 131),
    RGBColor(61, 33, 120), RGBColor(51, 22, 104), RGBColor(46, 14, 90),
]

private let darkTemperatureColors: [RGBColor] = Array(darkTemperatureColorsRaw.reversed())
