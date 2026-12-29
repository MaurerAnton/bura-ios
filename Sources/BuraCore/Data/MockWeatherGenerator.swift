// SPDX-License-Identifier: GPL-3.0-only
import Foundation

/// Deterministic multi-day forecast generator for offline previews, UI tests, and fallback displays.
public enum MockWeatherGenerator {
    public static let defaultPlace = Place(
        name: "Zagreb",
        admin1: "Zagreb",
        admin2: nil,
        admin3: nil,
        admin4: nil,
        countryCode: "HR",
        countryName: "Croatia",
        location: Location(
            timeZone: TimeZone(identifier: "Europe/Zagreb") ?? TimeZone(secondsFromGMT: 3600)!,
            coordinates: Coordinates(latitude: 45.81, longitude: 15.98)
        )
    )

    public static let samplePlaces: [Place] = [
        defaultPlace,
        Place(
            name: "Split",
            admin1: "Split-Dalmatia",
            countryCode: "HR",
            countryName: "Croatia",
            location: Location(
                timeZone: TimeZone(identifier: "Europe/Zagreb") ?? TimeZone(secondsFromGMT: 3600)!,
                coordinates: Coordinates(latitude: 43.51, longitude: 16.44)
            )
        ),
        Place(
            name: "London",
            admin1: "England",
            countryCode: "GB",
            countryName: "United Kingdom",
            location: Location(
                timeZone: TimeZone(identifier: "Europe/London") ?? TimeZone(secondsFromGMT: 0)!,
                coordinates: Coordinates(latitude: 51.51, longitude: -0.13)
            )
        ),
        Place(
            name: "Tokyo",
            admin1: "Tokyo",
            countryCode: "JP",
            countryName: "Japan",
            location: Location(
                timeZone: TimeZone(identifier: "Asia/Tokyo") ?? TimeZone(secondsFromGMT: 32400)!,
                coordinates: Coordinates(latitude: 35.68, longitude: 139.69)
            )
        ),
    ]

