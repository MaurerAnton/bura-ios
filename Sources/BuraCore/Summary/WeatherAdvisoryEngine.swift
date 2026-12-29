// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public enum DewPointComfort: String, Equatable, Sendable {
    case dry
    case comfortable
    case slightlyHumid
    case humid
    case muggy
    case oppressive

    public var title: String {
        switch self {
        case .dry: return "Dry"
        case .comfortable: return "Comfortable"
        case .slightlyHumid: return "Slightly humid"
        case .humid: return "Humid"
        case .muggy: return "Muggy"
        case .oppressive: return "Oppressive"
        }
    }

    public var detail: String {
        switch self {
        case .dry: return "Dew point is below 10°C; air feels crisp and dry."
        case .comfortable: return "Dew point is 10–13°C; very comfortable conditions."
        case .slightlyHumid: return "Dew point is 13–16°C; pleasant to mildly humid."
        case .humid: return "Dew point is 16–19°C; noticeable moisture in the air."
        case .muggy: return "Dew point is 19–22°C; sticky and muggy feeling."
        case .oppressive: return "Dew point exceeds 22°C; oppressive moisture levels."
        }
    }
}

public func classifyDewPointComfort(_ dewPoint: Temperature) -> DewPointComfort {
    let c = dewPoint.convert(to: .degreesCelsius).value
    switch c {
    case ..<10.0: return .dry
    case ..<13.0: return .comfortable
    case ..<16.0: return .slightlyHumid
    case ..<19.0: return .humid
    case ..<22.0: return .muggy
    default: return .oppressive
    }
}

public enum PressureOutlook: String, Equatable, Sendable {
    case stormy
    case uneSettled
    case fair
    case stable
    case risingHigh
    case fallingLow

    public var headline: String {
        switch self {
        case .stormy: return "Stormy weather risk"
        case .uneSettled: return "Unsettled pressure"
        case .fair: return "Fair weather expected"
        case .stable: return "Stable conditions"
        case .risingHigh: return "Improving with rising pressure"
        case .fallingLow: return "Pressure dropping; weather may worsen"
        }
    }

    public var summary: String {
        switch self {
        case .stormy: return "Rapid pressure fall with falling values often precedes fronts and gusty winds."
        case .uneSettled: return "Pressure trend is uneven; expect variable cloud and possible showers."
        case .fair: return "Steady or gently rising high pressure typically brings calmer weather."
        case .stable: return "Barometric pressure is holding steady with minimal short-term change."
        case .risingHigh: return "Barometric pressure is rising briskly, indicating clearing skies."
        case .fallingLow: return "Barometric pressure is falling; rain showers or strong wind may follow."
        }
    }
}

public func classifyPressureOutlook(current: Pressure, trend: PressureTrend) -> PressureOutlook {
    let hpa = current.convert(to: .hectopascal).value
    switch trend {
    case .falling:
        return hpa < 1005 ? .stormy : .fallingLow
    case .rising:
        return hpa >= 1013 ? .risingHigh : .fair
    case .stable:
        return hpa >= 1015 ? .fair : (hpa < 1000 ? .uneSettled : .stable)
    }
}

public enum UvSafetyAdvice: String, Equatable, Sendable {
    case minimal
    case moderate
    case protective
    case strict
    case extreme

    public var title: String {
        switch self {
        case .minimal: return "Minimal protection needed"
        case .moderate: return "Seek shade during midday"
        case .protective: return "Sunscreen, hat, and sunglasses recommended"
        case .strict: return "Reduce midday sun exposure"
        case .extreme: return "Avoid direct sun during peak hours"
        }
    }

    public var guidance: String {
        switch self {
        case .minimal: return "Safe to spend time outdoors without special sun care."
        case .moderate: return "Apply SPF 30+ and wear sunglasses around midday."
        case .protective: return "Unprotected skin can burn quickly; use SPF 30+ and shade."
        case .strict: return "Very high UV: limit outdoor sun between 10 AM and 4 PM."
        case .extreme: return "Extreme UV: stay indoors or full protective gear required."
        }
    }
}

public func classifyUvSafetyAdvice(_ uv: UvIndex) -> UvSafetyAdvice {
    switch uv.risk {
    case .low: return .minimal
    case .moderate: return .moderate
    case .high: return .protective
    case .veryHigh: return .strict
    case .extreme: return .extreme
    }
}

public enum WindHazardAdvisory: String, Equatable, Sendable {
    case calm
    case breezy
    case windy
    case galeWarning
    case stormWarning

