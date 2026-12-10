import CoreLocation
import Foundation

/// Location is only used best-effort. Widget extensions cannot show a permission prompt,
/// so if the containing app has never been granted location access the widget simply uses
/// the city chosen in its settings (default: Tehran).
@MainActor
final class LocationProvider: NSObject, @preconcurrency CLLocationManagerDelegate {
    static let shared = LocationProvider()

    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocationCoordinate2D?, Never>?
    private var timer: DispatchWorkItem?

    override init() {
        super.init()
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.delegate = self
    }

    var authorizationStatus: CLAuthorizationStatus { manager.authorizationStatus }

    func requestAuthorization() {
        manager.requestWhenInUseAuthorization()
    }

    func fix(timeout: TimeInterval = 4) async -> CLLocationCoordinate2D? {
        if let last = manager.location, abs(last.timestamp.timeIntervalSinceNow) < 600 {
            return last.coordinate
        }
        switch manager.authorizationStatus {
        case .authorized, .authorizedAlways:
            break
        default:
            return manager.location?.coordinate
        }
        if continuation != nil {
            return manager.location?.coordinate
        }
        return await withCheckedContinuation { cont in
            continuation = cont
            manager.requestLocation()
            let work = DispatchWorkItem { [weak self] in
                self?.finish(self?.manager.location?.coordinate)
            }
            timer = work
            DispatchQueue.main.asyncAfter(deadline: .now() + timeout, execute: work)
        }
    }

    private func finish(_ coordinate: CLLocationCoordinate2D?) {
        timer?.cancel()
        timer = nil
        continuation?.resume(returning: coordinate)
        continuation = nil
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        finish(locations.last?.coordinate)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finish(manager.location?.coordinate)
    }
}

enum Geocoder {
    static func cityName(lat: Double, lon: Double) async -> String? {
        let geocoder = CLGeocoder()
        let locale = Locale(identifier: "fa_IR")
        guard let placemarks = try? await geocoder.reverseGeocodeLocation(
            CLLocation(latitude: lat, longitude: lon),
            preferredLocale: locale
        ) else { return nil }
        guard let p = placemarks.first else { return nil }
        return p.locality ?? p.subAdministrativeArea ?? p.administrativeArea
    }
}
