import Foundation

/// Options coming from the widget configuration (Edit Widget) or the app preview.
struct Options {
    /// nil = automatic (nearest to the device location, Tehran if unknown)
    var cityID: String?
    var opacity: Int = 55
    var hijriOffset: Int = 0
}

struct LoadedData {
    var source: Repo.Source?
    var cityName: String
    var weather: WeatherData?
    var forecast: String
}

/// Loads and refreshes everything the widget shows: exact tables, built-in city tables,
/// weather and the city label. Network work only happens when `allowNetwork` is true.
enum DataEngine {
    static func load(options: Options, allowNetwork: Bool) async -> LoadedData {
        let store = Store.shared
        let calendar = AppCalendar.gregorian
        let now = Date()
        let fixedCity = options.cityID.flatMap { Cities.byID($0) }

        var location = store.location
        if fixedCity == nil, allowNetwork {
            if let fix = await LocationProvider.shared.fix(timeout: 4) {
                let coord = (lat: fix.latitude, lon: fix.longitude)
                if let old = store.location, distance(lat1: coord.lat, lon1: coord.lon, lat2: old.lat, lon2: old.lon) > 20_000 {
                    store.lastDownloadAttempt = nil
                }
                store.location = coord
                location = coord
            }
        }

        if fixedCity == nil, allowNetwork, let loc = location {
            let exact = Repo.exact()
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
            let moving = distance(lat1: loc.lat, lon1: loc.lon, lat2: exact?.lat ?? loc.lat, lon2: exact?.lon ?? loc.lon) > 20_000
            let missing = exact == nil
                || exact?.row(now, calendar: calendar) == nil
                || exact?.row(tomorrow, calendar: calendar) == nil
            let attempt = store.lastDownloadAttempt
            // Retry at most every 30 minutes when a download failed.
            let cooledDown = attempt == nil || now.timeIntervalSince(attempt!) > 30 * 60
            if (missing || moving) && cooledDown {
                let year = calendar.component(.year, from: now)
                _ = await AlAdhan.download(lat: loc.lat, lon: loc.lon, years: [year, year + 1])
                store.lastDownloadAttempt = Date()
            }

            let oldPlace = store.placeLocation
            let placeStale = store.place.isEmpty
                || oldPlace == nil
                || distance(lat1: loc.lat, lon1: loc.lon, lat2: oldPlace!.lat, lon2: oldPlace!.lon) > 5_000
            if placeStale, let name = await Geocoder.cityName(lat: loc.lat, lon: loc.lon) {
                store.place = name
                store.placeLocation = loc
            }
        }

        if allowNetwork {
            let current = store.weather
            let stale = current == nil || now.timeIntervalSince(current!.time) > 25 * 60
            if stale {
                let coords: (lat: Double, lon: Double)
                if let fixed = fixedCity {
                    coords = (fixed.lat, fixed.lon)
                } else if let loc = location {
                    coords = loc
                } else {
                    coords = (Cities.tehran.lat, Cities.tehran.lon)
                }
                if let (weather, forecast) = try? await WeatherService.fetch(lat: coords.lat, lon: coords.lon) {
                    store.weather = weather
                    store.forecast = forecast
                }
            }
        }

        let source = Repo.source(date: now, calendar: calendar, location: location, fixedCity: fixedCity)
        let cityName: String
        if let fixed = fixedCity {
            cityName = fixed.fa
        } else if !store.place.isEmpty {
            cityName = store.place
        } else if let source = source {
            cityName = source.city.fa
        } else {
            cityName = Cities.tehran.fa
        }

        return LoadedData(
            source: source,
            cityName: cityName,
            weather: store.weather,
            forecast: store.forecast
        )
    }
}
