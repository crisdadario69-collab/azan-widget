import SwiftUI

/// Fixed design space copied from the Android 4×2 widget (250×110 dp). Everything is laid out in
/// this space and then multiplied by the scale that fits the macOS medium widget, so proportions,
/// colours and spacing stay identical.
enum Design {
    /// The Android 4×2 cell is about 340×150 dp on a phone launcher — the same nominal size as
    /// the macOS medium widget (338×158 pt), so the design is kept at 1 dp ≈ 1 pt.
    static let width: CGFloat = 340
    static let height: CGFloat = 150
    static let dim = Color.white.opacity(0.4)
    static let red = Color(argb: 0xFFF87171)
    static let blue = Color(argb: 0xFF60A5FA)
    static let rain = Color(argb: 0xFF93C5FD)
}

struct AzanDesignView: View {
    let snapshot: Snapshot

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width / Design.width, geo.size.height / Design.height)
            ZStack {
                GlassBackground(opacity: snapshot.opacity, scale: max(s, 0.01))
                Group {
                    switch snapshot.view {
                    case 1: DetailedView(snapshot: snapshot, s: s)
                    case 2: ForecastView(snapshot: snapshot, s: s)
                    default: SimpleView(snapshot: snapshot, s: s)
                    }
                }
                .frame(width: Design.width * s, height: Design.height * s)
                .environment(\.layoutDirection, .rightToLeft)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

// MARK: - Glass

struct GlassBackground: View {
    let opacity: Int
    let scale: CGFloat

    var body: some View {
        let radius = 24 * scale
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .circular)
                .fill(LinearGradient(
                    colors: [Color(argb: 0xFF231C3D), Color(argb: 0xFF0C0A18)],
                    startPoint: .bottomLeading,
                    endPoint: .topTrailing
                ))
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .circular)
                        .fill(LinearGradient(
                            colors: [.white.opacity(0.078), .clear, .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        ))
                )
                .opacity(Double(opacity) / 100)

            RoundedRectangle(cornerRadius: radius, style: .circular)
                .strokeBorder(.white.opacity(0.18), lineWidth: scale)
        }
    }
}

private struct VerticalDivider: View {
    let height: CGFloat
    let scale: CGFloat

    var body: some View {
        Rectangle()
            .fill(LinearGradient(
                colors: [.clear, .white.opacity(0.24), .clear],
                startPoint: .bottom,
                endPoint: .top
            ))
            .frame(width: max(0.5, scale), height: height)
    }
}

private struct HorizontalDivider: View {
    let scale: CGFloat

    var body: some View {
        Rectangle()
            .fill(LinearGradient(
                colors: [.clear, .white.opacity(0.18), .clear],
                startPoint: .leading,
                endPoint: .trailing
            ))
            .frame(height: max(0.5, scale))
    }
}

// MARK: - Simple view

private struct SimpleView: View {
    let snapshot: Snapshot
    let s: CGFloat

    private var inner: CGFloat { (Design.width - 22) * s }
    private var wide: CGFloat { inner * 1.35 / 3.35 }
    private var narrow: CGFloat { inner / 3.35 }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                Text(snapshot.clock)
                    .font(AzanFont.bold(50 * s))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.56)
                    .environment(\.layoutDirection, .leftToRight)
                    .frame(width: wide, height: 58 * s)

                Text(snapshot.jalali)
                    .font(AzanFont.regular(15 * s))
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.top, 2 * s)
                    .frame(width: wide)
            }
            .frame(width: wide)

            VerticalDivider(height: 70 * s, scale: s)

            VStack(spacing: 0) {
                VectorIcon(
                    art: Icons.prayer[max(0, min(5, snapshot.nextKind))],
                    tint: Icons.prayerColors[max(0, min(5, snapshot.nextKind))]
                )
                .frame(width: 34 * s, height: 34 * s)

                Text(snapshot.nextTime)
                    .font(AzanFont.bold(26 * s))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.61)
                    .environment(\.layoutDirection, .leftToRight)
                    .frame(width: narrow, height: 34 * s)

                if let left = snapshot.nextLeft {
                    Text(left)
                        .font(AzanFont.regular(16 * s))
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                        .minimumScaleFactor(0.62)
                        .environment(\.layoutDirection, .leftToRight)
                        .frame(width: narrow, height: 22 * s)
                } else {
                    Color.clear.frame(width: narrow, height: 22 * s)
                }
            }
            .frame(width: narrow)

            VerticalDivider(height: 70 * s, scale: s)

            VStack(spacing: 0) {
                VectorIcon(art: Icons.weather(code: snapshot.weather?.code ?? 3))
                    .frame(width: 44 * s, height: 44 * s)

                Text(snapshot.weather.map { Fa.num($0.cur) + "°" } ?? "--")
                    .font(AzanFont.bold(28 * s))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .environment(\.layoutDirection, .leftToRight)


                HStack(spacing: 6 * s) {
                    Text(snapshot.weather.map { "↑" + Fa.num($0.max) + "°" } ?? "")
                        .foregroundStyle(Design.red)
                    Text(snapshot.weather.map { "↓" + Fa.num($0.min) + "°" } ?? "")
                        .foregroundStyle(Design.blue)
                }
                .font(AzanFont.regular(14 * s))
                .environment(\.layoutDirection, .leftToRight)
                .padding(.top, 2 * s)
            }
            .frame(width: narrow)
        }
        .frame(width: Design.width * s, height: Design.height * s)
    }
}