    public var title: String {
        switch self {
        case .calm: return "Calm winds"
        case .breezy: return "Breezy conditions"
        case .windy: return "Strong winds"
        case .galeWarning: return "Gale force wind advisory"
        case .stormWarning: return "Storm force winds"
        }
    }
}

public func classifyWindHazard(_ wind: WindSummary) -> WindHazardAdvisory {
    let maxBft = max(wind.windNow.speed.beaufort, wind.gustNow.beaufort)
    switch maxBft {
    case 0...2: return .calm
    case 3...4: return .breezy
    case 5...6: return .windy
    case 7...9: return .galeWarning
    default: return .stormWarning
    }
}

public struct WeatherAdvisoryItem: Equatable, Identifiable, Sendable {
    public let id: String
    public let category: String
    public let title: String
    public let detail: String
    public let severity: Int

    public init(id: String, category: String, title: String, detail: String, severity: Int) {
        self.id = id
        self.category = category
        self.title = title
        self.detail = detail
        self.severity = severity
    }
}

public struct WeatherAdvisorySet: Equatable, Sendable {
    public let items: [WeatherAdvisoryItem]
    public let dewPointComfort: DewPointComfort
    public let pressureOutlook: PressureOutlook
    public let uvSafety: UvSafetyAdvice
    public let windHazard: WindHazardAdvisory
    public let visibilityLabel: String
    public let feelsLikeNote: String
    public let clothingSummary: String

    public init(
        items: [WeatherAdvisoryItem],
        dewPointComfort: DewPointComfort,
        pressureOutlook: PressureOutlook,
        uvSafety: UvSafetyAdvice,
        windHazard: WindHazardAdvisory,
        visibilityLabel: String,
        feelsLikeNote: String,
        clothingSummary: String
    ) {
        self.items = items
        self.dewPointComfort = dewPointComfort
        self.pressureOutlook = pressureOutlook
        self.uvSafety = uvSafety
        self.windHazard = windHazard
        self.visibilityLabel = visibilityLabel
        self.feelsLikeNote = feelsLikeNote
        self.clothingSummary = clothingSummary
    }
}

public func buildWeatherAdvisories(from summary: SummarySuccess) -> WeatherAdvisorySet {
    let dewComfort = classifyDewPointComfort(summary.humidity.dewPointNow)
    let pressureOutlook = classifyPressureOutlook(current: summary.pressure.now, trend: summary.pressure.trend)
    let uvSafety = classifyUvSafetyAdvice(summary.uvIndex.now)
    let windHazard = classifyWindHazard(summary.wind)

    var items: [WeatherAdvisoryItem] = []

    if summary.uvIndex.now.value >= 3 {
        items.append(
            WeatherAdvisoryItem(
                id: "uv",
                category: "UV",
                title: uvSafety.title,
                detail: uvSafety.guidance,
                severity: summary.uvIndex.now.value >= 8 ? 3 : 2
            )
        )
    }

    if summary.wind.gustNow.beaufort >= 6 || summary.wind.windNow.speed.beaufort >= 6 {
        items.append(
            WeatherAdvisoryItem(
                id: "wind",
                category: "Wind",
                title: windHazard.title,
                detail: "Peak gusts reach \(WeatherFormatter.windSpeedString(summary.wind.gustNow)) from \(summary.wind.windNow.from.compass.rawValue).",
                severity: summary.wind.gustNow.beaufort >= 8 ? 3 : 2
            )
        )
    }

    if summary.precip.future.isSignificant {
        items.append(
            WeatherAdvisoryItem(
                id: "precip",
                category: "Precipitation",
                title: "Precipitation expected",
                detail: "Carry rain protection: upcoming precipitation totals \(summary.precip.future.shortDescription).",
                severity: 1
            )
        )
    }

    if summary.vis.now.descriptionText == .veryPoor || summary.vis.now.descriptionText == .poor {
        items.append(
            WeatherAdvisoryItem(
                id: "visibility",
                category: "Visibility",
                title: "Reduced visibility",
                detail: WeatherFormatter.visibilityDescriptionString(summary.vis.now.descriptionText),
                severity: 3
            )
        )
    }

    if summary.now.temp.convert(to: .degreesCelsius).value >= 30 || summary.now.temp.convert(to: .degreesCelsius).value <= 0 {
        let isHot = summary.now.temp.convert(to: .degreesCelsius).value >= 30
        items.append(
            WeatherAdvisoryItem(
                id: "temperature_extreme",
                category: "Temperature",
                title: isHot ? "High heat conditions" : "Freezing conditions",
                detail: isHot
                    ? "Hydrate frequently and limit strenuous outdoor activity."
                    : "Watch for frost, ice, and wind chill outdoors.",
                severity: 2
            )
        )
    }

    let clothing = computeClothingSummary(
        tempC: summary.now.temp.convert(to: .degreesCelsius).value,
        windMps: summary.wind.windNow.speed.metersPerSecond,
        hasPrecip: summary.precip.future.isSignificant
    )

    let feelsNote = WeatherFormatter.feelsLikeComparisonString(summary.feelsLike.vsActual)

    return WeatherAdvisorySet(
        items: items,
        dewPointComfort: dewComfort,
        pressureOutlook: pressureOutlook,
        uvSafety: uvSafety,
        windHazard: windHazard,
        visibilityLabel: WeatherFormatter.visibilityDescriptionString(summary.vis.now.descriptionText),
        feelsLikeNote: feelsNote,
        clothingSummary: clothing
    )
}

