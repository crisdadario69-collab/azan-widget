import SwiftUI
import WidgetKit

struct AzanEntry: TimelineEntry {
    let date: Date
    let snapshot: Snapshot
}

struct AzanProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> AzanEntry {
        AzanEntry(date: Date(), snapshot: .placeholder)
    }

    func snapshot(for configuration: AzanConfigIntent, in context: Context) async -> AzanEntry {
        let options = configuration.options
        let data = await DataEngine.load(options: options, allowNetwork: false)
        let now = Date()
        return AzanEntry(
            date: now,
            snapshot: Snapshot.build(date: now, options: options, data: data, view: Store.shared.view)
        )
    }

    func timeline(for configuration: AzanConfigIntent, in context: Context) async -> Timeline<AzanEntry> {
        let store = Store.shared
        let now = Date()
        if store.view != 0, let until = store.viewUntil, now >= until {
            store.view = 0
            store.viewUntil = nil
        }

        let options = configuration.options
        let data = await DataEngine.load(options: options, allowNetwork: true)
        let calendar = AppCalendar.gregorian

        func entry(at date: Date) -> AzanEntry {
            var view = store.view
            if view != 0, let until = store.viewUntil, date >= until { view = 0 }
            return AzanEntry(
                date: date,
                snapshot: Snapshot.build(date: date, options: options, data: data, view: view, calendar: calendar)
            )
        }

        // Redraw at the start of every minute for the clock and the countdown (Android alarms at :05).
        let second = calendar.component(.second, from: now)
        let firstMinute = now.addingTimeInterval(Double(65 - second))
        var dates = (0..<30).map { firstMinute.addingTimeInterval(Double($0) * 60) }

        // One extra entry when a tapped-in view falls back to the simple view.
        if let until = store.viewUntil, until > now, until < (dates.last ?? now) {
            dates.append(until)
            dates.sort()
        }

        var entries = [entry(at: now)]
        entries.append(contentsOf: dates.map { entry(at: $0) })

        let end = dates.last ?? now.addingTimeInterval(30 * 60)
        return Timeline(entries: entries, policy: .after(end))
    }
}

struct AzanEntryView: View {
    let entry: AzanEntry

    var body: some View {
        Button(intent: CycleViewIntent()) {
            AzanDesignView(snapshot: entry.snapshot)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .containerBackground(for: .widget) { Color.clear }
    }
}

struct AzanWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: "AzanWidget",
            intent: AzanConfigIntent.self,
            provider: AzanProvider()
        ) { entry in
            AzanEntryView(entry: entry)
        }
        .configurationDisplayName("ویجت اذان")
        .description("ساعت، اوقات شرعی و آب‌وهوا")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

@main
struct AzanWidgetBundle: WidgetBundle {
    var body: some Widget {
        AzanWidget()
    }
}
