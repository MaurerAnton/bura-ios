// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public enum CacheJsonKeys {
    public static let cacheVersion = "cache_version"
    public static let forecastTimestamp = "timestamp"

    public static let temperaturePeriod = "temperature_period"
    public static let feelsLikePeriod = "feels_like_period"
    public static let dewPointPeriod = "dew_point_period"
    public static let sunPeriod = "sun_period"
    public static let popPeriod = "pop_period"
    public static let precipitationPeriod = "precipitation_period"
    public static let uvIndexPeriod = "uv_index_period"
    public static let windPeriod = "wind_period"
    public static let gustPeriod = "gust_period"
    public static let pressurePeriod = "pressure_period"
    public static let visibilityPeriod = "visibility_period"
    public static let humidityPeriod = "humidity_period"
    public static let conditionPeriod = "condition_period"

    public static let momentTimestamp = "timestamp"
    public static let momentTimezone = "timezone"
    public static let temperatureUnit = "temperature_unit"
    public static let temperatureValue = "temperature_value"
    public static let popValue = "pop_percent"
    public static let rainUnit = "rain_unit"
    public static let rainValue = "rain_value"
    public static let showersUnit = "showers_unit"
    public static let showersValue = "showers_value"
    public static let snowUnit = "snow_unit"
    public static let snowValue = "snow_value"
    public static let precipitationUnit = "precipitation_unit"
    public static let uvIndexValue = "uv_index"
    public static let windSpeedValue = "wind_speed_value"
    public static let windSpeedUnit = "wind_speed_unit"
    public static let windDirectionFromValue = "direction_from_degrees"
    public static let pressureValue = "pressure_value"
    public static let pressureUnit = "pressure_unit"
    public static let visibilityValue = "visibility_value"
    public static let visibilityUnit = "visibility_unit"
    public static let humidityValue = "humidity_percent"
    public static let conditionWmoCodeValue = "condition_wmo_code"
    public static let conditionIsDayValue = "condition_is_day"

    public static let sunMomentTimestamp = "timestamp"
    public static let sunMomentTimezone = "timezone"
    public static let sunEvent = "sun_event"
}

public enum ForecastCacheCodec {
    public static let currentCacheVersion = 1

    public static func encodeForecast(_ forecast: Forecast) -> [String: Any] {
        var dict: [String: Any] = [:]
        dict[CacheJsonKeys.forecastTimestamp] = Int64(forecast.timestamp.timeIntervalSince1970)
        dict[CacheJsonKeys.temperaturePeriod] = forecast.temperature.moments.map(encodeTemperatureMoment)
        dict[CacheJsonKeys.feelsLikePeriod] = forecast.feelsLike.moments.map(encodeTemperatureMoment)
        dict[CacheJsonKeys.dewPointPeriod] = forecast.dewPoint.moments.map(encodeTemperatureMoment)
        if let sun = forecast.sun {
            dict[CacheJsonKeys.sunPeriod] = sun.moments.map(encodeSunMoment)
        } else {
            dict[CacheJsonKeys.sunPeriod] = NSNull()
        }
        dict[CacheJsonKeys.popPeriod] = forecast.pop.moments.map(encodePopMoment)
        dict[CacheJsonKeys.precipitationPeriod] = forecast.precipitation.moments.map(encodePrecipitationMoment)
        dict[CacheJsonKeys.uvIndexPeriod] = forecast.uvIndex.moments.map(encodeUvMoment)
        dict[CacheJsonKeys.windPeriod] = forecast.wind.moments.map(encodeWindMoment)
        dict[CacheJsonKeys.gustPeriod] = forecast.gust.moments.map(encodeGustMoment)
        dict[CacheJsonKeys.pressurePeriod] = forecast.pressure.moments.map(encodePressureMoment)
        dict[CacheJsonKeys.visibilityPeriod] = forecast.visibility.moments.map(encodeVisibilityMoment)
        dict[CacheJsonKeys.humidityPeriod] = forecast.humidity.moments.map(encodeHumidityMoment)
        dict[CacheJsonKeys.conditionPeriod] = forecast.condition.moments.map(encodeConditionMoment)
        return dict
    }

