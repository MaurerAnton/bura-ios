// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import Combine

public enum SummaryState: Equatable {
    case initial
    case loading
    case success(SummarySuccess)
    case failedToDownload
    case outdated
    case noSelectedPlace
}

public struct SummarySuccess: Equatable {
    public let place: Place
    public let timeZone: TimeZone
    public let nowDate: Date
    public let now: NowSummary
    public let hourly: [HourSummary]
    public let daily: DailySummary
    public let precip: PrecipitationSummary
    public let uvIndex: UvIndexSummary
    public let wind: WindSummary
    public let pressure: PressureSummary
    public let humidity: HumiditySummary
    public let vis: VisibilitySummary
    public let sun: SunSummary
    public let feelsLike: FeelsLikeSummary
    public let units: Units

    public init(
        place: Place,
        timeZone: TimeZone,
        now: NowSummary,
        hourly: [HourSummary],
        daily: DailySummary,
        precip: PrecipitationSummary,
        uvIndex: UvIndexSummary,
        wind: WindSummary,
        pressure: PressureSummary,
        humidity: HumiditySummary,
        vis: VisibilitySummary,
        sun: SunSummary,
        feelsLike: FeelsLikeSummary,
        units: Units,
        nowDate: Date = Date()
    ) {
        self.place = place
        self.timeZone = timeZone
        self.nowDate = nowDate
        self.now = now
        self.hourly = hourly
        self.daily = daily
        self.precip = precip
        self.uvIndex = uvIndex
        self.wind = wind
        self.pressure = pressure
        self.humidity = humidity
        self.vis = vis
        self.sun = sun
        self.feelsLike = feelsLike
        self.units = units
    }
}

public struct DetailScreenData: Equatable {
    public let place: Place
    public let timeZone: TimeZone
    public let now: Date
    public let units: Units
    public let forecast: Forecast
    public let daily: DailySummary?
    public let nowSummary: NowSummary?
    public let feelsLikeSummary: FeelsLikeSummary?
    public let hourlySummary: [HourSummary]?
    public let precipSummary: PrecipitationSummary?
    public let uvSummary: UvIndexSummary?
    public let windSummary: WindSummary?
    public let pressureSummary: PressureSummary?
    public let humiditySummary: HumiditySummary?
    public let visibilitySummary: VisibilitySummary?
    public let sunSummary: SunSummary?

    public let temperatureGraphs: TemperatureGraphs?
    public let temperatureGraphSummaries: [TemperatureGraphSummary]?
    public let feelsLikeGraphs: FeelsLikeGraphs?
    public let popGraphs: PopGraphs?
    public let precipitationGraphs: PrecipitationGraphs?
    public let precipitationTotals: [PrecipitationTotal]?
    public let uvGraphs: UvGraphs?
    public let windGraphs: WindGraphs?
    public let pressureGraphs: PressureGraphs?
    public let humidityGraphs: HumidityGraphs?
    public let visibilityGraphs: VisibilityGraphs?
    public let sunArcDays: [SunArcDay]
}

public struct PlacePickerState: Equatable {
    public var loading: Bool = false
    public var query: String = ""
    public var active: Bool = false
    public var searchedPlaceToEdit: SearchedPlace? = nil
    public var results: PlacePickerResults? = nil

    public init() {}
}

public enum PlacePickerResults: Equatable {
    case savedPlaces([SavedPlace])
    case searchedPlaces(query: String, places: [SearchedPlace]?)
}

public enum PlacePickerServiceMode {
    case live
    case mock
}

@MainActor
public final class BuraAppViewModel: ObservableObject {
    @Published public var summaryState: SummaryState = .initial
    @Published public var detailData: DetailScreenData? = nil
    @Published public var units: Units
    @Published public var theme: ThemeMode
    @Published public var placePickerState: PlacePickerState = PlacePickerState()
    @Published public var errorReport: String? = nil
    @Published public var currentPlace: Place? = nil

    public let savedPlacesRepo: SavedPlacesRepository
    public let selectedPlaceRepo: SelectedPlaceRepository
    public let unitsRepo: SelectedUnitsRepository
    public let themeRepo: ThemeRepository
    public let forecastRepo: ForecastRepository
    public let searchService: SearchPlacesService
    public let nowProvider: () -> Date
    public let useMockMode: Bool

