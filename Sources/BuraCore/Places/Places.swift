// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public struct Coordinates: Hashable, Codable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    public var id: String {
        "\(latitude);\(longitude)"
    }

    public static func fromId(_ id: String) -> Coordinates? {
        let parts = id.split(separator: ";")
        guard parts.count == 2,
              let lat = Double(parts[0]),
              let lon = Double(parts[1]) else {
            return nil
        }
        return Coordinates(latitude: lat, longitude: lon)
    }
}

public struct Location: Equatable, Hashable, Sendable {
    public let timeZone: TimeZone
    public let coordinates: Coordinates

    public init(timeZone: TimeZone, coordinates: Coordinates) {
        self.timeZone = timeZone
        self.coordinates = coordinates
    }
}

public struct Place: Equatable, Hashable, Codable, Sendable {
    public let name: String
    public let admin1: String?
    public let admin2: String?
    public let admin3: String?
    public let admin4: String?
    public let countryCode: String?
    public let countryName: String?
    public let latitude: Double
    public let longitude: Double
    public let timeZoneId: String

    public init(
        name: String,
        admin1: String? = nil,
        admin2: String? = nil,
        admin3: String? = nil,
        admin4: String? = nil,
        countryCode: String? = nil,
        countryName: String? = nil,
        location: Location
    ) {
        self.name = name
        self.admin1 = admin1
        self.admin2 = admin2
        self.admin3 = admin3
        self.admin4 = admin4
        self.countryCode = countryCode
        self.countryName = countryName
        self.latitude = location.coordinates.latitude
        self.longitude = location.coordinates.longitude
        self.timeZoneId = location.timeZone.identifier
    }

    public var location: Location {
        Location(
            timeZone: TimeZone(identifier: timeZoneId) ?? TimeZone(secondsFromGMT: 0)!,
            coordinates: Coordinates(latitude: latitude, longitude: longitude)
        )
    }

    public var subtitle: String {
        let parts = [admin1, countryName].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.joined(separator: ", ")
    }
}

public struct SavedPlace: Equatable, Sendable {
    public struct Conditions: Equatable, Sendable {
        public let temp: Temperature
        public let minTemp: Temperature
        public let maxTemp: Temperature
        public let condition: Condition

        public init(temp: Temperature, minTemp: Temperature, maxTemp: Temperature, condition: Condition) {
            self.temp = temp
            self.minTemp = minTemp
            self.maxTemp = maxTemp
            self.condition = condition
        }
    }

    public let place: Place
    public let time: Date
    public let timeZone: TimeZone
    public let selected: Bool
    public let conditions: Conditions?

    public init(place: Place, time: Date, timeZone: TimeZone, selected: Bool, conditions: Conditions?) {
        self.place = place
        self.time = time
        self.timeZone = timeZone
        self.selected = selected
        self.conditions = conditions
    }
}

public final class SavedPlacesRepository {
    private let root: URL
    private var memoryCache: [Place]?
    private let fm = FileManager.default

    public init(root: URL) {
        self.root = root
    }

    private func ensureDir() throws {
        if !fm.fileExists(atPath: root.path) {
            try fm.createDirectory(at: root, withIntermediateDirectories: true)
        }
    }

    public func savePlace(_ place: Place) throws {
        if getSavedPlace(coords: place.location.coordinates) != nil { return }
        try ensureDir()
        let file = root.appendingPathComponent(place.location.coordinates.id)
        let data = try JSONEncoder().encode(place)
        try data.write(to: file, options: .atomic)
        memoryCache?.insert(place, at: 0)
    }

    public func getSavedPlaces() -> [Place] {
        if let cached = memoryCache { return cached }
        guard let names = try? fm.contentsOfDirectory(atPath: root.path) else {
            memoryCache = []
            return []
        }
        let files = names.map { root.appendingPathComponent($0) }
        let sorted = files.sorted { a, b in
            let ma = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let mb = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return ma > mb
        }
        let places = sorted.compactMap { url -> Place? in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONDecoder().decode(Place.self, from: data)
        }
        memoryCache = places
        return places
    }

