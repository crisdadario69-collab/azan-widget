package ir.azanwidget

import android.content.Context
import java.io.BufferedReader
import java.io.File
import java.util.Calendar

/**
 * One day of official times, as minutes after local 00:00:
 * t[0] Fajr, t[1] Sunrise, t[2] Dhuhr, t[3] Sunset, t[4] Maghrib, t[5] Midnight (>= 1440 when after 00:00).
 * hd/hm = Hijri day and month for that date, as given by the source.
 */
class DayRow(val t: IntArray, val hd: Int, val hm: Int)

/**
 * A stored table. File format (text):
 *   #<name>|<lat>|<lon>
 *   yyyymmdd,fajr,sunrise,dhuhr,sunset,maghrib,midnight,hijriDay,hijriMonth
 * Nothing is calculated here: values come straight from the AlAdhan API
 * (method 7 = Institute of Geophysics, University of Tehran; midnightMode 1 = Jafari).
 */
class Table(val lat: Double, val lon: Double, private val rows: HashMap<Int, DayRow>) {
    fun row(cal: Calendar): DayRow? = rows[key(cal)]
    fun firstKey(): Int = rows.keys.minOrNull() ?: 0
    fun lastKey(): Int = rows.keys.maxOrNull() ?: 0

    companion object {
        fun key(cal: Calendar): Int =
            cal.get(Calendar.YEAR) * 10000 + (cal.get(Calendar.MONTH) + 1) * 100 + cal.get(Calendar.DAY_OF_MONTH)

        fun parse(reader: BufferedReader): Table? {
            var lat = 0.0
            var lon = 0.0
            val rows = HashMap<Int, DayRow>(4200)
            reader.forEachLine { line ->
                if (line.startsWith("#")) {
                    val p = line.substring(1).split("|")
                    if (p.size >= 3) {
                        lat = p[1].toDoubleOrNull() ?: 0.0
                        lon = p[2].toDoubleOrNull() ?: 0.0
                    }
                } else if (line.isNotBlank()) {
                    val p = line.split(",")
                    if (p.size >= 9) {
                        val k = p[0].trim().toIntOrNull()
                        if (k != null) {
                            val t = IntArray(6) { p[it + 1].trim().toInt() }
                            rows[k] = DayRow(t, p[7].trim().toInt(), p[8].trim().toInt())
                        }
                    }
                }
            }
            return if (rows.isEmpty()) null else Table(lat, lon, rows)
        }
    }
}

/** Chooses which stored table to show: the exact-location download, or the nearest built-in city. */
object Repo {
    private var exact: Table? = null
    private var exactStamp = -1L
    private val assetCache = HashMap<String, Table>()

    class Source(val table: Table, val exact: Boolean, val city: City)

    fun exactFile(ctx: Context) = File(ctx.filesDir, "exact_table.txt")

    @Synchronized
    fun exact(ctx: Context): Table? {
        val f = exactFile(ctx)
        if (!f.exists()) {
            exact = null
            exactStamp = -1L
            return null
        }
        if (f.lastModified() != exactStamp) {
            exact = try {
                f.bufferedReader().use { Table.parse(it) }
            } catch (e: Exception) {
                null
            }
            exactStamp = f.lastModified()
        }
        return exact
    }

    @Synchronized
    fun city(ctx: Context, c: City): Table? {
        assetCache[c.id]?.let { return it }
        val t = try {
            ctx.assets.open("tables/${c.id}.txt").bufferedReader().use { Table.parse(it) }
        } catch (e: Exception) {
            null
        }
        if (t != null) assetCache[c.id] = t
        return t
    }

    fun source(ctx: Context, day: Calendar): Source? {
        val loc = Prefs.loc(ctx)
        val lat = loc?.first ?: Cities.TEHRAN.lat
        val lon = loc?.second ?: Cities.TEHRAN.lon
        val nearest = Cities.nearest(lat, lon)
        val ex = exact(ctx)
        if (ex != null && ex.row(day) != null && (loc == null || dist(lat, lon, ex.lat, ex.lon) < 20_000f)) {
            return Source(ex, true, nearest)
        }
        val ct = city(ctx, nearest)
        if (ct != null && ct.row(day) != null) return Source(ct, false, nearest)
        if (ex != null && ex.row(day) != null) return Source(ex, true, nearest)
        return null
    }
}
