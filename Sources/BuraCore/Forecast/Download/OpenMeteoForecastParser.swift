// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public enum ForecastParseError: Error, Equatable {
    case invalidJson
    case missingKey(String)
    case mismatchedArrayLengths
}

public enum OpenMeteoForecastParser {
    public static let hourlyQueryColumns = "temperature_2m,relative_humidity_2m,dew_point_2m,apparent_temperature,precipitation_probability,rain,showers,snowfall,weather_code,pressure_msl,visibility,wind_speed_10m,wind_direction_10m,wind_gusts_10m,uv_index,is_day"

    public static func buildForecastURL(latitude: Double, longitude: Double, timeZoneId: String) -> URL {
        let lat = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), latitude)
        let lon = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), longitude)
        let encodedTz = timeZoneId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? timeZoneId
        let raw = "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&hourly=\(hourlyQueryColumns)&daily=sunrise,sunset&wind_speed_unit=ms&timezone=\(encodedTz)&timeformat=unixtime&past_days=1"
        return URL(string: raw)!
    }

    public static func parse(data: Data, timeZone: TimeZone, now: Date = Date()) throws -> Forecast {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ForecastParseError.invalidJson
        }
        return try parse(json: root, timeZone: timeZone, now: now)
    }

    public static func parse(json: [String: Any], timeZone: TimeZone, now: Date = Date()) throws -> Forecast {
        guard let hourly = json["hourly"] as? [String: Any] else {
            throw ForecastParseError.missingKey("hourly")
        }
        guard let timesRaw = hourly["time"] as? [Any] else {
            throw ForecastParseError.missingKey("hourly.time")
        }
        let times = timesRaw.map { (($0 as? NSNumber)?.doubleValue ?? ($0 as? Double) ?? 0.0) }

        let temps = try doubleArray(hourly, "temperature_2m")
        let feels = try doubleArray(hourly, "apparent_temperature")
        let dewPoint = try doubleArray(hourly, "dew_point_2m")
        let wmoCodes = try intArray(hourly, "weather_code")
        let isDayRaw = try intArray(hourly, "is_day")
        let popRaw = try doubleArray(hourly, "precipitation_probability")
        let rainRaw = try doubleArray(hourly, "rain")
        let showersRaw = try doubleArray(hourly, "showers")
        let snowfallRaw = try doubleArray(hourly, "snowfall")
        let uvRaw = try doubleArray(hourly, "uv_index")
        let windSpeedRaw = try doubleArray(hourly, "wind_speed_10m")
        let windDirRaw = try doubleArray(hourly, "wind_direction_10m")
        let gustSpeedRaw = try doubleArray(hourly, "wind_gusts_10m")
        let visRaw = try doubleArray(hourly, "visibility")
        let humidityRaw = try doubleArray(hourly, "relative_humidity_2m")
        let pressureRaw = try doubleArray(hourly, "pressure_msl")

        let count = times.count
        guard temps.count == count,
              feels.count == count,
              dewPoint.count == count,
              wmoCodes.count == count,
              isDayRaw.count == count,
              popRaw.count == count,
              rainRaw.count == count,
              showersRaw.count == count,
              snowfallRaw.count == count,
              uvRaw.count == count,
              windSpeedRaw.count == count,
              windDirRaw.count == count,
              gustSpeedRaw.count == count,
              visRaw.count == count,
              humidityRaw.count == count,
              pressureRaw.count == count else {
            throw ForecastParseError.mismatchedArrayLengths
        }

        var tempMoments: [TemperatureMoment] = []
        var feelsMoments: [TemperatureMoment] = []
        var dewMoments: [TemperatureMoment] = []
        var popMoments: [PopMoment] = []
        var precipMoments: [PrecipitationMoment] = []
        var uvMoments: [UvIndexMoment] = []
        var windMoments: [WindMoment] = []
        var gustMoments: [GustMoment] = []
        var pressureMoments: [PressureMoment] = []
        var visibilityMoments: [VisibilityMoment] = []
        var humidityMoments: [HumidityMoment] = []
        var conditionMoments: [ConditionMoment] = []

        for i in 0..<count {
            let date = Date(timeIntervalSince1970: times[i])
            tempMoments.append(TemperatureMoment(timeZdt: date, zone: timeZone, temperature: Temperature(temps[i], unit: .degreesCelsius)))
            feelsMoments.append(TemperatureMoment(timeZdt: date, zone: timeZone, temperature: Temperature(feels[i], unit: .degreesCelsius)))
            dewMoments.append(TemperatureMoment(timeZdt: date, zone: timeZone, temperature: Temperature(dewPoint[i], unit: .degreesCelsius)))
            popMoments.append(PopMoment(timeZdt: date, zone: timeZone, pop: Pop(popRaw[i])))
            let rain = Rain(rainValue: rainRaw[i], unit: .millimeters)
            let showers = Showers(showersValue: showersRaw[i], unit: .millimeters)
            let snow = Snow(snowValue: snowfallRaw[i], unit: .centimeters)
            precipMoments.append(
                PrecipitationMoment(
                    timeZdt: date,
                    zone: timeZone,
                    precipitation: MixedPrecipitation(rain: rain, showers: showers, snow: snow, unit: .millimeters)
                )
            )
            uvMoments.append(UvIndexMoment(timeZdt: date, zone: timeZone, uvIndex: UvIndex(uvRaw[i])))
            windMoments.append(
                WindMoment(
                    timeZdt: date,
                    zone: timeZone,
                    wind: Wind(
                        speed: WindSpeed(windSpeedRaw[i], unit: .metersPerSecond),
                        from: WindDirection(degrees: windDirRaw[i])
                    )
                )
            )
            gustMoments.append(GustMoment(timeZdt: date, zone: timeZone, speed: WindSpeed(gustSpeedRaw[i], unit: .metersPerSecond)))
            pressureMoments.append(PressureMoment(timeZdt: date, zone: timeZone, pressure: Pressure(pressureRaw[i], unit: .hectopascal)))
            visibilityMoments.append(VisibilityMoment(timeZdt: date, zone: timeZone, visibility: Visibility(visRaw[i], unit: .meters)))
            humidityMoments.append(HumidityMoment(timeZdt: date, zone: timeZone, humidity: Humidity(humidityRaw[i])))
            conditionMoments.append(ConditionMoment(timeZdt: date, zone: timeZone, condition: Condition(wmoCode: wmoCodes[i], isDay: isDayRaw[i] == 1)))
        }

        var sunPeriod: SunPeriod? = nil
        if let daily = json["daily"] as? [String: Any],
           let sunriseRaw = daily["sunrise"] as? [Any],
           let sunsetRaw = daily["sunset"] as? [Any] {
            let sunrises = sunriseRaw.map { Date(timeIntervalSince1970: (($0 as? NSNumber)?.doubleValue ?? ($0 as? Double) ?? 0.0)) }
            let sunsets = sunsetRaw.map { Date(timeIntervalSince1970: (($0 as? NSNumber)?.doubleValue ?? ($0 as? Double) ?? 0.0)) }
            sunPeriod = createSunPeriod(sunrises: sunrises, sunsets: sunsets, timeZone: timeZone)
        }

        return try Forecast(
            timestamp: now,
            temperature: try TemperaturePeriod(moments: tempMoments),
            feelsLike: try TemperaturePeriod(moments: feelsMoments),
            dewPoint: try TemperaturePeriod(moments: dewMoments),
            sun: sunPeriod,
            pop: try PopPeriod(moments: popMoments),
            precipitation: try PrecipitationPeriod(moments: precipMoments),
            uvIndex: try UvIndexPeriod(moments: uvMoments),
            wind: try WindPeriod(moments: windMoments),
            gust: try GustPeriod(moments: gustMoments),
            pressure: try PressurePeriod(moments: pressureMoments),
            visibility: try VisibilityPeriod(moments: visibilityMoments),
            humidity: try HumidityPeriod(moments: humidityMoments),
            condition: try ConditionPeriod(moments: conditionMoments)
        )
    }

    public static func createSunPeriod(sunrises: [Date], sunsets: [Date], timeZone: TimeZone) -> SunPeriod? {
        var sortedSunMoments: [SunMoment] = []
        let count = min(sunrises.count, sunsets.count)
        for i in 0..<count {
            let sunriseDate = sunrises[i]
            let sunsetDate = sunsets[i]
            let sunrise = SunMoment(timeZdt: sunriseDate, zone: timeZone, event: .rise)
            let sunset = SunMoment(timeZdt: sunsetDate, zone: timeZone, event: .set)

            let isPolarNight = abs(sunriseDate.timeIntervalSince1970 - sunsetDate.timeIntervalSince1970) < 0.001
            let isPolarDay = abs(sunsetDate.timeIntervalSince(sunriseDate) - 86400.0) < 0.001
            if isPolarNight || isPolarDay {
                continue
            } else if sunsetDate < sunriseDate {
                sortedSunMoments.append(sunset)
                sortedSunMoments.append(sunrise)
            } else {
                sortedSunMoments.append(sunrise)
                sortedSunMoments.append(sunset)
            }
        }
        guard !sortedSunMoments.isEmpty else { return nil }
        return try? SunPeriod(moments: sortedSunMoments)
    }

    private static func doubleArray(_ dict: [String: Any], _ key: String) throws -> [Double] {
        guard let arr = dict[key] as? [Any] else {
            throw ForecastParseError.missingKey("hourly.\(key)")
        }
        return arr.map { ($0 as? NSNumber)?.doubleValue ?? 0.0 }
    }

    private static func intArray(_ dict: [String: Any], _ key: String) throws -> [Int] {
        guard let arr = dict[key] as? [Any] else {
            throw ForecastParseError.missingKey("hourly.\(key)")
        }
        return arr.map { ($0 as? NSNumber)?.intValue ?? 0 }
    }
}