    public static func encodeForecastData(_ forecast: Forecast) throws -> Data {
        var dict = encodeForecast(forecast)
        dict[CacheJsonKeys.cacheVersion] = currentCacheVersion
        return try JSONSerialization.data(withJSONObject: dict, options: [.sortedKeys])
    }

    public static func decodeForecastData(_ data: Data) throws -> Forecast? {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        guard let version = (json[CacheJsonKeys.cacheVersion] as? NSNumber)?.intValue, version == currentCacheVersion else {
            return nil
        }
        return try decodeForecast(json)
    }

    public static func decodeForecast(_ json: [String: Any]) throws -> Forecast {
        let timestampSec = (json[CacheJsonKeys.forecastTimestamp] as? NSNumber)?.doubleValue ?? 0.0
        let timestamp = Date(timeIntervalSince1970: timestampSec)

        let temps: [TemperatureMoment] = try decodeMoments(json, CacheJsonKeys.temperaturePeriod, decodeTemperatureMoment)
        let feels: [TemperatureMoment] = try decodeMoments(json, CacheJsonKeys.feelsLikePeriod, decodeTemperatureMoment)
        let dew: [TemperatureMoment] = try decodeMoments(json, CacheJsonKeys.dewPointPeriod, decodeTemperatureMoment)
        let pops: [PopMoment] = try decodeMoments(json, CacheJsonKeys.popPeriod, decodePopMoment)
        let precips: [PrecipitationMoment] = try decodeMoments(json, CacheJsonKeys.precipitationPeriod, decodePrecipitationMoment)
        let uvs: [UvIndexMoment] = try decodeMoments(json, CacheJsonKeys.uvIndexPeriod, decodeUvMoment)
        let winds: [WindMoment] = try decodeMoments(json, CacheJsonKeys.windPeriod, decodeWindMoment)
        let gusts: [GustMoment] = try decodeMoments(json, CacheJsonKeys.gustPeriod, decodeGustMoment)
        let pressures: [PressureMoment] = try decodeMoments(json, CacheJsonKeys.pressurePeriod, decodePressureMoment)
        let vis: [VisibilityMoment] = try decodeMoments(json, CacheJsonKeys.visibilityPeriod, decodeVisibilityMoment)
        let humidities: [HumidityMoment] = try decodeMoments(json, CacheJsonKeys.humidityPeriod, decodeHumidityMoment)
        let conds: [ConditionMoment] = try decodeMoments(json, CacheJsonKeys.conditionPeriod, decodeConditionMoment)

        var sunPeriod: SunPeriod? = nil
        if let sunArray = json[CacheJsonKeys.sunPeriod] as? [[String: Any]] {
            let sunMoments: [SunMoment] = sunArray.map(decodeSunMoment)
            sunPeriod = try? SunPeriod(moments: sunMoments)
        }

        return try Forecast(
            timestamp: timestamp,
            temperature: try TemperaturePeriod(moments: temps),
            feelsLike: try TemperaturePeriod(moments: feels),
            dewPoint: try TemperaturePeriod(moments: dew),
            sun: sunPeriod,
            pop: try PopPeriod(moments: pops),
            precipitation: try PrecipitationPeriod(moments: precips),
            uvIndex: try UvIndexPeriod(moments: uvs),
            wind: try WindPeriod(moments: winds),
            gust: try GustPeriod(moments: gusts),
            pressure: try PressurePeriod(moments: pressures),
            visibility: try VisibilityPeriod(moments: vis),
            humidity: try HumidityPeriod(moments: humidities),
            condition: try ConditionPeriod(moments: conds)
        )
    }

    private static func decodeMoments<T: Moment>(_ json: [String: Any], _ key: String, _ decoder: ([String: Any]) -> T) throws -> [T] {
        guard let arr = json[key] as? [[String: Any]] else {
            throw ForecastParseError.missingKey(key)
        }
        return arr.map(decoder)
    }

