import AppKit
import CoreLocation
import SwiftUI

@main
struct AzanWidgetMacApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .windowResizability(.contentSize)
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var data: LoadedData?
    @Published var loading = false
    @Published var locationStatus: CLAuthorizationStatus = LocationProvider.shared.authorizationStatus

    init() {
        Task { await refresh() }
    }

    func refresh() async {
        loading = true
        let options = Options()
        let loaded = await DataEngine.load(options: options, allowNetwork: true)
        data = loaded
        locationStatus = LocationProvider.shared.authorizationStatus
        loading = false
    }

    func askLocation() {
        LocationProvider.shared.requestAuthorization()
        // The prompt is asynchronous; poll briefly so the status line catches up.
        Task {
            for _ in 0..<20 {
                try? await Task.sleep(nanoseconds: 500_000_000)
                let status = LocationProvider.shared.authorizationStatus
                if status != .notDetermined {
                    locationStatus = status
                    await refresh()
                    return
                }
            }
            locationStatus = LocationProvider.shared.authorizationStatus
        }
    }

    var locationLabel: String {
        switch locationStatus {
        case .authorized, .authorizedAlways: return "مجاز"
        case .denied: return "رد شده"
        case .restricted: return "محدود"
        default: return "بدون دسترسی"
        }
    }

    var statusText: String {
        guard let data = data else { return "در حال بارگذاری…" }
        var lines = [String]()
        if let source = data.source {
            let years = Fa.digits(String(source.table.firstKey / 10000)) + "–"
                + Fa.digits(String(source.table.lastKey / 10000))
            if source.exact {
                lines.append("اوقات شرعی: جدول دقیق برای موقعیت شما (\(years))")
            } else {
                lines.append("اوقات شرعی: جدول داخلی \(source.city.fa) (\(years))")
            }
        } else {
            lines.append("اوقات شرعی: جدولی برای امروز پیدا نشد.")
        }
        lines.append("موقعیت: \(locationLabel)")
        if let w = data.weather {
            let c = AppCalendar.gregorian
            let comps = c.dateComponents([.hour, .minute], from: w.time)
            lines.append("آخرین به‌روزرسانی هوا: " + Fa.time((comps.hour ?? 0) * 60 + (comps.minute ?? 0)))
        }
        lines.append("منبع اوقات: AlAdhan (روش مؤسسه ژئوفیزیک) · منبع هوا: Open-Meteo")
        return lines.joined(separator: "\n")
    }
}

struct ContentView: View {
    @StateObject private var model = AppModel()
    @State private var previewView = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("ویجت اذان")
                        .font(AzanFont.bold(24))
                        .foregroundStyle(.white)
                    Text("ساعت، اوقات شرعی (مؤسسه ژئوفیزیک دانشگاه تهران) و آب‌وهوا — برای میزکار مک")
                        .font(AzanFont.regular(13))
                        .foregroundStyle(.white.opacity(0.7))
                }

                preview

                HStack(spacing: 10) {
                    Button("اجازه دسترسی به موقعیت") { model.askLocation() }
                    Button("به‌روزرسانی") { Task { await model.refresh() } }
                    if model.loading { ProgressView().controlSize(.small) }
                    Spacer()
                }

                Text(model.statusText)
                    .font(AzanFont.regular(12))
                    .foregroundStyle(.white.opacity(0.75))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Divider().overlay(.white.opacity(0.15))

                VStack(alignment: .leading, spacing: 8) {
                    Text("افزودن ویجت به میزکار")
                        .font(AzanFont.bold(15))
                        .foregroundStyle(.white)
                    step(1, "روی میزکار راست‌کلیک کنید و «Edit Widgets» را انتخاب کنید.")
                    step(2, "در جست‌وجو «ویجت اذان» را بنویسید و ویجت متوسط را اضافه کنید.")
                    step(3, "برای تغییر شهر، شفافیت یا تاریخ قمری، روی ویجت راست‌کلیک کنید و «Edit Widget» را بزنید.")
                    step(4, "برای دیدن نمای کامل و پیش‌بینی هفت‌روزه، روی ویجت کلیک کنید؛ پس از ۳۰ ثانیه به نمای ساده برمی‌گردد.")
                }

                Text("اگر مک هنگام باز کردن برنامه هشدار داد، در Finder روی آن راست‌کلیک و Open را انتخاب کنید.")
                    .font(AzanFont.regular(11))
                    .foregroundStyle(.white.opacity(0.55))
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, .rightToLeft)
        }
        .frame(width: 430, height: 680)
        .defaultScrollAnchor(.top)
        .background(
            LinearGradient(
                colors: [Color(argb: 0xFF181428), Color(argb: 0xFF0C0A18)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .preferredColorScheme(.dark)
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("", selection: $previewView) {
                Text("ساده").tag(0)
                Text("کامل").tag(1)
                Text("هفت‌روزه").tag(2)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            TimelineView(.periodic(from: .now, by: 30)) { context in
                Group {
                    if let data = model.data {
                        AzanDesignView(snapshot: Snapshot.build(
                            date: context.date,
                            options: Options(),
                            data: data,
                            view: previewView
                        ))
                    } else {
                        Color.clear
                    }
                }
                .frame(width: 338, height: 158)
            }
            .frame(width: 338, height: 158)
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .circular)
                    .fill(LinearGradient(
                        colors: [Color(argb: 0xFF3B3560), Color(argb: 0xFF1B1830)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
            )
        }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(Fa.num(n))
                .font(AzanFont.bold(12))
                .foregroundStyle(.white.opacity(0.9))
                .frame(width: 18, height: 18)
                .background(Circle().fill(.white.opacity(0.14)))
            Text(text)
                .font(AzanFont.regular(13))
                .foregroundStyle(.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
