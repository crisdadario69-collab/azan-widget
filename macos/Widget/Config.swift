import AppIntents
import WidgetKit

/// City picker shown in the widget's Edit Widget panel.
/// "خودکار" follows the device location (falling back to the nearest provincial capital).
enum CityChoice: String, AppEnum, CaseIterable {
    case auto
    case tehran, mashhad, isfahan, tabriz, shiraz, ahvaz, karaj, qom, kermanshah, urmia
    case rasht, zahedan, kerman, hamadan, arak, yazd, ardabil, bandarabbas, qazvin, zanjan
    case sanandaj, khorramabad, gorgan, sari, bushehr, birjand, bojnurd, ilam, shahrekord, yasuj
    case semnan

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "شهر")

    static var caseDisplayRepresentations: [CityChoice: DisplayRepresentation] = {
        var out: [CityChoice: DisplayRepresentation] = [.auto: DisplayRepresentation(title: "خودکار (نزدیک‌ترین)")]
        for city in Cities.all {
            if let choice = CityChoice(rawValue: city.id) {
                out[choice] = DisplayRepresentation(title: "\(city.fa)")
            }
        }
        return out
    }()
}

enum HijriChoice: Int, AppEnum, CaseIterable {
    case minusOne = -1
    case zero = 0
    case plusOne = 1

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "تنظیم تاریخ قمری (روز)")
    static var caseDisplayRepresentations: [HijriChoice: DisplayRepresentation] = [
        .minusOne: DisplayRepresentation(title: "−۱"),
        .zero: DisplayRepresentation(title: "۰"),
        .plusOne: DisplayRepresentation(title: "+۱"),
    ]
}

struct AzanConfigIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "ویجت اذان"
    static var description = IntentDescription("ساعت، اوقات شرعی و آب‌وهوا")

    @Parameter(title: "شهر", default: .auto)
    var city: CityChoice

    @Parameter(title: "شفافیت پس‌زمینه (٪)", default: 55, inclusiveRange: (0, 100))
    var opacity: Int

    @Parameter(title: "تنظیم تاریخ قمری (روز)", default: .zero)
    var hijri: HijriChoice

    var options: Options {
        Options(
            cityID: city == .auto ? nil : city.rawValue,
            opacity: max(0, min(100, opacity)),
            hijriOffset: hijri.rawValue
        )
    }
}

/// Tap the widget to cycle simple → detailed → 7-day forecast → simple.
/// The Android app reverts to the simple view 30 s after the last tap; the timeline does the same
/// by emitting a revert entry at `viewUntil`.
struct CycleViewIntent: AppIntent {
    static var title: LocalizedStringResource = "تغییر نما"
    static var description = IntentDescription("نمای ساده، کامل و پیش‌بینی هفت‌روزه")
    static var openAppWhenRun = false
    static var isDiscoverable = false

    func perform() async throws -> some IntentResult {
        let store = Store.shared
        let now = Date()
        let current: Int
        if store.view != 0, let until = store.viewUntil, now >= until {
            current = 0
        } else {
            current = store.view
        }
        let next = (current + 1) % 3
        store.view = next
        store.viewUntil = next == 0 ? nil : now.addingTimeInterval(30)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
