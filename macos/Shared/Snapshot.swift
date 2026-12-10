import Foundation

struct CellState {
    let time: String
    let past: Bool
    let isNext: Bool
}

struct ForecastDay {
    let label: String
    let code: Int
    let max: Int
    let min: Int
    /// nil when the source has no precipitation probability (rendered as "–")
    let rain: Int?
}

/// Everything one rendering of the widget needs. Built once per timeline entry,
/// mirroring Render.build() in WidgetProvider.kt.
struct Snapshot {
    let date: Date
    let view: Int
    let opacity: Int
    let clock: String
    let jalali: String
    let greg: String
    let hijri: String
    let hasTimes: Bool
    /// Index into the six prayers, or -1 when there is no upcoming time.
    let nextKind: Int
    let nextTime: String
    /// "h:mm" left until the next prayer (nil hides the line).
    let nextLeft: String?
    let cells: [CellState]
    let city: String
    let weather: WeatherData?
    let forecast: [ForecastDay]

    static func build(date: Date, options: Options, data: LoadedData, view: Int,
                      calendar: Calendar = AppCalendar.gregorian) -> Snapshot {
        let now = date
        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)!

        let comps = calendar.dateComponents([.hour, .minute], from: now)
        let clock = Fa.time((comps.hour ?? 0) * 60 + (comps.minute ?? 0))
        let jalali = Fa.jalaliText(now, calendar: calendar)
        let greg = Fa.gregText(now, calendar: calendar)

        var hijri = ""
        var hasTimes = false
        var nextKind = 3
        var nextTime = "--:--"
        var nextLeft: String?
        var cells = (0..<6).map { _ in CellState(time: "--:--", past: false, isNext: false) }

        if let source = data.source, let todayRow = source.table.row(today, calendar: calendar) {
            hasTimes = true
            let hijriDay = calendar.date(byAdding: .day, value: options.hijriOffset, to: today)!
            let hijriRow = source.table.row(hijriDay, calendar: calendar) ?? todayRow
            hijri = Fa.hijriText(day: hijriRow.hd, month: hijriRow.hm)

            // Find the next event among yesterday (after-midnight Midnight), today and tomorrow.
            var bestMs = Double.greatestFiniteMagnitude
            var bestKind = -1
            var bestIsToday = false
            let nowMs = now.timeIntervalSince1970 * 1000
            let days: [(DayRow?, Date, Bool)] = [
                (source.table.row(yesterday, calendar: calendar), yesterday, false),
                (todayRow, today, true),
                (source.table.row(tomorrow, calendar: calendar), tomorrow, false),
            ]
            for (row, base, isToday) in days {
                guard let row = row else { continue }
                let baseMs = base.timeIntervalSince1970 * 1000
                for k in 0..<6 {
                    let ms = baseMs + Double(row.t[k]) * 60_000
                    if ms > nowMs && ms < bestMs {
                        bestMs = ms
                        bestKind = k
                        bestIsToday = isToday
                    }
                }
            }

            if bestKind >= 0 {
                let nextDate = Date(timeIntervalSince1970: bestMs / 1000)
                let nc = calendar.dateComponents([.hour, .minute], from: nextDate)
                nextKind = bestKind
                nextTime = Fa.time((nc.hour ?? 0) * 60 + (nc.minute ?? 0))
                // Hours:minutes left, rounded up; redrawn at the start of every minute.
                let left = Int(((bestMs - nowMs) / 60_000).rounded(.up))
                nextLeft = Fa.digits(String(left / 60) + ":" + (left % 60 < 10 ? "0" : "") + String(left % 60))
            }

            var states = [CellState]()
            for k in 0..<6 {
                let ms = today.timeIntervalSince1970 * 1000 + Double(todayRow.t[k]) * 60_000
                states.append(CellState(
                    time: Fa.time(todayRow.t[k]),
                    past: ms <= nowMs,
                    isNext: bestIsToday && k == bestKind
                ))
            }
            cells = states
        }

        let weather: WeatherData? = {
            guard let w = data.weather, now.timeIntervalSince(w.time) < 24 * 3600 else { return nil }
            return w
        }()

        return Snapshot(
            date: now,
            view: view,
            opacity: options.opacity,
            clock: clock,
            jalali: jalali,
            greg: greg,
            hijri: hijri,
            hasTimes: hasTimes,
            nextKind: nextKind,
            nextTime: nextTime,
            nextLeft: nextLeft,
            cells: cells,
            city: data.cityName.isEmpty ? Cities.tehran.fa : data.cityName,
            weather: weather,
            forecast: buildForecast(raw: data.forecast, now: now, calendar: calendar)
        )
    }

    /// Parses "yyyymmdd;code,max,min,rain|..." and skips days that are already in the past.
    private static func buildForecast(raw: String, now: Date, calendar: Calendar) -> [ForecastDay] {
        var days = [ForecastDay]()
        let parts = raw.split(separator: ";", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return days }
        let entries = parts[1].split(separator: "|", omittingEmptySubsequences: false)
        var skip = 0
        if let first = Int(parts[0]) {
            var c = calendar.date(from: DateComponents(
                year: first / 10000, month: (first / 100) % 100, day: first % 100, hour: 12
            )) ?? now
            let todayKey = PrayerTable.key(now, calendar: calendar)
            while skip < entries.count && PrayerTable.key(c, calendar: calendar) < todayKey {
                c = calendar.date(byAdding: .day, value: 1, to: c) ?? c
                skip += 1
            }
        }

        let today = calendar.startOfDay(for: now)
        for i in 0..<7 {
            let index = i + skip
            guard index < entries.count else { break }
            let e = entries[index].split(separator: ",")
            guard e.count >= 4,
                  let code = Int(e[0]), let max = Int(e[1]), let min = Int(e[2]),
                  let rain = Int(e[3]) else { continue }
            let day = calendar.date(byAdding: .day, value: i, to: today) ?? today
            let label = i == 0 ? "امروز" : Fa.weekdayShort(day, calendar: calendar)
            days.append(ForecastDay(label: label, code: code, max: max, min: min, rain: rain < 0 ? nil : rain))
        }
        return days
    }

    /// Values used in the widget gallery and before the first real update.
    static var placeholder: Snapshot {
        let cal = AppCalendar.gregorian
        let now = Date()
        let key = PrayerTable.key(now, calendar: cal)
        let tomorrow = cal.date(byAdding: .day, value: 1, to: now) ?? now
        let key2 = PrayerTable.key(tomorrow, calendar: cal)
        let sample = PrayerTable.parse("""
        #sample|35.6892|51.389
        \(key),326,414,713,1011,1031,1388,20,6
        \(key2),327,414,713,1010,1030,1388,21,6
        """)
        let fake = Repo.Source(table: sample!, exact: false, city: Cities.tehran)
        let data = LoadedData(
            source: fake,
            cityName: "تهران",
            weather: WeatherData(code: 0, cur: 8, max: 12, min: 3, time: now),
            forecast: "\(key);0,12,3,10|1,13,4,5|2,11,2,20|3,10,1,35|61,9,0,60|71,7,-1,45|0,8,0,10"
        )
        return build(date: now, options: Options(), data: data, view: 0, calendar: cal)
    }
}
