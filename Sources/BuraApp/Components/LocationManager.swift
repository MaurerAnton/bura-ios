// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import CoreLocation
import Combine

@MainActor
public final class LocationCoordinator: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published public var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published public var lastLocation: CLLocation? = nil
    @Published public var errorMessage: String? = nil
    @Published public var isLocating: Bool = false

    private let manager = CLLocationManager()
    private var completion: ((CLLocation?) -> Void)? = nil

    public override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        self.authorizationStatus = manager.authorizationStatus
    }

    public func requestCurrentLocation(completion: @escaping (CLLocation?) -> Void) {
        self.completion = completion
        self.errorMessage = nil
        self.isLocating = true

        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            self.isLocating = false
            self.errorMessage = "Location access is disabled. Enable it in Settings to use current location."
            completion(nil)
        @unknown default:
            self.isLocating = false
            completion(nil)
        }
    }

    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            if isLocating {
                manager.requestLocation()
            }
        } else if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted {
            let cb = completion
            completion = nil
            isLocating = false
            cb?(nil)
        }
    }

    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        lastLocation = loc
        isLocating = false
        let cb = completion
        completion = nil
        cb?(loc)
    }

    public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        isLocating = false
        errorMessage = error.localizedDescription
        let cb = completion
        completion = nil
        cb?(nil)
    }
}
