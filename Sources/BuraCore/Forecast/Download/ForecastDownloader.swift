// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public protocol HTTPDataFetching {
    func fetchData(from url: URL, userAgent: String) async -> Data?
}

public final class URLSessionHTTPFetcher: HTTPDataFetching {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func fetchData(from url: URL, userAgent: String) async -> Data? {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 10
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return nil
            }
            return data
        } catch {
            return nil
        }
    }
}

public protocol InternetChecking {
    func hasInternet() -> Bool
}

public final class DefaultInternetChecker: InternetChecking {
    public init() {}
    public func hasInternet() -> Bool {
        true
    }
}

public final class ForecastDownloader {
    private let fetcher: HTTPDataFetching
    private let userAgent: String
    private let now: () -> Date

    public init(
        fetcher: HTTPDataFetching = URLSessionHTTPFetcher(),
        userAgent: String = "Bura-iOS/1.0.0",
        now: @escaping () -> Date = Date.init
    ) {
        self.fetcher = fetcher
        self.userAgent = userAgent
        self.now = now
    }

    public func download(location: Location) async -> Forecast? {
        let url = OpenMeteoForecastParser.buildForecastURL(
            latitude: location.coordinates.latitude,
            longitude: location.coordinates.longitude,
            timeZoneId: location.timeZone.identifier
        )
        guard let data = await fetcher.fetchData(from: url, userAgent: userAgent) else {
            return nil
        }
        return try? OpenMeteoForecastParser.parse(data: data, timeZone: location.timeZone, now: now())
    }
}

public enum UpdateFrequency: Equatable, Sendable {
    case regular
    case never

    public var expiresAfterSeconds: TimeInterval {
        switch self {
        case .regular: return 3600
        case .never: return .infinity
        }
    }
}

public final class ForecastRepository {
    private let cacher: ForecastCacher
    private let downloader: ForecastDownloader
    private let internetChecker: InternetChecking
    private let now: () -> Date
    private let lock = NSLock()

    public init(
        cacher: ForecastCacher,
        downloader: ForecastDownloader,
        internetChecker: InternetChecking = DefaultInternetChecker(),
        now: @escaping () -> Date = Date.init
    ) {
        self.cacher = cacher
        self.downloader = downloader
        self.internetChecker = internetChecker
        self.now = now
    }

    public func get(
        location: Location,
        units: Units,
        updateFrequency: UpdateFrequency = .regular
    ) async -> Forecast? {
        let cached = cacher.get(coords: location.coordinates)
        let result: Forecast?
        if shouldUpdate(cached: cached, updateFrequency: updateFrequency) {
            if let downloaded = await downloader.download(location: location) {
                cacher.save(coords: location.coordinates, forecast: downloaded)
                result = downloaded
            } else {
                result = cached.forecastOrNil
            }
        } else {
            result = cached.forecastOrNil
        }
        return result?.convert(to: units)
    }

    public func deleteCache(for coords: Coordinates) {
        cacher.delete(coords: coords)
    }

    private func shouldUpdate(cached: CachedForecast, updateFrequency: UpdateFrequency) -> Bool {
        if updateFrequency == .never { return false }
        switch cached {
        case .unsupportedFormat, .miss:
            return true
        case .hit(let forecast):
            let age = now().timeIntervalSince(forecast.timestamp)
            let oldEnough = age >= updateFrequency.expiresAfterSeconds
            return oldEnough && internetChecker.hasInternet()
        }
    }
}
