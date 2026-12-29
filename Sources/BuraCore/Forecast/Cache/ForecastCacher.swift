// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public enum CachedForecast: Equatable {
    case hit(Forecast)
    case miss
    case unsupportedFormat

    public var forecastOrNil: Forecast? {
        if case .hit(let f) = self { return f }
        return nil
    }
}

public final class ForecastCacher {
    private let root: URL
    private var memoryCache: [String: Forecast] = [:]
    private let queue = DispatchQueue(label: "com.maureranton.bura.forecastCache")

    public init(root: URL) {
        self.root = root
    }

    public func get(coords: Coordinates) -> CachedForecast {
        if let hit = memoryCache[coords.id] {
            return .hit(hit)
        }
        let file = root.appendingPathComponent(coords.id)
        guard FileManager.default.fileExists(atPath: file.path),
              let data = try? Data(contentsOf: file) else {
            return .miss
        }
        guard let forecast = try? ForecastCacheCodec.decodeForecastData(data) else {
            return .unsupportedFormat
        }
        memoryCache[coords.id] = forecast
        return .hit(forecast)
    }

    public func save(coords: Coordinates, forecast: Forecast) {
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        if let data = try? ForecastCacheCodec.encodeForecastData(forecast) {
            let file = root.appendingPathComponent(coords.id)
            try? data.write(to: file, options: .atomic)
        }
        memoryCache[coords.id] = forecast
    }

    public func delete(coords: Coordinates) {
        let file = root.appendingPathComponent(coords.id)
        try? FileManager.default.removeItem(at: file)
        memoryCache.removeValue(forKey: coords.id)
    }

    public func clearMemory() {
        memoryCache.removeAll()
    }
}
