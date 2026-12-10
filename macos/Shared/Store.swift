import Foundation

struct WeatherData {
    let code: Int
    let cur: Int
    let max: Int
    let min: Int
    let time: Date
}

/// Persistence inside the process's own sandbox container.
/// The app and the widget each own their copy; the widget is self-sufficient (see DataEngine).
final class Store {
    static let shared = Store()

    private let defaults = UserDefaults.standard

    private enum Key {
        static let view = "view"
        static let viewUntil = "viewUntil"
        static let forecast = "forecast"
        static let lat = "lat"
        static let lon = "lon"
        static let place = "place"
        static let placeLat = "placeLat"
        static let placeLon = "placeLon"
        static let wTime = "wTime"
        static let wCode = "wCode"
        static let wCur = "wCur"
        static let wMax = "wMax"
        static let wMin = "wMin"
        static let dlAttempt = "dlAttempt"
    }

    static var dataDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("AzanWidget", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// 0 = simple, 1 = detailed, 2 = 7-day forecast
    var view: Int {
        get { defaults.integer(forKey: Key.view) }
        set { defaults.set(newValue, forKey: Key.view); defaults.synchronize() }
    }

    /// When a tapped-in view returns to the simple view (Android uses a 30 s job).
    var viewUntil: Date? {
        get {
            let t = defaults.double(forKey: Key.viewUntil)
            return t > 0 ? Date(timeIntervalSince1970: t) : nil
        }
        set {
            defaults.set(newValue?.timeIntervalSince1970 ?? 0, forKey: Key.viewUntil)
            defaults.synchronize()
        }
    }

    /// "yyyymmdd;code,max,min,rain%|code,max,min,rain%|..." (first day's date, then one entry per day)
    var forecast: String {
        get { defaults.string(forKey: Key.forecast) ?? "" }
        set { defaults.set(newValue, forKey: Key.forecast) }
    }

    var location: (lat: Double, lon: Double)? {
        get {
            guard defaults.object(forKey: Key.lat) != nil,
                  let lat = Double(defaults.string(forKey: Key.lat) ?? ""),
                  let lon = Double(defaults.string(forKey: Key.lon) ?? "") else { return nil }
            return (lat, lon)
        }
        set {
            guard let newValue = newValue else { return }
            defaults.set(String(newValue.lat), forKey: Key.lat)
            defaults.set(String(newValue.lon), forKey: Key.lon)
        }
    }

    var place: String {
        get { defaults.string(forKey: Key.place) ?? "" }
        set { defaults.set(newValue, forKey: Key.place) }
    }

    var placeLocation: (lat: Double, lon: Double)? {
        get {
            guard defaults.object(forKey: Key.placeLat) != nil,
                  let lat = Double(defaults.string(forKey: Key.placeLat) ?? ""),
                  let lon = Double(defaults.string(forKey: Key.placeLon) ?? "") else { return nil }
            return (lat, lon)
        }
        set {
            guard let newValue = newValue else { return }
            defaults.set(String(newValue.lat), forKey: Key.placeLat)
            defaults.set(String(newValue.lon), forKey: Key.placeLon)
        }
    }

    var weather: WeatherData? {
        get {
            let t = defaults.double(forKey: Key.wTime)
            guard t > 0 else { return nil }
            return WeatherData(
                code: defaults.integer(forKey: Key.wCode),
                cur: defaults.integer(forKey: Key.wCur),
                max: defaults.integer(forKey: Key.wMax),
                min: defaults.integer(forKey: Key.wMin),
                time: Date(timeIntervalSince1970: t)
            )
        }
        set {
            guard let w = newValue else { return }
            defaults.set(w.code, forKey: Key.wCode)
            defaults.set(w.cur, forKey: Key.wCur)
            defaults.set(w.max, forKey: Key.wMax)
            defaults.set(w.min, forKey: Key.wMin)
            defaults.set(w.time.timeIntervalSince1970, forKey: Key.wTime)
        }
    }

    var lastDownloadAttempt: Date? {
        get {
            let t = defaults.double(forKey: Key.dlAttempt)
            return t > 0 ? Date(timeIntervalSince1970: t) : nil
        }
        set {
            defaults.set(newValue?.timeIntervalSince1970 ?? 0, forKey: Key.dlAttempt)
            defaults.synchronize()
        }
    }
}
