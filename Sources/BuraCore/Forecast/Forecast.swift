// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public struct Units: Equatable, Codable, Sendable {
    public var temperature: Temperature.Unit
    public var rain: Precipitation.Unit
    public var showers: Precipitation.Unit
    public var snow: Precipitation.Unit
    public var precipitation: Precipitation.Unit
    public var windSpeed: WindSpeed.Unit
    public var pressure: Pressure.Unit
    public var visibility: Visibility.Unit

    public init(
        temperature: Temperature.Unit,
        rain: Precipitation.Unit,
        showers: Precipitation.Unit,
        snow: Precipitation.Unit,
        precipitation: Precipitation.Unit,
        windSpeed: WindSpeed.Unit,
        pressure: Pressure.Unit,
        visibility: Visibility.Unit
    ) {
        self.temperature = temperature
        self.rain = rain
        self.showers = showers
        self.snow = snow
        self.precipitation = precipitation
        self.windSpeed = windSpeed
        self.pressure = pressure
        self.visibility = visibility
    }

    public static let `default` = Units(
        temperature: .degreesCelsius,
        rain: .millimeters,
        showers: .millimeters,
        snow: .centimeters,
        precipitation: .millimeters,
        windSpeed: .metersPerSecond,
        pressure: .hectopascal,
        visibility: .kilometers
    )
}

public struct Forecast: Equatable {
    public let timestamp: Date
    public let temperature: TemperaturePeriod
    public let feelsLike: TemperaturePeriod
    public let dewPoint: TemperaturePeriod
    public let sun: SunPeriod?
    public let pop: PopPeriod
    public let precipitation: PrecipitationPeriod
    public let uvIndex: UvIndexPeriod
    public let wind: WindPeriod
    public let gust: GustPeriod
    public let pressure: PressurePeriod
    public let visibility: VisibilityPeriod
    public let humidity: HumidityPeriod
    public let condition: ConditionPeriod

    public init(
        timestamp: Date,
        temperature: TemperaturePeriod,
        feelsLike: TemperaturePeriod,
        dewPoint: TemperaturePeriod,
        sun: SunPeriod?,
        pop: PopPeriod,
        precipitation: PrecipitationPeriod,
        uvIndex: UvIndexPeriod,
        wind: WindPeriod,
        gust: GustPeriod,
        pressure: PressurePeriod,
        visibility: VisibilityPeriod,
        humidity: HumidityPeriod,
        condition: ConditionPeriod
    ) throws {
        let checkPeriods: [AnyHourPeriod] = [
            temperature, feelsLike, dewPoint, pop, precipitation,
            uvIndex, wind, gust, pressure, visibility, humidity, condition
        ]
        try requireMatching(checkPeriods)
        self.timestamp = timestamp
        self.temperature = temperature
        self.feelsLike = feelsLike
        self.dewPoint = dewPoint
        self.sun = sun
        self.pop = pop
        self.precipitation = precipitation
        self.uvIndex = uvIndex
        self.wind = wind
        self.gust = gust
        self.pressure = pressure
        self.visibility = visibility
        self.humidity = humidity
        self.condition = condition
    }

    public func convert(to units: Units) -> Forecast {
        try! Forecast(
            timestamp: timestamp,
            temperature: temperature.convert(to: units.temperature),
            feelsLike: feelsLike.convert(to: units.temperature),
            dewPoint: dewPoint.convert(to: units.temperature),
            sun: sun,
            pop: pop,
            precipitation: precipitation.convert(to: units.precipitation),
            uvIndex: uvIndex,
            wind: wind.convert(to: units.windSpeed),
            gust: gust.convert(to: units.windSpeed),
            pressure: pressure.convert(to: units.pressure),
            visibility: visibility.convert(to: units.visibility),
            humidity: humidity,
            condition: condition
        )
    }

    public static func == (lhs: Forecast, rhs: Forecast) -> Bool {
        abs(lhs.timestamp.timeIntervalSince1970 - rhs.timestamp.timeIntervalSince1970) < 0.001 &&
            lhs.temperature.first.temperature == rhs.temperature.first.temperature &&
            lhs.feelsLike.first.temperature == rhs.feelsLike.first.temperature &&
            lhs.dewPoint.first.temperature == rhs.dewPoint.first.temperature &&
            lhs.sun?.count == rhs.sun?.count &&
            lhs.pop.first.pop == rhs.pop.first.pop &&
            lhs.precipitation.first.precipitation == rhs.precipitation.first.precipitation &&
            lhs.uvIndex.first.uvIndex == rhs.uvIndex.first.uvIndex &&
            lhs.wind.first.wind == rhs.wind.first.wind &&
            lhs.gust.first.speed == rhs.gust.first.speed &&
            lhs.pressure.first.pressure == rhs.pressure.first.pressure &&
            lhs.visibility.first.visibility == rhs.visibility.first.visibility &&
            lhs.humidity.first.humidity == rhs.humidity.first.humidity &&
            lhs.condition.first.condition == rhs.condition.first.condition
    }
}
