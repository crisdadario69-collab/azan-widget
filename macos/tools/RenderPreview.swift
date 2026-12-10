import AppKit
import SwiftUI

/// Renders the three widget views to PNG so the port can be compared with the Android layout
/// without installing the widget. Run with macos/render-preview.sh (developer-only tool).
@main
struct RenderPreview {
    static func main() {
        let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "/tmp/azan-preview"
        try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)

        let fontURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Fonts/NotoSansArabic.ttf")
        AzanFont.register(url: fontURL)

        let cal = AppCalendar.gregorian
        let now = Date()
        let today = cal.startOfDay(for: now)
        let yesterday = cal.date(byAdding: .day, value: -1, to: today)!
        let tomorrow = cal.date(byAdding: .day, value: 1, to: today)!

        func key(_ d: Date) -> Int { PrayerTable.key(d, calendar: cal) }

        let table = PrayerTable.parse("""

        #tehran|35.6892|51.3890
        \(key(yesterday)),325,413,712,1012,1032,1389,19,6
        \(key(today)),326,414,713,1011,1031,1388,20,6
        \(key(tomorrow)),327,414,713,1010,1030,1388,21,6
        """)!

        let data = LoadedData(
            source: Repo.Source(table: table, exact: false, city: Cities.tehran),
            cityName: "تهران",
            weather: WeatherData(code: 0, cur: 8, max: 12, min: 3, time: now),
            forecast: "\(key(today));0,12,3,10|1,13,4,5|2,11,2,20|61,10,1,35|80,9,0,60|71,7,-1,45|3,8,0,10"
        )

        let sizes: [(String, CGFloat, CGFloat, Int)] = [
            ("simple", 338, 158, 0),
            ("detailed", 338, 158, 1),
            ("forecast", 338, 158, 2),
        ]
        for (name, w, h, view) in sizes {
            let snapshot = Snapshot.build(date: now, options: Options(), data: data, view: view, calendar: cal)
            print("=== \(name) date=\(now) jalali=\(snapshot.jalali) clock=\(snapshot.clock) next=\(snapshot.nextTime) left=\(snapshot.nextLeft ?? "nil") hijri=\(snapshot.hijri)")
            print("    cells=\(snapshot.cells.map { $0.time + ($0.past ? "*" : "") }) forecast=\(snapshot.forecast.map { $0.label })")
            let content = AzanDesignView(snapshot: snapshot)
                .frame(width: w, height: h)
                .background(Color.black)
            let renderer = ImageRenderer(content: content)
            renderer.scale = 2
            guard let image = renderer.nsImage,
                  let tiff = image.tiffRepresentation,
                  let rep = NSBitmapImageRep(data: tiff),
                  let png = rep.representation(using: .png, properties: [:]) else {
                print("failed: \(name)")
                continue
            }
            let url = URL(fileURLWithPath: out).appendingPathComponent("\(name).png")
            try? png.write(to: url)
            print("wrote \(url.path)")
        }
    }
}