// MARK: - Detailed view

private struct DetailedView: View {
    let snapshot: Snapshot
    let s: CGFloat

    private var inner: CGFloat { (Design.width - 18) * s }
    private var clockWidth: CGFloat { inner * 1.1 / 3.2 }
    private var dateWidth: CGFloat { inner * 1.2 / 3.2 }
    private var weatherWidth: CGFloat { inner * 0.9 / 3.2 }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    Text(snapshot.clock)
                        .font(AzanFont.bold(34 * s))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.58)
                        .environment(\.layoutDirection, .leftToRight)
                        .frame(height: 40 * s)

                    HStack(spacing: 3 * s) {
                        VectorIcon(art: Icons.pin)
                            .frame(width: 13 * s, height: 13 * s)
                        Text(snapshot.city)
                            .font(AzanFont.regular(13 * s))
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                .frame(width: clockWidth)

                VerticalDivider(height: 52 * s, scale: s)

                VStack(spacing: 0) {
                    Text(snapshot.jalali)
                        .font(AzanFont.bold(14 * s))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(snapshot.hijri)
                        .font(AzanFont.regular(13 * s))
                        .foregroundStyle(.white.opacity(0.78))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(snapshot.greg)
                        .font(AzanFont.regular(13 * s))
                        .foregroundStyle(.white.opacity(0.78))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(width: dateWidth)

                VerticalDivider(height: 52 * s, scale: s)

                VStack(spacing: 0) {
                    VectorIcon(art: Icons.weather(code: snapshot.weather?.code ?? 3))
                        .frame(width: 32 * s, height: 32 * s)

                    Text(snapshot.weather.map { Fa.num($0.cur) + "°" } ?? "--")
                        .font(AzanFont.bold(20 * s))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .environment(\.layoutDirection, .leftToRight)

                    HStack(spacing: 6 * s) {
                        Text(snapshot.weather.map { "↑" + Fa.num($0.max) + "°" } ?? "")
                            .foregroundStyle(Design.red)
                        Text(snapshot.weather.map { "↓" + Fa.num($0.min) + "°" } ?? "")
                            .foregroundStyle(Design.blue)
                    }
                    .font(AzanFont.regular(12 * s))
                    .environment(\.layoutDirection, .leftToRight)

                }
                .frame(width: weatherWidth)
            }
            .frame(maxHeight: .infinity)

            HorizontalDivider(scale: s)
                .padding(.horizontal, 12 * s)
                .padding(.vertical, 4 * s)

            HStack(spacing: 0) {
                ForEach(0..<6, id: \.self) { i in
                    PrayerCell(snapshot: snapshot, index: i, s: s)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 2 * s)
                }
            }
        }
        .padding(.horizontal, 8 * s)
        .padding(.top, 8 * s)
        .padding(.bottom, 6 * s)
        .frame(width: Design.width * s, height: Design.height * s)
    }
}

private struct PrayerCell: View {
    let snapshot: Snapshot
    let index: Int
    let s: CGFloat

    private var cell: CellState { snapshot.cells[index] }
    private var color: Color { Icons.prayerColors[index] }

    var body: some View {
        VStack(spacing: 1 * s) {
            VectorIcon(art: Icons.prayer[index], tint: cell.past ? Design.dim : color)
                .frame(width: 17 * s, height: 17 * s)

            Text(cell.time)
                .font(AzanFont.regular(13 * s))
                .foregroundStyle(cell.past ? Design.dim : .white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .environment(\.layoutDirection, .leftToRight)
        }
        .padding(.vertical, 3 * s)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 10 * s, style: .circular)
                .fill(cell.isNext ? Color(argb: 0x2EFB923C) : .clear)
        )
    }
}

// MARK: - 7-day forecast

private struct ForecastView: View {
    let snapshot: Snapshot
    let s: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { i in
                Group {
                    if i < snapshot.forecast.count {
                        let day = snapshot.forecast[i]
                        VStack(spacing: 0) {
                            Text(day.label)
                                .font(AzanFont.regular(12 * s))
                                .foregroundStyle(.white.opacity(0.8))
                                .lineLimit(1)

                            VectorIcon(art: Icons.weather(code: day.code))
                                .frame(width: 26 * s, height: 26 * s)
                                .padding(.top, 2 * s)

                            Text(Fa.num(day.max) + "°")
                                .font(AzanFont.bold(14 * s))
                                .foregroundStyle(Design.red)
                                .lineLimit(1)
                                .environment(\.layoutDirection, .leftToRight)
                                .padding(.top, 2 * s)

                            Text(Fa.num(day.min) + "°")
                                .font(AzanFont.regular(13 * s))
                                .foregroundStyle(Design.blue)
                                .lineLimit(1)
                                .environment(\.layoutDirection, .leftToRight)

                            HStack(spacing: 2 * s) {
                                VectorIcon(art: Icons.drop)
                                    .frame(width: 9 * s, height: 9 * s)
                                Text(day.rain.map { Fa.num($0) + "٪" } ?? "–")
                                    .font(AzanFont.regular(11 * s))
                                    .foregroundStyle(Design.rain)
                                    .lineLimit(1)
                            }
                            .environment(\.layoutDirection, .leftToRight)
                            .padding(.top, 2 * s)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 8 * s)
        .padding(.vertical, 8 * s)
        .frame(width: Design.width * s, height: Design.height * s)
    }
}