    public static func generateForecast(
        timeZone: TimeZone,
        referenceDate: Date = Date(),
        daysBack: Int = 1,
        daysForward: Int = 7,
        timestamp: Date? = nil
    ) -> Forecast {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let todayStart = cal.startOfDay(for: referenceDate)
        let startDate = cal.date(byAdding: .day, value: -daysBack, to: todayStart) ?? todayStart.addingTimeInterval(-86400)
        let totalHours = (daysBack + daysForward + 1) * 24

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

        for h in 0..<totalHours {
            let date = startDate.addingTimeInterval(Double(h) * 3600.0)
            let comps = cal.dateComponents([.hour, .day], from: date)
            let hour = comps.hour ?? 0
            let dayIdx = h / 24

            let diurnal = sin(Double(hour - 8) / 24.0 * 2.0 * Double.pi)
            let dayOffset = Double((dayIdx % 5) - 1) * 1.5
            let baseTemp = 14.0 + dayOffset + diurnal * 6.0
            let temp = Temperature(baseTemp, unit: .degreesCelsius)
            let feels = Temperature(baseTemp - (hour >= 21 || hour <= 5 ? 1.8 : 0.4), unit: .degreesCelsius)
            let dew = Temperature(baseTemp - 5.5, unit: .degreesCelsius)

            let isDay = hour >= 7 && hour < 20
            let wmoCode: Int
            if hour >= 12 && hour <= 16 && dayIdx % 3 == 1 {
                wmoCode = 61
            } else if hour >= 15 && hour <= 18 && dayIdx % 3 == 2 {
                wmoCode = 80
            } else if hour >= 22 || hour < 6 {
                wmoCode = 2
            } else {
                wmoCode = 1
            }

            let popVal: Double = (wmoCode == 61 || wmoCode == 80) ? (hour <= 16 ? 65.0 : 45.0) : (hour >= 6 && hour < 10 ? 15.0 : 5.0)
            let rainMm: Double = wmoCode == 61 ? 1.6 : 0.0
            let showersMm: Double = wmoCode == 80 ? 2.4 : 0.0
            let snowCm: Double = 0.0

            let uvRaw: Double
            if hour >= 7 && hour <= 19 {
                uvRaw = max(0.0, sin(Double(hour - 7) / 12.0 * Double.pi) * 7.5)
            } else {
                uvRaw = 0.0
            }

            let windMps = 3.2 + 1.8 * sin(Double(hour) / 6.0 * Double.pi) + Double(dayIdx % 3) * 0.6
            let gustMps = windMps + 2.4
            let windDeg = (225.0 + Double(hour) * 3.0).truncatingRemainder(dividingBy: 360.0)
            let pressureHpa = 1012.0 + Double(dayIdx) * 0.6 + sin(Double(hour) / 12.0 * Double.pi) * 4.0
            let visMeters = hour >= 5 && hour <= 8 && dayIdx == 1 ? 3200.0 : (16000.0 + Double(hour) * 800.0)
            let hum = min(95.0, max(32.0, 68.0 - diurnal * 18.0))

            tempMoments.append(TemperatureMoment(timeZdt: date, zone: timeZone, temperature: temp))
            feelsMoments.append(TemperatureMoment(timeZdt: date, zone: timeZone, temperature: feels))
            dewMoments.append(TemperatureMoment(timeZdt: date, zone: timeZone, temperature: dew))
            popMoments.append(PopMoment(timeZdt: date, zone: timeZone, pop: Pop(popVal)))
            precipMoments.append(
                PrecipitationMoment(
                    timeZdt: date,
                    zone: timeZone,
                    precipitation: MixedPrecipitation(
                        rain: Rain(rainValue: rainMm, unit: .millimeters),
                        showers: Showers(showersValue: showersMm, unit: .millimeters),
                        snow: Snow(snowValue: snowCm, unit: .centimeters),
                        unit: .millimeters
                    )
                )
            )
            uvMoments.append(UvIndexMoment(timeZdt: date, zone: timeZone, uvIndex: UvIndex(uvRaw)))
            windMoments.append(
                WindMoment(
                    timeZdt: date,
                    zone: timeZone,
                    wind: Wind(
                        speed: WindSpeed(windMps, unit: .metersPerSecond),
                        from: WindDirection(degrees: windDeg)
                    )
                )
            )
            gustMoments.append(GustMoment(timeZdt: date, zone: timeZone, speed: WindSpeed(gustMps, unit: .metersPerSecond)))
            pressureMoments.append(PressureMoment(timeZdt: date, zone: timeZone, pressure: Pressure(pressureHpa, unit: .hectopascal)))
            visibilityMoments.append(VisibilityMoment(timeZdt: date, zone: timeZone, visibility: Visibility(visMeters, unit: .meters)))
            humidityMoments.append(HumidityMoment(timeZdt: date, zone: timeZone, humidity: Humidity(hum)))
            conditionMoments.append(ConditionMoment(timeZdt: date, zone: timeZone, condition: Condition(wmoCode: wmoCode, isDay: isDay)))
        }

        var sunMoments: [SunMoment] = []
        for d in 0..<(daysBack + daysForward + 1) {
            let dayDate = startDate.addingTimeInterval(Double(d) * 86400.0)
            if let sunrise = cal.date(bySettingHour: 6, minute: 45, second: 0, of: dayDate),
               let sunset = cal.date(bySettingHour: 20, minute: 15, second: 0, of: dayDate) {
                sunMoments.append(SunMoment(timeZdt: sunrise, zone: timeZone, event: .rise))
                sunMoments.append(SunMoment(timeZdt: sunset, zone: timeZone, event: .set))
            }
        }

        return try! Forecast(
            timestamp: timestamp ?? referenceDate,
            temperature: try TemperaturePeriod(moments: tempMoments),
            feelsLike: try TemperaturePeriod(moments: feelsMoments),
            dewPoint: try TemperaturePeriod(moments: dewMoments),
            sun: try SunPeriod(moments: sunMoments),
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
}