    private static func decodeMomentTime(_ json: [String: Any]) -> (Date, TimeZone) {
        let sec = (json[CacheJsonKeys.momentTimestamp] as? NSNumber)?.doubleValue ?? 0.0
        let tzId = json[CacheJsonKeys.momentTimezone] as? String ?? "UTC"
        let tz = TimeZone(identifier: tzId) ?? TimeZone(secondsFromGMT: 0)!
        return (Date(timeIntervalSince1970: sec), tz)
    }

    private static func encodeTemperatureMoment(_ m: TemperatureMoment) -> [String: Any] {
        [
            CacheJsonKeys.momentTimestamp: Int64(m.timeZdt.timeIntervalSince1970),
            CacheJsonKeys.momentTimezone: m.zone.identifier,
            CacheJsonKeys.temperatureValue: m.temperature.value,
            CacheJsonKeys.temperatureUnit: m.temperature.unit.rawValue
        ]
    }

    private static func decodeTemperatureMoment(_ json: [String: Any]) -> TemperatureMoment {
        let (date, tz) = decodeMomentTime(json)
        let value = (json[CacheJsonKeys.temperatureValue] as? NSNumber)?.doubleValue ?? 0.0
        let unit = Temperature.Unit(rawValue: json[CacheJsonKeys.temperatureUnit] as? String ?? "") ?? .degreesCelsius
        return TemperatureMoment(timeZdt: date, zone: tz, temperature: Temperature(value, unit: unit))
    }

    private static func encodePopMoment(_ m: PopMoment) -> [String: Any] {
        [
            CacheJsonKeys.momentTimestamp: Int64(m.timeZdt.timeIntervalSince1970),
            CacheJsonKeys.momentTimezone: m.zone.identifier,
            CacheJsonKeys.popValue: m.pop.preciseValue
        ]
    }

    private static func decodePopMoment(_ json: [String: Any]) -> PopMoment {
        let (date, tz) = decodeMomentTime(json)
        let value = (json[CacheJsonKeys.popValue] as? NSNumber)?.doubleValue ?? 0.0
        return PopMoment(timeZdt: date, zone: tz, pop: Pop(value))
    }

    private static func encodePrecipitationMoment(_ m: PrecipitationMoment) -> [String: Any] {
        let p = m.precipitation
        return [
            CacheJsonKeys.momentTimestamp: Int64(m.timeZdt.timeIntervalSince1970),
            CacheJsonKeys.momentTimezone: m.zone.identifier,
            CacheJsonKeys.rainValue: p.rain.value,
            CacheJsonKeys.rainUnit: p.rain.unit.rawValue,
            CacheJsonKeys.showersValue: p.showers.value,
            CacheJsonKeys.showersUnit: p.showers.unit.rawValue,
            CacheJsonKeys.snowValue: p.snow.value,
            CacheJsonKeys.snowUnit: p.snow.unit.rawValue,
            CacheJsonKeys.precipitationUnit: p.unit.rawValue
        ]
    }

    private static func decodePrecipitationMoment(_ json: [String: Any]) -> PrecipitationMoment {
        let (date, tz) = decodeMomentTime(json)
        let rainVal = (json[CacheJsonKeys.rainValue] as? NSNumber)?.doubleValue ?? 0.0
        let rainUnit = Precipitation.Unit(rawValue: json[CacheJsonKeys.rainUnit] as? String ?? "") ?? .millimeters
        let showersVal = (json[CacheJsonKeys.showersValue] as? NSNumber)?.doubleValue ?? 0.0
        let showersUnit = Precipitation.Unit(rawValue: json[CacheJsonKeys.showersUnit] as? String ?? "") ?? .millimeters
        let snowVal = (json[CacheJsonKeys.snowValue] as? NSNumber)?.doubleValue ?? 0.0
        let snowUnit = Precipitation.Unit(rawValue: json[CacheJsonKeys.snowUnit] as? String ?? "") ?? .millimeters
        let precipUnit = Precipitation.Unit(rawValue: json[CacheJsonKeys.precipitationUnit] as? String ?? "") ?? .millimeters
        return PrecipitationMoment(
            timeZdt: date,
            zone: tz,
            precipitation: MixedPrecipitation(
                rain: Rain(rainValue: rainVal, unit: rainUnit),
                showers: Showers(showersValue: showersVal, unit: showersUnit),
                snow: Snow(snowValue: snowVal, unit: snowUnit),
                unit: precipUnit
            )
        )
    }