    public init(
        savedPlacesRepo: SavedPlacesRepository,
        selectedPlaceRepo: SelectedPlaceRepository,
        unitsRepo: SelectedUnitsRepository,
        themeRepo: ThemeRepository,
        forecastRepo: ForecastRepository,
        searchService: SearchPlacesService = SearchPlacesService(),
        nowProvider: @escaping () -> Date = Date.init,
        useMockMode: Bool = false
    ) {
        self.savedPlacesRepo = savedPlacesRepo
        self.selectedPlaceRepo = selectedPlaceRepo
        self.unitsRepo = unitsRepo
        self.themeRepo = themeRepo
        self.forecastRepo = forecastRepo
        self.searchService = searchService
        self.nowProvider = nowProvider
        self.useMockMode = useMockMode
        self.units = unitsRepo.getSelectedUnits()
        self.theme = themeRepo.getTheme()
        self.currentPlace = selectedPlaceRepo.getSelectedPlace()
    }

    public func bootstrapIfNeeded() async {
        if useMockMode {
            seedMockEnvironmentIfNeeded()
            await refreshAll()
            return
        }
        if selectedPlaceRepo.getSelectedPlace() == nil {
            if let first = savedPlacesRepo.getSavedPlaces().first {
                selectedPlaceRepo.selectPlace(first)
                currentPlace = first
            } else {
                let defaultPlace = MockWeatherGenerator.defaultPlace
                try? savedPlacesRepo.savePlace(defaultPlace)
                selectedPlaceRepo.selectPlace(defaultPlace)
                currentPlace = defaultPlace
            }
        }
        await refreshAll()
    }

    public func seedMockEnvironmentIfNeeded() {
        if selectedPlaceRepo.getSelectedPlace() == nil {
            for p in MockWeatherGenerator.samplePlaces {
                try? savedPlacesRepo.savePlace(p)
            }
            selectedPlaceRepo.selectPlace(MockWeatherGenerator.defaultPlace)
            currentPlace = MockWeatherGenerator.defaultPlace
        } else {
            currentPlace = selectedPlaceRepo.getSelectedPlace()
        }
    }

