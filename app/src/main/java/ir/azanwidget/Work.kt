package ir.azanwidget

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.location.Geocoder
import android.location.Location
import android.location.LocationManager
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone
import kotlin.math.roundToInt

object Net {
    fun get(url: String): String {
        val c = URL(url).openConnection() as HttpURLConnection
        c.connectTimeout = 15_000
        c.readTimeout = 30_000
        c.setRequestProperty("User-Agent", "AzanWidget/1.0 (Android)")
        try {
            if (c.responseCode != 200) throw RuntimeException("HTTP " + c.responseCode)
            return c.inputStream.bufferedReader().use { it.readText() }
        } finally {
            c.disconnect()
        }
    }
}

object Loc {
    fun hasPermission(ctx: Context): Boolean =
        ctx.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
            ctx.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED

    fun lastKnown(ctx: Context): Location? {
        if (!hasPermission(ctx)) return null
        val lm = ctx.getSystemService(LocationManager::class.java) ?: return null
        var best: Location? = null
        try {
            for (p in lm.getProviders(true)) {
                val l = lm.getLastKnownLocation(p) ?: continue
                val b = best
                if (b == null || l.time > b.time) best = l
            }
        } catch (e: SecurityException) {
            return null
        }
        return best
    }
}

/** Weather from Open-Meteo (open data, no key). */
object Weather {
    fun fetch(ctx: Context, lat: Double, lon: Double) {
        val url = String.format(
            Locale.US,
            "https://api.open-meteo.com/v1/forecast?latitude=%.4f&longitude=%.4f" +
                "&current=weather_code,temperature_2m" +
                "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max" +
                "&timezone=auto&forecast_days=7",
            lat, lon
        )
        val j = JSONObject(Net.get(url))
        val daily = j.getJSONObject("daily")
        val max = daily.getJSONArray("temperature_2m_max").getDouble(0).roundToInt()
        val min = daily.getJSONArray("temperature_2m_min").getDouble(0).roundToInt()
        val cur = j.optJSONObject("current")
        val code = if (cur != null && cur.has("weather_code")) cur.getInt("weather_code")
        else daily.getJSONArray("weather_code").getInt(0)
        val curT = if (cur != null && cur.has("temperature_2m")) cur.getDouble("temperature_2m").roundToInt()
        else (max + min) / 2
        Prefs.setWeather(ctx, code, curT, max, min, System.currentTimeMillis())

        val dates = daily.getJSONArray("time")
        val codes = daily.getJSONArray("weather_code")
        val maxs = daily.getJSONArray("temperature_2m_max")
        val mins = daily.getJSONArray("temperature_2m_min")
        val rains = daily.optJSONArray("precipitation_probability_max")
        val sb = StringBuilder(dates.getString(0).replace("-", "")).append(';')
        for (i in 0 until dates.length()) {
            if (i > 0) sb.append('|')
            val rain = if (rains == null || rains.isNull(i)) -1 else rains.getDouble(i).roundToInt()
            sb.append(if (codes.isNull(i)) 3 else codes.getInt(i)).append(',')
                .append(maxs.getDouble(i).roundToInt()).append(',')
                .append(mins.getDouble(i).roundToInt()).append(',')
                .append(rain)
        }
        Prefs.setForecast(ctx, sb.toString())
    }
}

/**
 * Downloads official times for the exact location, one year per request, for 11 calendar years,
 * from AlAdhan (method 7 = Institute of Geophysics, University of Tehran; Jafari midnight).
 * The app stores and shows them; it never computes prayer times itself.
 */
object Downloader {
    private const val BASE = "https://api.aladhan.com/v1/calendar/"

