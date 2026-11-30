# ویجت اذان — Azan & Weather widget (Android, 4×2)

Dark glass widget with clock, next prayer time, and today's min/max temperature with a weather icon.
Tap it to switch to the detailed view (city, three calendars, all six times); it returns to the simple view after 30 seconds.

## Data
- **Prayer times:** copied from the AlAdhan API, method 7 (Institute of Geophysics, University of Tehran) with Jafari midnight. The app never computes times.
  - Built in: one year (the 12 months from the build date) for Iran's 31 provincial capitals, downloaded at build time by `tools/fetch_tables.py`. Rebuild to renew.
  - Exact location: once location access is granted, the app downloads 11 years for your GPS position (one request per year) and stores them. It downloads again if you move more than 20 km.
- **Weather:** Open-Meteo (open data, no API key), refreshed about every 30 minutes.

## Build
Push to GitHub. The workflow in `.github/workflows/build.yml` downloads the tables, builds a signed APK, and publishes it under **Releases** as `azan-widget.apk`.

The signing key `app/azan.jks` is included so that later builds install as updates. Keep the repository private.

## Install
1. Download `azan-widget.apk` from Releases on your phone and open it (allow "install unknown apps" if asked).
2. Open **ویجت اذان** once, then tap **اجازه دسترسی به موقعیت** and choose *Allow all the time*.
3. Long-press the home screen → Widgets → ویجت اذان (4×2).
