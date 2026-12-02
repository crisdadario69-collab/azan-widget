package ir.azanwidget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar

class WidgetProvider : AppWidgetProvider() {

    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        updateAll(ctx)
        Sched.ensurePeriodic(ctx)
        Sched.refreshNow(ctx)
    }

    override fun onEnabled(ctx: Context) {
        Sched.ensurePeriodic(ctx)
        Sched.refreshNow(ctx)
    }

    override fun onDisabled(ctx: Context) {
        Sched.cancelAll(ctx)
        Minute.cancel(ctx)
    }

    override fun onReceive(ctx: Context, intent: Intent) {
        super.onReceive(ctx, intent)
        if (intent.action == ACTION_MINUTE) {
            updateAll(ctx)
        } else if (intent.action == ACTION_TOGGLE) {
            val next = (Prefs.view(ctx) + 1) % 3
            Prefs.setView(ctx, next)
            updateAll(ctx)
            if (next != 0) Sched.revert(ctx) else Sched.cancelRevert(ctx)
        }
    }

    companion object {
        const val ACTION_TOGGLE = "ir.azanwidget.TOGGLE"
        const val ACTION_MINUTE = "ir.azanwidget.MINUTE"

        fun updateAll(ctx: Context) {
            val mgr = AppWidgetManager.getInstance(ctx)
            val ids = mgr.getAppWidgetIds(ComponentName(ctx, WidgetProvider::class.java))
            if (ids == null || ids.isEmpty()) return
            val (views, nextChange) = Render.build(ctx)
            mgr.updateAppWidget(ids, views)
            Sched.tick(ctx, nextChange)
            Minute.schedule(ctx)
        }
    }
}

/**
 * Redraws at the start of every minute for the countdown. Uses a non-waking alarm,
 * so it only runs while the phone is awake (and once right after it wakes).
 */
object Minute {
    private fun pi(ctx: Context): PendingIntent = PendingIntent.getBroadcast(
        ctx, 1,
        Intent(ctx, WidgetProvider::class.java).setAction(WidgetProvider.ACTION_MINUTE),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    fun schedule(ctx: Context) {
        val am = ctx.getSystemService(AlarmManager::class.java) ?: return
        val at = (System.currentTimeMillis() / 60_000L + 1) * 60_000L + 300L
        try {
            if (Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()) {
                am.setExact(AlarmManager.RTC, at, pi(ctx))
            } else {
                am.setWindow(AlarmManager.RTC, at, 60_000L, pi(ctx))
            }
        } catch (e: SecurityException) {
            am.set(AlarmManager.RTC, at, pi(ctx))
        }
    }

    fun cancel(ctx: Context) {
        ctx.getSystemService(AlarmManager::class.java)?.cancel(pi(ctx))
    }
}

object Render {
    private val ICONS = intArrayOf(
        R.drawable.ic_fajr, R.drawable.ic_sunrise, R.drawable.ic_dhuhr,
        R.drawable.ic_sunset, R.drawable.ic_maghrib, R.drawable.ic_midnight
    )
    private val COLORS = intArrayOf(
        0xFF93C5FD.toInt(), 0xFFFCD34D.toInt(), 0xFFFBBF24.toInt(),
        0xFFFB923C.toInt(), 0xFFF9A8D4.toInt(), 0xFFC4B5FD.toInt()
    )
    private val CELLS = intArrayOf(R.id.c0, R.id.c1, R.id.c2, R.id.c3, R.id.c4, R.id.c5)
    private val CELL_ICONS = intArrayOf(R.id.i0, R.id.i1, R.id.i2, R.id.i3, R.id.i4, R.id.i5)
    private val CELL_TEXTS = intArrayOf(R.id.t0, R.id.t1, R.id.t2, R.id.t3, R.id.t4, R.id.t5)
    private const val DIM = 0x66FFFFFF
    private const val WHITE = -0x1 // 0xFFFFFFFF

    fun weatherIcon(code: Int): Int = when (code) {
        0, 1 -> R.drawable.ic_w_sunny
        in 51..67, in 80..82, in 95..99 -> R.drawable.ic_w_rainy
        in 71..77, 85, 86 -> R.drawable.ic_w_snowy
        else -> R.drawable.ic_w_cloudy
    }