    fun download(ctx: Context, lat: Double, lon: Double): Boolean {
        val tz = URLEncoder.encode(TimeZone.getDefault().id, "UTF-8")
        val q = String.format(Locale.US, "latitude=%.4f&longitude=%.4f", lat, lon) +
            "&method=7&midnightMode=1&timezonestring=" + tz
        val y0 = Calendar.getInstance().get(Calendar.YEAR)
        val sb = StringBuilder(400_000)
        sb.append("#exact|").append(lat).append('|').append(lon).append('\n')
        for (y in y0..y0 + 10) {
            for (d in fetchYear(y, q)) sb.append(rowOf(d)).append('\n')
        }
        val f = Repo.exactFile(ctx)
        val tmp = File(f.parentFile, f.name + ".tmp")
        tmp.writeText(sb.toString())
        return tmp.renameTo(f)
    }

    private fun fetchYear(y: Int, q: String): List<JSONObject> {
        val out = ArrayList<JSONObject>(366)
        try {
            val data = JSONObject(Net.get("$BASE$y?$q")).get("data")
            if (data is JSONObject) {
                for (m in 1..12) {
                    val arr = data.optJSONArray(m.toString()) ?: continue
                    for (i in 0 until arr.length()) out.add(arr.getJSONObject(i))
                }
                if (out.size >= 365) return out
            }
        } catch (e: Exception) {
            // fall back to month-by-month
        }
        out.clear()
        for (m in 1..12) {
            val arr = JSONObject(Net.get("$BASE$y/$m?$q")).getJSONArray("data")
            for (i in 0 until arr.length()) out.add(arr.getJSONObject(i))
        }
        return out
    }

    private fun rowOf(d: JSONObject): String {
        val t = d.getJSONObject("timings")
        fun mins(k: String): Int {
            val s = t.getString(k).trim().split(" ")[0]
            val p = s.split(":")
            return p[0].toInt() * 60 + p[1].toInt()
        }
        var mid = mins("Midnight")
        if (mid < 720) mid += 1440
        val date = d.getJSONObject("date")
        val g = date.getJSONObject("gregorian").getString("date").split("-") // DD-MM-YYYY
        val key = g[2].toInt() * 10000 + g[1].toInt() * 100 + g[0].toInt()
        val h = date.getJSONObject("hijri")
        val hd = h.getString("day").toInt()
        val hm = h.getJSONObject("month").getInt("number")
        return "$key,${mins("Fajr")},${mins("Sunrise")},${mins("Dhuhr")},${mins("Sunset")},${mins("Maghrib")},$mid,$hd,$hm"
    }
}

object Work {
    fun refresh(ctx: Context) {
        Loc.lastKnown(ctx)?.let { Prefs.setLoc(ctx, it.latitude, it.longitude) }
        val loc = Prefs.loc(ctx)
        val lat = loc?.first ?: Cities.TEHRAN.lat
        val lon = loc?.second ?: Cities.TEHRAN.lon

        try {
            Weather.fetch(ctx, lat, lon)
        } catch (e: Exception) {
        }

        if (loc == null) return
        updatePlace(ctx, lat, lon)

        val ex = Repo.exact(ctx)
        val far = ex == null || dist(lat, lon, ex.lat, ex.lon) > 20_000f
        val nextYear = Calendar.getInstance()
        nextYear.add(Calendar.YEAR, 1)
        val expiring = ex != null && ex.row(nextYear) == null
        val now = System.currentTimeMillis()
        if ((far || expiring) && now - Prefs.lastDownloadAttempt(ctx) > 6 * 3600_000L) {
            Prefs.setLastDownloadAttempt(ctx, now)
            try {
                Downloader.download(ctx, lat, lon)
            } catch (e: Exception) {
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun updatePlace(ctx: Context, lat: Double, lon: Double) {
        val old = Prefs.placeLoc(ctx)
        if (Prefs.place(ctx).isNotEmpty() && old != null && dist(lat, lon, old.first, old.second) < 5_000f) return
        if (!Geocoder.isPresent()) return
        try {
            val a = Geocoder(ctx, Locale("fa")).getFromLocation(lat, lon, 1)?.firstOrNull() ?: return
            val name = a.locality ?: a.subAdminArea ?: a.adminArea ?: return
            Prefs.setPlace(ctx, name, lat, lon)
        } catch (e: Exception) {
        }
    }
}
