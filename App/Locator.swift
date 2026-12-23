import CoreLocation

/// Asks for the place once, only when the person presses the button.
@MainActor
final class Locator: NSObject, @preconcurrency CLLocationManagerDelegate {
    enum Problem: Error { case denied, failed }

    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<CLLocation, Error>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func place() async throws -> Place {
        guard waiting == nil else { throw Problem.failed }
        let l: CLLocation = try await withCheckedThrowingContinuation { c in
            waiting = c
            ask()
        }
        let name = try? await CLGeocoder().reverseGeocodeLocation(l, preferredLocale: Locale(identifier: "ru_RU")).first?.locality
        return Place(name: name ?? "Моё место", latitude: l.coordinate.latitude, longitude: l.coordinate.longitude)
    }

    private func ask() {
        guard waiting != nil else { return }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: finish(.failure(Problem.denied))
        default: manager.requestLocation()
        }
    }

    private func finish(_ r: Result<CLLocation, Error>) {
        waiting?.resume(with: r)
        waiting = nil
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus != .notDetermined { ask() }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let l = locations.last { finish(.success(l)) }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { finish(.failure(Problem.failed)) }
}