    public func refreshAll() async {
        summaryState = .loading
        guard let place = selectedPlaceRepo.getSelectedPlace() else {
            summaryState = .noSelectedPlace
            detailData = nil
            return
        }
        currentPlace = place
        units = unitsRepo.getSelectedUnits()
        let now = nowProvider()
        let zone = place.location.timeZone

        let forecast: Forecast?
        if useMockMode {
            forecast = MockWeatherGenerator.generateForecast(
                timeZone: zone,
                referenceDate: now,
                timestamp: now
            ).convert(to: units)
        } else {
            forecast = await forecastRepo.get(location: place.location, units: units)
            if forecast == nil {
                // Provide graceful offline fallback only when explicitly requested; default shows error like upstream.
                summaryState = .failedToDownload
                detailData = nil
                return
            }
        }

        guard let fc = forecast else {
            summaryState = .failedToDownload
            detailData = nil
            return
        }

        guard let nowSummary = getNowSummary(now: now, tempPeriod: fc.temperature, feelsPeriod: fc.feelsLike, condPeriod: fc.condition),
              let hourlySummary = getHourlySummary(now: now, tempPeriod: fc.temperature, popPeriod: fc.pop, condPeriod: fc.condition, sunPeriod: fc.sun),
              let dailySummary = getDailySummary(now: now, tempPeriod: fc.temperature, condPeriod: fc.condition, popPeriod: fc.pop),
              let precipSummary = getPrecipitationSummary(now: now, precipPeriod: fc.precipitation),
              let uvSummary = getUvIndexSummary(now: now, uvIndexPeriod: fc.uvIndex),
              let windSummary = getWindSummary(now: now, windPeriod: fc.wind, gustPeriod: fc.gust),
              let pressureSummary = getPressureSummary(now: now, pressurePeriod: fc.pressure),
              let humiditySummary = getHumiditySummary(now: now, humidityPeriod: fc.humidity, dewPointPeriod: fc.dewPoint),
              let visSummary = getVisibilitySummary(now: now, visPeriod: fc.visibility),
              let sunSummary = getSunSummary(now: now, sunPeriod: fc.sun, condPeriod: fc.condition),
              let feelsSummary = getFeelsLikeSummary(now: now, tempPeriod: fc.temperature, feelsPeriod: fc.feelsLike) else {
            summaryState = .outdated
            detailData = nil
            return
        }

        let success = SummarySuccess(
            place: place,
            timeZone: zone,
            now: nowSummary,
            hourly: hourlySummary,
            daily: dailySummary,
            precip: precipSummary,
            uvIndex: uvSummary,
            wind: windSummary,
            pressure: pressureSummary,
            humidity: humiditySummary,
            vis: visSummary,
            sun: sunSummary,
            feelsLike: feelsSummary,
            units: units,
            nowDate: now
        )

        detailData = DetailScreenData(
            place: place,
            timeZone: zone,
            now: now,
            units: units,
            forecast: fc,
            daily: dailySummary,
            nowSummary: nowSummary,
            feelsLikeSummary: feelsSummary,
            hourlySummary: hourlySummary,
            precipSummary: precipSummary,
            uvSummary: uvSummary,
            windSummary: windSummary,
            pressureSummary: pressureSummary,
            humiditySummary: humiditySummary,
            visibilitySummary: visSummary,
            sunSummary: sunSummary,
            temperatureGraphs: getTemperatureGraphs(now: now, tempPeriod: fc.temperature, condPeriod: fc.condition),
            temperatureGraphSummaries: getTemperatureGraphSummaries(now: now, tempPeriod: fc.temperature, feelsPeriod: fc.feelsLike, condPeriod: fc.condition),
            feelsLikeGraphs: getFeelsLikeGraphs(now: now, tempPeriod: fc.temperature, feelsPeriod: fc.feelsLike, condPeriod: fc.condition),
            popGraphs: getPopGraphs(now: now, popPeriod: fc.pop, conditionPeriod: fc.condition),
            precipitationGraphs: getPrecipitationGraphs(now: now, precipPeriod: fc.precipitation, condPeriod: fc.condition),
            precipitationTotals: getPrecipitationTotals(now: now, precipPeriod: fc.precipitation),
            uvGraphs: getUvGraphs(now: now, uvIndexPeriod: fc.uvIndex),
            windGraphs: getWindGraphs(now: now, windPeriod: fc.wind, gustPeriod: fc.gust, condPeriod: fc.condition),
            pressureGraphs: getPressureGraphs(now: now, pressurePeriod: fc.pressure),
            humidityGraphs: getHumidityGraphs(now: now, humidityPeriod: fc.humidity, dewPointPeriod: fc.dewPoint),
            visibilityGraphs: getVisibilityGraphs(now: now, visibilityPeriod: fc.visibility),
            sunArcDays: getSunArcDays(now: now, sunPeriod: fc.sun, condPeriod: fc.condition)
        )
        summaryState = .success(success)
    }

    // MARK: - Unit & Theme Actions

    public func setTemperatureUnit(_ unit: Temperature.Unit) {
        unitsRepo.selectTemperatureUnit(unit)
        units = unitsRepo.getSelectedUnits()
        Task { await refreshAll() }
    }

    public func setWindSpeedUnit(_ unit: WindSpeed.Unit) {
        unitsRepo.selectWindSpeedUnit(unit)
        units = unitsRepo.getSelectedUnits()
        Task { await refreshAll() }
    }

    public func setPrecipitationUnit(_ unit: Precipitation.Unit) {
        unitsRepo.selectMixedPrecipitationUnit(unit)
        unitsRepo.selectRainUnit(unit)
        unitsRepo.selectShowersUnit(unit)
        units = unitsRepo.getSelectedUnits()
        Task { await refreshAll() }
    }

    public func setSnowUnit(_ unit: Precipitation.Unit) {
        unitsRepo.selectSnowUnit(unit)
        units = unitsRepo.getSelectedUnits()
        Task { await refreshAll() }
    }

    public func setPressureUnit(_ unit: Pressure.Unit) {
        unitsRepo.selectPressureUnit(unit)
        units = unitsRepo.getSelectedUnits()
        Task { await refreshAll() }
    }

    public func setVisibilityUnit(_ unit: Visibility.Unit) {
        unitsRepo.selectVisibilityUnit(unit)
        units = unitsRepo.getSelectedUnits()
        Task { await refreshAll() }
    }

    public func setTheme(_ mode: ThemeMode) {
        themeRepo.setTheme(mode)
        theme = mode
    }

    // MARK: - Place Picker Actions