    private static func encodeUvMoment(_ m: UvIndexMoment) -> [String: Any] {
        [
            CacheJsonKeys.momentTimestamp: Int64(m.timeZdt.timeIntervalSince1970),
            CacheJsonKeys.momentTimezone: m.zone.identifier,
            CacheJsonKeys.uvIndexValue: m.uvIndex.preciseValue
        ]
    }

    private static func decodeUvMoment(_ json: [String: Any]) -> UvIndexMoment {
        let (date, tz) = decodeMomentTime(json)
        let value = (json[CacheJsonKeys.uvIndexValue] as? NSNumber)?.doubleValue ?? 0.0
        return UvIndexMoment(timeZdt: date, zone: tz, uvIndex: UvIndex(value))
    }

    private static func encodeWindMoment(_ m: WindMoment) -> [String: Any] {
        [
            CacheJsonKeys.momentTimestamp: Int64(m.timeZdt.timeIntervalSince1970),
            CacheJsonKeys.momentTimezone: m.zone.identifier,
            CacheJsonKeys.windSpeedValue: m.wind.speed.value,
            CacheJsonKeys.windSpeedUnit: m.wind.speed.unit.rawValue,
            CacheJsonKeys.windDirectionFromValue: m.wind.from.degrees
        ]
    }

    private static func decodeWindMoment(_ json: [String: Any]) -> WindMoment {
        let (date, tz) = decodeMomentTime(json)
        let speedVal = (json[CacheJsonKeys.windSpeedValue] as? NSNumber)?.doubleValue ?? 0.0
        let speedUnit = WindSpeed.Unit(rawValue: json[CacheJsonKeys.windSpeedUnit] as? String ?? "") ?? .metersPerSecond
        let dir = (json[CacheJsonKeys.windDirectionFromValue] as? NSNumber)?.doubleValue ?? 0.0
        return WindMoment(timeZdt: date, zone: tz, wind: Wind(speed: WindSpeed(speedVal, unit: speedUnit), from: WindDirection(degrees: dir)))
    }

    private static func encodeGustMoment(_ m: GustMoment) -> [String: Any] {
        [
            CacheJsonKeys.momentTimestamp: Int64(m.timeZdt.timeIntervalSince1970),
            CacheJsonKeys.momentTimezone: m.zone.identifier,
            CacheJsonKeys.windSpeedValue: m.speed.value,
            CacheJsonKeys.windSpeedUnit: m.speed.unit.rawValue
        ]
    }

    private static func decodeGustMoment(_ json: [String: Any]) -> GustMoment {
        let (date, tz) = decodeMomentTime(json)
        let speedVal = (json[CacheJsonKeys.windSpeedValue] as? NSNumber)?.doubleValue ?? 0.0
        let speedUnit = WindSpeed.Unit(rawValue: json[CacheJsonKeys.windSpeedUnit] as? String ?? "") ?? .metersPerSecond
        return GustMoment(timeZdt: date, zone: tz, speed: WindSpeed(speedVal, unit: speedUnit))
    }

    private static func encodePressureMoment(_ m: PressureMoment) -> [String: Any] {
        [
            CacheJsonKeys.momentTimestamp: Int64(m.timeZdt.timeIntervalSince1970),
            CacheJsonKeys.momentTimezone: m.zone.identifier,
            CacheJsonKeys.pressureValue: m.pressure.value,
            CacheJsonKeys.pressureUnit: m.pressure.unit.rawValue
        ]
    }