    private val F_DAY = intArrayOf(R.id.fd0, R.id.fd1, R.id.fd2, R.id.fd3, R.id.fd4, R.id.fd5, R.id.fd6)
    private val F_ICON = intArrayOf(R.id.fi0, R.id.fi1, R.id.fi2, R.id.fi3, R.id.fi4, R.id.fi5, R.id.fi6)
    private val F_MAX = intArrayOf(R.id.fx0, R.id.fx1, R.id.fx2, R.id.fx3, R.id.fx4, R.id.fx5, R.id.fx6)
    private val F_MIN = intArrayOf(R.id.fn0, R.id.fn1, R.id.fn2, R.id.fn3, R.id.fn4, R.id.fn5, R.id.fn6)
    private val F_RAIN = intArrayOf(R.id.fr0, R.id.fr1, R.id.fr2, R.id.fr3, R.id.fr4, R.id.fr5, R.id.fr6)
    private val F_CELL = intArrayOf(R.id.f0, R.id.f1, R.id.f2, R.id.f3, R.id.f4, R.id.f5, R.id.f6)

    private fun renderForecast(ctx: Context, v: RemoteViews, nowCal: Calendar) {
        val raw = Prefs.forecast(ctx)
        val parts = raw.split(";")
        val entries = if (parts.size == 2) parts[1].split("|") else emptyList()
        val first = if (parts.size == 2) parts[0].toIntOrNull() else null
        // skip days that are already in the past
        var skip = 0
        if (first != null) {
            val c = Calendar.getInstance()
            c.set(first / 10000, (first / 100) % 100 - 1, first % 100, 12, 0, 0)
            while (skip < entries.size && Table.key(c) < Table.key(nowCal)) {
                c.add(Calendar.DAY_OF_MONTH, 1)
                skip++
            }
        }
        val day = nowCal.clone() as Calendar
        for (i in 0..6) {
            val e = entries.getOrNull(i + skip)?.split(",")
            if (e == null || e.size < 4) {
                v.setViewVisibility(F_CELL[i], View.INVISIBLE)
                continue
            }
            v.setViewVisibility(F_CELL[i], View.VISIBLE)
            v.setTextViewText(F_DAY[i], if (i == 0) "امروز" else Fa.weekdayShort(day))
            v.setImageViewResource(F_ICON[i], weatherIcon(e[0].toIntOrNull() ?: 3))
            v.setTextViewText(F_MAX[i], Fa.num(e[1].toIntOrNull() ?: 0) + "°")
            v.setTextViewText(F_MIN[i], Fa.num(e[2].toIntOrNull() ?: 0) + "°")
            val rain = e[3].toIntOrNull() ?: -1
            v.setTextViewText(F_RAIN[i], if (rain < 0) "–" else Fa.num(rain) + "٪")
            day.add(Calendar.DAY_OF_MONTH, 1)
        }
    }

    private fun dayStart(base: Calendar, addDays: Int): Calendar {
        val c = base.clone() as Calendar
        c.set(Calendar.HOUR_OF_DAY, 0)
        c.set(Calendar.MINUTE, 0)
        c.set(Calendar.SECOND, 0)
        c.set(Calendar.MILLISECOND, 0)
        if (addDays != 0) c.add(Calendar.DAY_OF_MONTH, addDays)
        return c
    }

