import Foundation

/// Downloads official times for the exact location from AlAdhan
/// (method 7 = Institute of Geophysics, University of Tehran; Jafari midnight),
/// and stores them in the same text format as the Android app's exact table.
/// The widget shows these values; it never computes prayer times itself.
enum AlAdhan {
    private static let base = "https://api.aladhan.com/v1/calendar/"

    /// Downloads the current and next calendar year. Returns the stored table.
    static func download(lat: Double, lon: Double, years: [Int]) async -> PrayerTable? {
        var lines = ["#exact|\(lat)|\(lon)"]

        // One request per year, in parallel: a widget timeline has a limited time budget.
        let fetched = await withTaskGroup(of: (Int, [String]?).self) { group -> [Int: [String]] in
            for year in years {
                group.addTask { (year, await fetchYear(year: year, lat: lat, lon: lon)) }
            }
            var results = [Int: [String]]()
            for await (year, rows) in group {
                if let rows = rows { results[year] = rows }
            }
            return results
        }
        for year in years {
            if let rows = fetched[year] { lines.append(contentsOf: rows) }
        }
        guard lines.count > 1 else { return nil }

        let table = PrayerTable.parse(lines.joined(separator: "\n"))
        let url = Repo.exactFile
        try? lines.joined(separator: "\n").appending("\n").write(to: url, atomically: true, encoding: .utf8)
        return table
    }

    private static func fetchYear(year: Int, lat: Double, lon: Double) async -> [String]? {
        var components = URLComponents(string: "\(base)\(year)")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", lat)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", lon)),
            URLQueryItem(name: "method", value: "7"),
            URLQueryItem(name: "midnightMode", value: "1"),
            URLQueryItem(name: "timezonestring", value: TimeZone.current.identifier),
        ]
        guard let url = components.url else { return nil }

        guard let data = try? await HTTP.get(url, timeout: 25),
              let object = try? JSONSerialization.jsonObject(with: data),
              let root = object as? [String: Any],
              let payload = root["data"] else { return nil }

        var days = [[String: Any]]()
        if let byMonth = payload as? [String: Any] {
            for m in 1...12 {
                if let arr = byMonth[String(m)] as? [[String: Any]] { days.append(contentsOf: arr) }
            }
        } else if let arr = payload as? [[String: Any]] {
            days = arr
        }
        guard days.count >= 300 else { return nil }
        return days.compactMap(row)
    }

    private static func row(_ day: [String: Any]) -> String? {
        guard let timings = day["timings"] as? [String: Any],
              let date = day["date"] as? [String: Any],
              let gregorian = date["gregorian"] as? [String: Any],
              let gregDate = gregorian["date"] as? String else { return nil }

        func mins(_ key: String) -> Int? {
            guard let raw = timings[key] as? String,
                  let first = raw.split(separator: " ").first else { return nil }
            let parts = first.split(separator: ":")
            guard parts.count >= 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return nil }
            return h * 60 + m
        }

        guard var midnight = mins("Midnight"),
              let fajr = mins("Fajr"), let sunrise = mins("Sunrise"), let dhuhr = mins("Dhuhr"),
              let sunset = mins("Sunset"), let maghrib = mins("Maghrib") else { return nil }
        if midnight < 720 { midnight += 1440 }

        let g = gregDate.split(separator: "-") // DD-MM-YYYY
        guard g.count == 3, let dd = Int(g[0]), let mm = Int(g[1]), let yyyy = Int(g[2]) else { return nil }
        let key = yyyy * 10000 + mm * 100 + dd
        guard let hijri = date["hijri"] as? [String: Any],
              let hd = Int(hijri["day"] as? String ?? ""),
              let month = hijri["month"] as? [String: Any],
              let hm = month["number"] as? Int else { return nil }

        return "\(key),\(fajr),\(sunrise),\(dhuhr),\(sunset),\(maghrib),\(midnight),\(hd),\(hm)"
    }
}