public func computeClothingSummary(tempC: Double, windMps: Double, hasPrecip: Bool) -> String {
    let effectiveTemp = tempC - (windMps > 3.0 ? (windMps - 3.0) * 0.5 : 0.0)
    var layers: String
    switch effectiveTemp {
    case 28...: layers = "Light breathable clothing and sun protection."
    case 20..<28: layers = "T-shirt or light long sleeves; comfortable for walking."
    case 12..<20: layers = "Light jacket or sweater recommended."
    case 5..<12: layers = "Warm jacket and long trousers."
    case -5..<5: layers = "Heavy winter coat, gloves, and warm layers."
    default: layers = "Insulated thermal coat, gloves, hat, and scarf."
    }
    if hasPrecip {
        layers += " Bring an umbrella or waterproof shell."
    }
    return layers
}

public enum PrecipitationUnitKind: Equatable, Sendable {
    case rain
    case showers
    case snow
    case mixed
    case none
}

public extension FuturePrecipitation {
    var isSignificant: Bool {
        switch self {
        case .inHours(_, let total):
            return total.value > 0
        case .onDay(_, let total):
            return total.value > 0
        case .none:
            return false
        }
    }

    var shortDescription: String {
        switch self {
        case .inHours(_, let total):
            return WeatherFormatter.precipitationString(total)
        case .onDay(_, let total):
            return WeatherFormatter.precipitationString(total)
        case .none(let days):
            return "none for \(days) days"
        }
    }
}

public struct PrecipitationBreakdown: Equatable {
    public let kind: PrecipitationUnitKind
    public let dominantLabel: String
    public let rainValue: Precipitation
    public let showersValue: Precipitation
    public let snowValue: Precipitation
    public let totalValue: Precipitation
    public let peakHour: Date?

    public init(
        kind: PrecipitationUnitKind,
        dominantLabel: String,
        rainValue: Precipitation,
        showersValue: Precipitation,
        snowValue: Precipitation,
        totalValue: Precipitation,
        peakHour: Date?
    ) {
        self.kind = kind
        self.dominantLabel = dominantLabel
        self.rainValue = rainValue
        self.showersValue = showersValue
        self.snowValue = snowValue
        self.totalValue = totalValue
        self.peakHour = peakHour
    }
}

public func computePrecipitationBreakdown(period: PrecipitationPeriod, unit: Precipitation.Unit) -> PrecipitationBreakdown {
    let converted = period.convert(to: unit)
    let totalMixed = converted.total
    let reduced = totalMixed.reduce()

    let kind: PrecipitationUnitKind
    let label: String
    if reduced is Rain {
        kind = .rain
        label = "Rain"
    } else if reduced is Showers {
        kind = .rain
        label = "Showers"
    } else if reduced is Snow {
        kind = .snow
        label = "Snow"
    } else if totalMixed.value <= 0 {
        kind = .none
        label = "Precipitation"
    } else {
        kind = .mixed
        label = "Precipitation"
    }

    let peak = converted.moments.max(by: { $0.precipitation.value < $1.precipitation.value })?.timeZdt
    return PrecipitationBreakdown(
        kind: kind,
        dominantLabel: label,
        rainValue: totalMixed.rain.convert(to: unit),
        showersValue: totalMixed.showers.convert(to: unit),
        snowValue: totalMixed.snow.convert(to: unit),
        totalValue: reduced,
        peakHour: peak
    )
}
