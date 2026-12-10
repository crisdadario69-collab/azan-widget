# ویجت اذان — Azan & Weather widget (Android 4×2 + macOS widget)

Dark glass widget with clock, next prayer time, and today's min/max temperature with a weather icon.
Tap it to switch to the detailed view (city, three calendars, all six times) and then to the 7-day
forecast; it returns to the simple view after 30 seconds.

The same UI is implemented twice, from the same layout values and artwork:

- **Android** — a 4×2 home-screen widget (`app/`).
- **macOS** — a desktop/Notification Center widget (medium family) plus a small host app that shows a
  live preview and asks for location permission (`macos/`).

## Data
- **Prayer times:** copied from the AlAdhan API, method 7 (Institute of Geophysics, University of Tehran) with Jafari midnight. Neither app computes times.
  - Built in: one year (the 12 months from the build date) for Iran's 31 provincial capitals, downloaded at build time by `tools/fetch_tables.py`. Rebuild to renew.
  - Exact location: once location access is granted, the app downloads the official tables (current and next year) for your position and stores them. It downloads again if you move more than 20 km.
- **Weather:** Open-Meteo (open data, no API key), refreshed about every 30 minutes.

## Build
Push to GitHub. The workflow in `.github/workflows/build.yml` builds both platforms and publishes
them under **Releases**:

- `azan-widget.apk` — signed Android APK.
- `azan-widget-macos.zip` — universal (arm64 + x86_64) macOS app with the widget extension.

The signing key `app/azan.jks` is included so that later APK builds install as updates. Keep the
repository private.

### macOS build locally
Requires Xcode (or just the Command Line Tools for the fallback script) and XcodeGen:

```bash
python3 tools/fetch_tables.py macos/Tables
cd macos
xcodegen generate
xcodebuild -project AzanWidgetMac.xcodeproj -scheme AzanWidgetMac -configuration Release \
  -destination 'generic/platform=macOS' ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build
```

Without Xcode at all, `macos/build-local.sh` compiles both bundles with `swiftc`
(`./build-local.sh --install` copies the app to `/Applications`). `macos/render-preview.sh` renders
the three views to PNG for visual checks.

## Install — Android
1. Download `azan-widget.apk` from Releases on your phone and open it (allow "install unknown apps" if asked).
2. Open **ویجت اذان** once, then tap **اجازه دسترسی به موقعیت** and choose *Allow all the time*.
3. Long-press the home screen → Widgets → ویجت اذان (4×2).

## Install — macOS
1. Download `azan-widget-macos.zip` from Releases and unzip it.
2. Drag **AzanWidgetMac.app** to *Applications* and open it once (if macOS warns about the
   unidentified developer, right-click the app in Finder and choose *Open*).
3. Optionally press **اجازه دسترسی به موقعیت** so the widget can use the exact-location tables;
   without it the widget uses the city chosen in its settings.
4. Right-click the desktop → **Edit Widgets** → search **ویجت اذان** → add the medium widget.
5. To change city, background opacity, or the Hijri date offset, right-click the widget →
   **Edit Widget**.

Click the widget to cycle simple → detailed → 7-day forecast → simple. The macOS widget keeps its
own data cache (weather and tables), so it also works before the app has been opened; the macOS app
and widget do not share a container, which is why the widget's settings live in *Edit Widget*.

## Layout
The SwiftUI views (`macos/Shared/WidgetDesign.swift`) use the Android measurements at roughly
1 dp ≈ 1 pt, since a 4×2 Android cell and the macOS medium widget are nearly the same size. The
vector icons are the same `pathData` from `app/src/main/res/drawable`, parsed at runtime. Persian
text uses bundled Noto Sans Arabic (SIL OFL 1.1) so it looks the same on every Mac.