    public func getSavedPlace(coords: Coordinates) -> Place? {
        getSavedPlaces().first { $0.location.coordinates == coords }
    }

    public func deletePlace(_ place: Place) {
        let file = root.appendingPathComponent(place.location.coordinates.id)
        try? fm.removeItem(at: file)
        memoryCache?.removeAll { $0 == place }
    }

    public func invalidateMemoryCache() {
        memoryCache = nil
    }
}

public final class SelectedPlaceRepository {
    private let userDefaults: UserDefaults
    private let key = "bura_selected_place_v1"

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    public func getSelectedPlace() -> Place? {
        guard let data = userDefaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(Place.self, from: data)
    }

    public func selectPlace(_ place: Place) {
        if let data = try? JSONEncoder().encode(place) {
            userDefaults.set(data, forKey: key)
        }
    }

    public func clearSelection() {
        userDefaults.removeObject(forKey: key)
    }
}

public final class SelectPlace {
    private let savedRepo: SavedPlacesRepository
    private let selectedRepo: SelectedPlaceRepository

    public init(savedRepo: SavedPlacesRepository, selectedRepo: SelectedPlaceRepository) {
        self.savedRepo = savedRepo
        self.selectedRepo = selectedRepo
    }

    public func select(_ place: Place) throws {
        try savedRepo.savePlace(place)
        selectedRepo.selectPlace(place)
    }
}

public final class DeletePlace {
    private let savedRepo: SavedPlacesRepository
    private let cacher: ForecastCacher
    private let selectedRepo: SelectedPlaceRepository

    public init(savedRepo: SavedPlacesRepository, cacher: ForecastCacher, selectedRepo: SelectedPlaceRepository) {
        self.savedRepo = savedRepo
        self.cacher = cacher
        self.selectedRepo = selectedRepo
    }

    public func delete(_ place: Place) {
        savedRepo.deletePlace(place)
        cacher.delete(coords: place.location.coordinates)
        if selectedRepo.getSelectedPlace() == place {
            selectedRepo.clearSelection()
        }
    }
}

public struct SearchedPlace: Equatable, Hashable, Identifiable, Sendable {
    public var id: String { "\(name)|\(timeZoneId)|\(coordinates.id)" }
    public let name: String
    public let admin1: String?
    public let admin2: String?
    public let admin3: String?
    public let admin4: String?
    public let countryCode: String?
    public let countryName: String?
    public let coordinates: Coordinates
    public let timeZoneId: String

    public init(
        name: String,
        admin1: String? = nil,
        admin2: String? = nil,
        admin3: String? = nil,
        admin4: String? = nil,
        countryCode: String? = nil,
        countryName: String? = nil,
        coordinates: Coordinates,
        timeZoneId: String
    ) {
        self.name = name
        self.admin1 = admin1
        self.admin2 = admin2
        self.admin3 = admin3
        self.admin4 = admin4
        self.countryCode = countryCode
        self.countryName = countryName
        self.coordinates = coordinates
        self.timeZoneId = timeZoneId
    }

    public func toPlace(timeZoneOverride: TimeZone? = nil) -> Place? {
        let resolvedZone = timeZoneOverride ?? TimeZone(identifier: timeZoneId)
        guard let zone = resolvedZone else { return nil }
        return Place(
            name: name,
            admin1: admin1,
            admin2: admin2,
            admin3: admin3,
            admin4: admin4,
            countryCode: countryCode,
            countryName: countryName,
            location: Location(timeZone: zone, coordinates: coordinates)
        )
    }
}

public final class SearchPlacesService {
    private let fetcher: HTTPDataFetching
    private let userAgent: String

    public init(fetcher: HTTPDataFetching = URLSessionHTTPFetcher(), userAgent: String = "Bura-iOS/1.0.0") {
        self.fetcher = fetcher
        self.userAgent = userAgent
    }

    public func buildSearchURL(query: String, languageCode: String) -> URL {
        let encodedQuery = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        let encodedLang = languageCode.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? languageCode
        let raw = "https://geocoding-api.open-meteo.com/v1/search?name=\(encodedQuery)&count=100&language=\(encodedLang)&format=json"
        return URL(string: raw)!
    }