    public func setPlacePickerActive(_ active: Bool) async {
        if active {
            placePickerState.loading = true
            placePickerState.active = true
            placePickerState.query = ""
            let saved = await loadSavedPlaces(now: nowProvider())
            placePickerState.results = .savedPlaces(saved)
            placePickerState.loading = false
        } else {
            placePickerState.loading = false
            placePickerState.active = false
            placePickerState.query = selectedPlaceRepo.getSelectedPlace()?.name ?? ""
            placePickerState.results = nil
        }
    }

    public func setPlacePickerQuery(_ query: String) {
        placePickerState.query = query
    }

    public func loadSavedPlaces(now: Date) async -> [SavedPlace] {
        let saved = savedPlacesRepo.getSavedPlaces()
        let selected = selectedPlaceRepo.getSelectedPlace()
        var items: [SavedPlace] = []
        for place in saved {
            let fc = await forecastRepo.get(location: place.location, units: units, updateFrequency: .never)
            items.append(
                makeSavedPlace(
                    now: now,
                    place: place,
                    selected: place == selected,
                    tempPeriod: fc?.temperature,
                    condPeriod: fc?.condition
                )
            )
        }
        return items
    }

    public func searchPlaces() async {
        let trimmed = placePickerState.query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            let saved = await loadSavedPlaces(now: nowProvider())
            placePickerState.results = .savedPlaces(saved)
            return
        }
        placePickerState.loading = true
        let results: [SearchedPlace]?
        if useMockMode {
            let lower = trimmed.lowercased()
            results = MockWeatherGenerator.samplePlaces
                .filter { $0.name.lowercased().contains(lower) || $0.countryName?.lowercased().contains(lower) == true }
                .map {
                    SearchedPlace(
                        name: $0.name,
                        admin1: $0.admin1,
                        admin2: $0.admin2,
                        admin3: $0.admin3,
                        admin4: $0.admin4,
                        countryCode: $0.countryCode,
                        countryName: $0.countryName,
                        coordinates: $0.location.coordinates,
                        timeZoneId: $0.timeZoneId
                    )
                }
        } else {
            results = await searchService.search(query: trimmed, languageCode: "en")
        }
        placePickerState.loading = false
        placePickerState.results = .searchedPlaces(query: trimmed, places: results)
    }

    public func selectPlace(_ place: Place) async {
        try? savedPlacesRepo.savePlace(place)
        selectedPlaceRepo.selectPlace(place)
        currentPlace = place
        placePickerState.query = place.name
        placePickerState.active = false
        placePickerState.searchedPlaceToEdit = nil
        placePickerState.results = nil
        await refreshAll()
    }

    public func selectSearchedPlace(_ searched: SearchedPlace, timeZoneOverride: TimeZone? = nil) async {
        guard let place = searched.toPlace(timeZoneOverride: timeZoneOverride) else {
            placePickerState.searchedPlaceToEdit = searched
            return
        }
        await selectPlace(place)
    }

    public func cancelSearchedPlaceEdit() {
        placePickerState.searchedPlaceToEdit = nil
    }

    public func deletePlace(_ place: Place) async {
        placePickerState.loading = true
        savedPlacesRepo.deletePlace(place)
        forecastRepo.deleteCache(for: place.location.coordinates)
        if selectedPlaceRepo.getSelectedPlace() == place {
            if let next = savedPlacesRepo.getSavedPlaces().first {
                selectedPlaceRepo.selectPlace(next)
                currentPlace = next
                placePickerState.results = .savedPlaces(await loadSavedPlaces(now: nowProvider()))
                placePickerState.loading = false
                await refreshAll()
            } else {
                selectedPlaceRepo.clearSelection()
                currentPlace = nil
                placePickerState.loading = false
                await setPlacePickerActive(false)
                summaryState = .noSelectedPlace
            }
        } else {
            placePickerState.results = .savedPlaces(await loadSavedPlaces(now: nowProvider()))
            placePickerState.loading = false
        }
    }

    public func selectCurrentGPSPlace(latitude: Double, longitude: Double, timeZoneId: String? = nil) async {
        let tz = timeZoneId.flatMap(TimeZone.init(identifier:)) ?? TimeZone.current
        let coords = Coordinates(latitude: (latitude * 100).rounded() / 100, longitude: (longitude * 100).rounded() / 100)
        let place = Place(
            name: "Current Location",
            admin1: nil,
            countryName: nil,
            location: Location(timeZone: tz, coordinates: coords)
        )
        await selectPlace(place)
    }
}
