package ir.azanwidget

import android.content.Context
import android.content.SharedPreferences

class WeatherData(val code: Int, val cur: Int, val max: Int, val min: Int, val time: Long)

object Prefs {
    private fun sp(ctx: Context): SharedPreferences =
        ctx.getSharedPreferences("azan", Context.MODE_PRIVATE)

    fun opacity(ctx: Context) = sp(ctx).getInt("opacity", 55)
    fun setOpacity(ctx: Context, v: Int) = sp(ctx).edit().putInt("opacity", v).apply()

    fun hijriOffset(ctx: Context) = sp(ctx).getInt("hijriOff", 0)
    fun setHijriOffset(ctx: Context, v: Int) = sp(ctx).edit().putInt("hijriOff", v).apply()

    /** 0 = simple, 1 = detailed, 2 = 7-day forecast */
    fun view(ctx: Context) = sp(ctx).getInt("view", 0)
    fun setView(ctx: Context, v: Int) = sp(ctx).edit().putInt("view", v).commit()

    /** "yyyymmdd;code,max,min,rain%|code,max,min,rain%|..." (first day's date, then one entry per day) */
    fun forecast(ctx: Context) = sp(ctx).getString("forecast", "") ?: ""
    fun setForecast(ctx: Context, v: String) = sp(ctx).edit().putString("forecast", v).apply()

    fun loc(ctx: Context): Pair<Double, Double>? {
        val p = sp(ctx)
        val lat = p.getString("lat", null)?.toDoubleOrNull() ?: return null
        val lon = p.getString("lon", null)?.toDoubleOrNull() ?: return null
        return Pair(lat, lon)
    }

    fun setLoc(ctx: Context, lat: Double, lon: Double) =
        sp(ctx).edit().putString("lat", lat.toString()).putString("lon", lon.toString()).apply()

    fun place(ctx: Context) = sp(ctx).getString("place", "") ?: ""
    fun placeLoc(ctx: Context): Pair<Double, Double>? {
        val p = sp(ctx)
        val lat = p.getString("placeLat", null)?.toDoubleOrNull() ?: return null
        val lon = p.getString("placeLon", null)?.toDoubleOrNull() ?: return null
        return Pair(lat, lon)
    }

    fun setPlace(ctx: Context, name: String, lat: Double, lon: Double) =
        sp(ctx).edit().putString("place", name)
            .putString("placeLat", lat.toString()).putString("placeLon", lon.toString()).apply()

    fun weather(ctx: Context): WeatherData? {
        val p = sp(ctx)
        val t = p.getLong("wTime", 0L)
        if (t == 0L) return null
        return WeatherData(p.getInt("wCode", 0), p.getInt("wCur", 0), p.getInt("wMax", 0), p.getInt("wMin", 0), t)
    }

    fun setWeather(ctx: Context, code: Int, cur: Int, max: Int, min: Int, time: Long) =
        sp(ctx).edit().putInt("wCode", code).putInt("wCur", cur).putInt("wMax", max).putInt("wMin", min).putLong("wTime", time).apply()

    fun lastDownloadAttempt(ctx: Context) = sp(ctx).getLong("dlAttempt", 0L)
    fun setLastDownloadAttempt(ctx: Context, t: Long) = sp(ctx).edit().putLong("dlAttempt", t).apply()
}