    public func search(query: String, languageCode: String = "en") async -> [SearchedPlace]? {
        let url = buildSearchURL(query: query, languageCode: languageCode)
        guard let data = await fetcher.fetchData(from: url, userAgent: userAgent) else {
            return nil
        }
        return parseSearchResponse(data: data)
    }

    public func parseSearchResponse(data: Data) -> [SearchedPlace]? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        guard let results = root["results"] as? [[String: Any]] else {
            return []
        }
        var places: [SearchedPlace] = []
        for item in results {
            guard let name = item["name"] as? String,
                  let tz = item["timezone"] as? String,
                  let lat = (item["latitude"] as? NSNumber)?.doubleValue,
                  let lon = (item["longitude"] as? NSNumber)?.doubleValue else {
                continue
            }
            places.append(
                SearchedPlace(
                    name: name,
                    admin1: item["admin1"] as? String,
                    admin2: item["admin2"] as? String,
                    admin3: item["admin3"] as? String,
                    admin4: item["admin4"] as? String,
                    countryCode: item["country_code"] as? String,
                    countryName: item["country"] as? String,
                    coordinates: Coordinates(latitude: lat, longitude: lon),
                    timeZoneId: tz
                )
            )
        }
        return places
    }
}

public final class GetSavedPlaces {
    private let selectedUnitsRepo: SelectedUnitsRepository
    private let selectedPlaceRepo: SelectedPlaceRepository
    private let savedPlacesRepo: SavedPlacesRepository
    private let forecastRepo: ForecastRepository

    public init(
        selectedUnitsRepo: SelectedUnitsRepository,
        selectedPlaceRepo: SelectedPlaceRepository,
        savedPlacesRepo: SavedPlacesRepository,
        forecastRepo: ForecastRepository
    ) {
        self.selectedUnitsRepo = selectedUnitsRepo
        self.selectedPlaceRepo = selectedPlaceRepo
        self.savedPlacesRepo = savedPlacesRepo
        self.forecastRepo = forecastRepo
    }

    public func invoke(now: Date) async -> [SavedPlace] {
        let selectedUnits = selectedUnitsRepo.getSelectedUnits()
        let selectedPlace = selectedPlaceRepo.getSelectedPlace()
        var result: [SavedPlace] = []
        for place in savedPlacesRepo.getSavedPlaces() {
            let forecast = await forecastRepo.get(
                location: place.location,
                units: selectedUnits,
                updateFrequency: .never
            )
            result.append(
                getSavedPlace(
                    now: now,
                    place: place,
                    selected: place == selectedPlace,
                    tempPeriod: forecast?.temperature,
                    condPeriod: forecast?.condition
                )
            )
        }
        return result
    }

    public func getSavedPlace(
        now: Date,
        place: Place,
        selected: Bool,
        tempPeriod: TemperaturePeriod?,
        condPeriod: ConditionPeriod?
    ) -> SavedPlace {
        makeSavedPlace(
            now: now,
            place: place,
            selected: selected,
            tempPeriod: tempPeriod,
            condPeriod: condPeriod
        )
    }
}

public func makeSavedPlace(
    now: Date,
    place: Place,
    selected: Bool,
    tempPeriod: TemperaturePeriod?,
    condPeriod: ConditionPeriod?
) -> SavedPlace {
    let location = place.location
    let dateAtPlace = now
    let dayKey = localDayKey(for: now, in: location.timeZone)
    let tempDay = tempPeriod?.dayPeriodOn(dayKey)
    let condDay = condPeriod?.dayPeriodOn(dayKey)

    var conditions: SavedPlace.Conditions? = nil
    if let tempDay, let condDay,
       let tempNow = tempPeriod?[now]?.temperature {
        let cond = condPeriod?[now]?.condition ?? condDay.day ?? condDay.night
        if let cond {
            conditions = SavedPlace.Conditions(
                temp: tempNow,
                minTemp: tempDay.minimum,
                maxTemp: tempDay.maximum,
                condition: cond
            )
        }
    }

    return SavedPlace(
        place: place,
        time: dateAtPlace,
        timeZone: location.timeZone,
        selected: selected,
        conditions: conditions
    )
}