    /** Returns the views and the time (ms) at which the widget content next changes. */
    fun build(ctx: Context): Pair<RemoteViews, Long> {
        val v = RemoteViews(ctx.packageName, R.layout.widget)
        val now = System.currentTimeMillis()
        val nowCal = Calendar.getInstance()
        val today = dayStart(nowCal, 0)
        val yest = dayStart(nowCal, -1)
        val tom = dayStart(nowCal, 1)

        val mode = Prefs.view(ctx)
        v.setViewVisibility(R.id.simple, if (mode == 0) View.VISIBLE else View.GONE)
        v.setViewVisibility(R.id.detailed, if (mode == 1) View.VISIBLE else View.GONE)
        v.setViewVisibility(R.id.forecast, if (mode == 2) View.VISIBLE else View.GONE)
        v.setInt(R.id.bg, "setImageAlpha", Prefs.opacity(ctx) * 255 / 100)

        val toggle = Intent(ctx, WidgetProvider::class.java).setAction(WidgetProvider.ACTION_TOGGLE)
        val pi = PendingIntent.getBroadcast(
            ctx, 0, toggle, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        v.setOnClickPendingIntent(android.R.id.background, pi)

        // Dates
        val jal = Fa.jalaliText(nowCal)
        v.setTextViewText(R.id.date_s, jal)
        v.setTextViewText(R.id.date_j, jal)
        v.setTextViewText(R.id.date_g, Fa.gregText(nowCal))

        var nextChange = tom.timeInMillis + 5_000L
        val src = Repo.source(ctx, today)
        val todayRow = src?.table?.row(today)

        if (src == null || todayRow == null) {
            v.setTextViewText(R.id.date_h, "")
            v.setTextViewText(R.id.next_time, "--:--")
            v.setViewVisibility(R.id.next_left, View.INVISIBLE)
            for (k in 0..5) v.setTextViewText(CELL_TEXTS[k], "--:--")
        } else {
            val hCal = today.clone() as Calendar
            hCal.add(Calendar.DAY_OF_MONTH, Prefs.hijriOffset(ctx))
            val hRow = src.table.row(hCal) ?: todayRow
            v.setTextViewText(R.id.date_h, Fa.hijriText(hRow.hd, hRow.hm))

            // Find the next event among yesterday (after-midnight Midnight), today and tomorrow.
            var bestMs = Long.MAX_VALUE
            var bestKind = -1
            var bestIsToday = false
            val days = listOf(
                Triple(src.table.row(yest), yest.timeInMillis, false),
                Triple(todayRow, today.timeInMillis, true),
                Triple(src.table.row(tom), tom.timeInMillis, false)
            )
            for ((row, base, isToday) in days) {
                if (row == null) continue
                for (k in 0..5) {
                    val ms = base + row.t[k] * 60_000L
                    if (ms > now && ms < bestMs) {
                        bestMs = ms
                        bestKind = k
                        bestIsToday = isToday
                    }
                }
            }

            if (bestKind >= 0) {
                val c = Calendar.getInstance()
                c.timeInMillis = bestMs
                v.setImageViewResource(R.id.next_icon, ICONS[bestKind])
                v.setInt(R.id.next_icon, "setColorFilter", COLORS[bestKind])
                v.setTextViewText(R.id.next_time, Fa.time(c.get(Calendar.HOUR_OF_DAY) * 60 + c.get(Calendar.MINUTE)))
                // Hours:minutes left, rounded up; redrawn at the start of every minute.
                val left = ((bestMs - now + 59_999L) / 60_000L).toInt()
                v.setTextViewText(R.id.next_left, Fa.digits((left / 60).toString() + ":" + (if (left % 60 < 10) "0" else "") + (left % 60)))
                v.setViewVisibility(R.id.next_left, View.VISIBLE)
                if (bestMs + 1_000L < nextChange) nextChange = bestMs + 1_000L
            }

            for (k in 0..5) {
                val ms = today.timeInMillis + todayRow.t[k] * 60_000L
                val past = ms <= now
                val isNext = bestIsToday && k == bestKind
                v.setTextViewText(CELL_TEXTS[k], Fa.time(todayRow.t[k]))
                v.setTextColor(CELL_TEXTS[k], if (past) DIM else WHITE)
                v.setInt(CELL_ICONS[k], "setColorFilter", if (past) DIM else COLORS[k])
                v.setInt(CELLS[k], "setBackgroundResource", if (isNext) R.drawable.cell_hl else R.drawable.cell_none)
            }
        }

        // City
        val place = Prefs.place(ctx)
        v.setTextViewText(R.id.city, if (place.isNotEmpty()) place else (src?.city?.fa ?: Cities.TEHRAN.fa))

        // Weather
        val w = Prefs.weather(ctx)
        if (w != null && now - w.time < 24L * 3600_000L) {
            val icon = weatherIcon(w.code)
            v.setImageViewResource(R.id.w_icon_s, icon)
            v.setImageViewResource(R.id.w_icon_d, icon)
            v.setTextViewText(R.id.tcur_s, Fa.num(w.cur) + "°")
            v.setTextViewText(R.id.tcur_d, Fa.num(w.cur) + "°")
            v.setTextViewText(R.id.tmax_s, "↑" + Fa.num(w.max) + "°")
            v.setTextViewText(R.id.tmin_s, "↓" + Fa.num(w.min) + "°")
            v.setTextViewText(R.id.tmax_d, "↑" + Fa.num(w.max) + "°")
            v.setTextViewText(R.id.tmin_d, "↓" + Fa.num(w.min) + "°")
        } else {
            v.setImageViewResource(R.id.w_icon_s, R.drawable.ic_w_cloudy)
            v.setImageViewResource(R.id.w_icon_d, R.drawable.ic_w_cloudy)
            v.setTextViewText(R.id.tcur_s, "--")
            v.setTextViewText(R.id.tcur_d, "--")
            v.setTextViewText(R.id.tmax_s, "")
            v.setTextViewText(R.id.tmin_s, "")
            v.setTextViewText(R.id.tmax_d, "")
            v.setTextViewText(R.id.tmin_d, "")
        }

        renderForecast(ctx, v, nowCal)
        return Pair(v, nextChange)
    }
}