    private static func decodePressureMoment(_ json: [String: Any]) -> PressureMoment {
        let (date, tz) = decodeMomentTime(json)
        let value = (json[CacheJsonKeys.pressureValue] as? NSNumber)?.doubleValue ?? 0.0
        let unit = Pressure.Unit(rawValue: json[CacheJsonKeys.pressureUnit] as? String ?? "") ?? .hectopascal
        return PressureMoment(timeZdt: date, zone: tz, pressure: Pressure(value, unit: unit))
    }

    private static func encodeVisibilityMoment(_ m: VisibilityMoment) -> [String: Any] {
        [
            CacheJsonKeys.momentTimestamp: Int64(m.timeZdt.timeIntervalSince1970),
            CacheJsonKeys.momentTimezone: m.zone.identifier,
            CacheJsonKeys.visibilityValue: m.visibility.value,
            CacheJsonKeys.visibilityUnit: m.visibility.unit.rawValue
        ]
    }

    private static func decodeVisibilityMoment(_ json: [String: Any]) -> VisibilityMoment {
        let (date, tz) = decodeMomentTime(json)
        let value = (json[CacheJsonKeys.visibilityValue] as? NSNumber)?.doubleValue ?? 0.0
        let unit = Visibility.Unit(rawValue: json[CacheJsonKeys.visibilityUnit] as? String ?? "") ?? .meters
        return VisibilityMoment(timeZdt: date, zone: tz, visibility: Visibility(value, unit: unit))
    }

    private static func encodeHumidityMoment(_ m: HumidityMoment) -> [String: Any] {
        [
            CacheJsonKeys.momentTimestamp: Int64(m.timeZdt.timeIntervalSince1970),
            CacheJsonKeys.momentTimezone: m.zone.identifier,
            CacheJsonKeys.humidityValue: m.humidity.value
        ]
    }

    private static func decodeHumidityMoment(_ json: [String: Any]) -> HumidityMoment {
        let (date, tz) = decodeMomentTime(json)
        let value = (json[CacheJsonKeys.humidityValue] as? NSNumber)?.doubleValue ?? 0.0
        return HumidityMoment(timeZdt: date, zone: tz, humidity: Humidity(value))
    }

    private static func encodeConditionMoment(_ m: ConditionMoment) -> [String: Any] {
        [
            CacheJsonKeys.momentTimestamp: Int64(m.timeZdt.timeIntervalSince1970),
            CacheJsonKeys.momentTimezone: m.zone.identifier,
            CacheJsonKeys.conditionWmoCodeValue: m.condition.wmoCode,
            CacheJsonKeys.conditionIsDayValue: m.condition.isDay
        ]
    }

    private static func decodeConditionMoment(_ json: [String: Any]) -> ConditionMoment {
        let (date, tz) = decodeMomentTime(json)
        let wmo = (json[CacheJsonKeys.conditionWmoCodeValue] as? NSNumber)?.intValue ?? 0
        let isDay = json[CacheJsonKeys.conditionIsDayValue] as? Bool ?? true
        return ConditionMoment(timeZdt: date, zone: tz, condition: Condition(wmoCode: wmo, isDay: isDay))
    }

    private static func encodeSunMoment(_ m: SunMoment) -> [String: Any] {
        [
            CacheJsonKeys.sunMomentTimestamp: Int64(m.timeZdt.timeIntervalSince1970),
            CacheJsonKeys.sunMomentTimezone: m.zone.identifier,
            CacheJsonKeys.sunEvent: m.event == .rise ? "Rise" : "Set"
        ]
    }

    private static func decodeSunMoment(_ json: [String: Any]) -> SunMoment {
        let sec = (json[CacheJsonKeys.sunMomentTimestamp] as? NSNumber)?.doubleValue ?? 0.0
        let tzId = json[CacheJsonKeys.sunMomentTimezone] as? String ?? "UTC"
        let tz = TimeZone(identifier: tzId) ?? TimeZone(secondsFromGMT: 0)!
        let rawEvent = (json[CacheJsonKeys.sunEvent] as? String ?? "Rise").lowercased()
        let event: SunEvent = rawEvent == "set" ? .set : .rise
        return SunMoment(timeZdt: Date(timeIntervalSince1970: sec), zone: tz, event: event)
    }
}
