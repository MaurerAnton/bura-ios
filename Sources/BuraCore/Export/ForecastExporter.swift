// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public enum ForecastExporter {
    /// Exports a Forecast as RFC-4180 CSV with hourly rows in the forecast's current units.
    public static func exportCSV(forecast: Forecast, placeName: String, is24Hour: Bool = true) -> String {
        let zone = forecast.temperature.first.zone
        var lines: [String] = []
        lines.append("# Bura Weather Export - \(csvEscape(placeName)) (\(csvEscape(zone.identifier)))")
        lines.append("timestamp_iso,time_local,temperature,temp_unit,feels_like,dew_point,pop_percent,rain,showers,snow,precip_total,uv_index,wind_speed,wind_unit,wind_dir_deg,wind_compass,gust_speed,pressure,pressure_unit,visibility,visibility_unit,humidity_percent,wmo_code,is_day")
        let count = forecast.temperature.count
        for i in 0..<count {
            let tm = forecast.temperature[i]
            let fm = i < forecast.feelsLike.count ? forecast.feelsLike[i] : tm
            let dm = i < forecast.dewPoint.count ? forecast.dewPoint[i] : tm
            let popM = i < forecast.pop.count ? forecast.pop[i] : nil
            let pm = i < forecast.precipitation.count ? forecast.precipitation[i] : nil
            let uvm = i < forecast.uvIndex.count ? forecast.uvIndex[i] : nil
            let wm = i < forecast.wind.count ? forecast.wind[i] : nil
            let gm = i < forecast.gust.count ? forecast.gust[i] : nil
            let prm = i < forecast.pressure.count ? forecast.pressure[i] : nil
            let vm = i < forecast.visibility.count ? forecast.visibility[i] : nil
            let hm = i < forecast.humidity.count ? forecast.humidity[i] : nil
            let cm = i < forecast.condition.count ? forecast.condition[i] : nil

            let iso = iso8601String(tm.timeZdt, zone: zone)
            let localTime = WeatherFormatter.formatTime(tm.timeZdt, in: zone, is24Hour: is24Hour)
            let rain = pm?.precipitation.rain.value ?? 0
            let showers = pm?.precipitation.showers.value ?? 0
            let snow = pm?.precipitation.snow.value ?? 0
            let precipTotal = pm?.precipitation.value ?? 0

            let row: [String] = [
                iso,
                csvEscape(localTime),
                String(format: "%.2f", tm.temperature.value),
                tm.temperature.unit.rawValue,
                String(format: "%.2f", fm.temperature.value),
                String(format: "%.2f", dm.temperature.value),
                "\(popM?.pop.value ?? 0)",
                String(format: "%.2f", rain),
                String(format: "%.2f", showers),
                String(format: "%.2f", snow),
                String(format: "%.2f", precipTotal),
                "\(uvm?.uvIndex.value ?? 0)",
                String(format: "%.2f", wm?.wind.speed.value ?? 0),
                wm?.wind.speed.unit.rawValue ?? "",
                String(format: "%.1f", wm?.wind.from.degrees ?? 0),
                wm?.wind.from.compass.rawValue ?? "",
                String(format: "%.2f", gm?.speed.value ?? 0),
                String(format: "%.2f", prm?.pressure.value ?? 0),
                prm?.pressure.unit.rawValue ?? "",
                String(format: "%.2f", vm?.visibility.value ?? 0),
                vm?.visibility.unit.rawValue ?? "",
                String(format: "%.1f", hm?.humidity.value ?? 0),
                "\(cm?.condition.wmoCode ?? 0)",
                (cm?.condition.isDay ?? true) ? "1" : "0"
            ]
            lines.append(row.joined(separator: ","))
        }
        return lines.joined(separator: "\n")
    }

    /// Exports the full Forecast to pretty-printed JSON using the Bura cache schema.
    public static func exportJSON(forecast: Forecast) throws -> String {
        var dict = ForecastCacheCodec.encodeForecast(forecast)
        dict[CacheJsonKeys.cacheVersion] = ForecastCacheCodec.currentCacheVersion
        let data = try JSONSerialization.data(withJSONObject: dict, options: [.prettyPrinted, .sortedKeys])
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    /// Generates a clean text weather bulletin suitable for sharing with the iOS Share Sheet.
    public static func exportTextBulletin(from summary: SummarySuccess, referenceDate: Date? = nil, is24Hour: Bool = true) -> String {
        let updatedDate = referenceDate ?? summary.nowDate
        var out = "Bura Weather Forecast — \(summary.place.name)\n"
        if !summary.place.subtitle.isEmpty {
            out += "\(summary.place.subtitle)\n"
        }
        out += "Updated: \(WeatherFormatter.formatDateTime(updatedDate, in: summary.timeZone, is24Hour: is24Hour))\n"
        out += "----------------------------------------\n"
        out += "Now: \(WeatherFormatter.temperatureString(summary.now.temp)) (\(summary.now.cond.localizedDescription))\n"
        out += "Feels like: \(WeatherFormatter.temperatureString(summary.now.feelsLike))\n"
        out += "High / Low: \(WeatherFormatter.temperatureString(summary.now.maxTemp)) / \(WeatherFormatter.temperatureString(summary.now.minTemp))\n\n"

        out += "Daily Forecast:\n"
        for day in summary.daily.days {
            let label = day.isToday ? "Today" : WeatherFormatter.formatWeekday(day.time, in: day.timeZone)
            let popPart = day.pop != nil ? " · PoP \(day.pop?.value ?? 0)%" : ""
            out += "  \(label): \(WeatherFormatter.temperatureValueString(day.max)) / \(WeatherFormatter.temperatureValueString(day.min)) · \(day.desc.localizedDescription)\(popPart)\n"
        }
        out += "\n"
        out += "Precipitation: last \(summary.precip.past.inHours)h \(WeatherFormatter.precipitationString(summary.precip.past.total)) · next \(summary.precip.future.shortDescription)\n"
        out += "UV Index: \(summary.uvIndex.now.value) (\(WeatherFormatter.uvIndexRiskString(summary.uvIndex.now.risk))) — \(WeatherFormatter.uvProtectionString(summary.uvIndex.useProtection, is24Hour: is24Hour))\n"
        out += "Wind: \(WeatherFormatter.windSpeedString(summary.wind.windNow.speed)) \(summary.wind.windNow.from.compass.rawValue), gusts \(WeatherFormatter.windSpeedString(summary.wind.gustNow))\n"
        out += "Pressure: \(WeatherFormatter.pressureString(summary.pressure.now)) (\(WeatherFormatter.pressureTrendString(summary.pressure.trend)))\n"
        out += "Humidity: \(WeatherFormatter.humidityString(summary.humidity.humidityNow)) · \(WeatherFormatter.dewPointString(summary.humidity.dewPointNow))\n"
        out += "Visibility: \(WeatherFormatter.visibilityString(summary.vis.now)) — \(WeatherFormatter.visibilityDescriptionString(summary.vis.now.descriptionText))\n"
        out += "\nWeather data by Open-Meteo.com\n"
        return out
    }

    private static func csvEscape(_ field: String) -> String {
        if field.contains(",") || field.contains("\"") || field.contains("\n") {
            return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return field
    }

    private static func iso8601String(_ date: Date, zone: TimeZone) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = zone
        return formatter.string(from: date)
    }
}
