import Foundation

/// One day of official times, as minutes after local 00:00:
/// t[0] Fajr, t[1] Sunrise, t[2] Dhuhr, t[3] Sunset, t[4] Maghrib, t[5] Midnight (>= 1440 when after 00:00).
/// hd/hm = Hijri day and month for that date, as given by the source.
struct DayRow {
    let t: [Int]
    let hd: Int
    let hm: Int
}

/// A stored table. File format (text):
///   #<name>|<lat>|<lon>
///   yyyymmdd,fajr,sunrise,dhuhr,sunset,maghrib,midnight,hijriDay,hijriMonth
/// Nothing is calculated here: values come straight from the AlAdhan API
/// (method 7 = Institute of Geophysics, University of Tehran; midnightMode 1 = Jafari).
struct PrayerTable {
    let lat: Double
    let lon: Double
    private let rows: [Int: DayRow]

    func row(_ date: Date, calendar: Calendar) -> DayRow? {
        rows[PrayerTable.key(date, calendar: calendar)]
    }

    var firstKey: Int { rows.keys.min() ?? 0 }
    var lastKey: Int { rows.keys.max() ?? 0 }
    var isEmpty: Bool { rows.isEmpty }

    static func key(_ date: Date, calendar: Calendar) -> Int {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return (c.year ?? 0) * 10000 + (c.month ?? 0) * 100 + (c.day ?? 0)
    }

    static func parse(_ text: String) -> PrayerTable? {
        var lat = 0.0
        var lon = 0.0
        var rows = [Int: DayRow]()
        rows.reserveCapacity(4200)
        text.enumerateLines { line, _ in
            if line.hasPrefix("#") {
                let p = line.dropFirst().split(separator: "|", omittingEmptySubsequences: false)
                if p.count >= 3 {
                    lat = Double(p[1]) ?? 0.0
                    lon = Double(p[2]) ?? 0.0
                }
            } else if !line.isEmpty {
                let p = line.split(separator: ",")
                guard p.count >= 9,
                      let k = Int(p[0].trimmingCharacters(in: .whitespaces)),
                      let hd = Int(p[7].trimmingCharacters(in: .whitespaces)),
                      let hm = Int(p[8].trimmingCharacters(in: .whitespaces)) else { return }
                var t = [Int]()
                for i in 1...6 {
                    guard let v = Int(p[i].trimmingCharacters(in: .whitespaces)) else { return }
                    t.append(v)
                }
                rows[k] = DayRow(t: t, hd: hd, hm: hm)
            }
        }
        return rows.isEmpty ? nil : PrayerTable(lat: lat, lon: lon, rows: rows)
    }

    static func parse(contentsOf url: URL) -> PrayerTable? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        return parse(text)
    }
}

/// Chooses which stored table to show: the exact-location download, or the nearest built-in city.
/// Mirrors app/src/main/java/ir/azanwidget/Table.kt (Repo).
enum Repo {
    struct Source {
        let table: PrayerTable
        let exact: Bool
        let city: City
    }

    private static var exactCache: PrayerTable?
    private static var exactStamp: Date?
    private static var bundleCache: [String: PrayerTable] = [:]

    static var exactFile: URL {
        Store.dataDirectory.appendingPathComponent("exact_table.txt")
    }

    static func exact() -> PrayerTable? {
        let url = exactFile
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        guard let modified = attrs?[.modificationDate] as? Date else {
            exactCache = nil
            exactStamp = nil
            return nil
        }
        if exactStamp == modified { return exactCache }
        exactCache = PrayerTable.parse(contentsOf: url)
        exactStamp = modified
        return exactCache
    }

    static func bundled(city: City) -> PrayerTable? {
        if let cached = bundleCache[city.id] { return cached }
        guard let url = Bundle.main.url(forResource: city.id, withExtension: "txt", subdirectory: "Tables")
            ?? Bundle.main.url(forResource: city.id, withExtension: "txt") else { return nil }
        let table = PrayerTable.parse(contentsOf: url)
        if let table = table { bundleCache[city.id] = table }
        return table
    }

    /// Resolves today's table.
    /// - Parameter fixed: when the user pinned a city in the widget settings, only its built-in table is used.
    static func source(date: Date, calendar: Calendar, location: (lat: Double, lon: Double)?, fixedCity: City?) -> Source? {
        let lat = location?.lat ?? Cities.tehran.lat
        let lon = location?.lon ?? Cities.tehran.lon
        let nearest = Cities.nearest(lat: lat, lon: lon)

        if let fixed = fixedCity {
            if let t = bundled(city: fixed), t.row(date, calendar: calendar) != nil {
                return Source(table: t, exact: false, city: fixed)
            }
        }

        let ex = exact()
        if let ex = ex, ex.row(date, calendar: calendar) != nil,
           (location == nil || fixedCity != nil || distance(lat1: lat, lon1: lon, lat2: ex.lat, lon2: ex.lon) < 20_000) {
            return Source(table: ex, exact: true, city: nearest)
        }
        if fixedCity == nil, let t = bundled(city: nearest), t.row(date, calendar: calendar) != nil {
            return Source(table: t, exact: false, city: nearest)
        }
        if let ex = ex, ex.row(date, calendar: calendar) != nil {
            return Source(table: ex, exact: true, city: nearest)
        }
        return nil
    }
}
