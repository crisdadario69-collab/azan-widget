package ir.azanwidget

import android.Manifest
import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Typeface
import android.location.Location
import android.location.LocationManager
import android.net.Uri
import android.os.PowerManager
import android.provider.Settings
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.LinearLayout
import android.widget.RadioButton
import android.widget.RadioGroup
import android.widget.ScrollView
import android.widget.SeekBar
import android.widget.TextView
import java.util.Calendar

class SettingsActivity : Activity() {

    private lateinit var status: TextView
    private lateinit var opacityLabel: TextView

    override fun onResume() {
        super.onResume()
        if (::status.isInitialized) updateStatus()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // When opened as the widget's configuration screen, the widget is always accepted.
        val wid = intent?.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
            ?: AppWidgetManager.INVALID_APPWIDGET_ID
        if (wid != AppWidgetManager.INVALID_APPWIDGET_ID) {
            setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, wid))
        }

        val pad = dp(20)
        val root = LinearLayout(this)
        root.orientation = LinearLayout.VERTICAL
        root.layoutDirection = View.LAYOUT_DIRECTION_RTL
        root.setPadding(pad, pad, pad, pad)

        root.addView(text("ویجت اذان", 24f, bold = true))
        root.addView(text("ساعت، اوقات شرعی (مؤسسه ژئوفیزیک دانشگاه تهران) و آب‌وهوا", 14f).apply { alpha = 0.7f })

        // Opacity
        opacityLabel = text("", 16f, bold = true)
        opacityLabel.setPadding(0, dp(24), 0, dp(4))
        root.addView(opacityLabel)
        val seek = SeekBar(this)
        seek.max = 100
        seek.progress = Prefs.opacity(this)
        setOpacityLabel(seek.progress)
        seek.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onProgressChanged(s: SeekBar, p: Int, fromUser: Boolean) {
                setOpacityLabel(p)
                Prefs.setOpacity(this@SettingsActivity, p)
                WidgetProvider.updateAll(this@SettingsActivity)
            }
            override fun onStartTrackingTouch(s: SeekBar) {}
            override fun onStopTrackingTouch(s: SeekBar) {}
        })
        root.addView(seek)

        // Hijri adjustment
        root.addView(text("تنظیم تاریخ قمری (روز)", 16f, bold = true).apply { setPadding(0, dp(24), 0, dp(4)) })
        val group = RadioGroup(this)
        group.orientation = RadioGroup.HORIZONTAL
        val offsets = intArrayOf(-1, 0, 1)
        val labels = arrayOf("−۱", "۰", "+۱")
        for (i in offsets.indices) {
            val rb = RadioButton(this)
            rb.id = View.generateViewId()
            rb.text = labels[i]
            rb.textSize = 16f
            rb.tag = offsets[i]
            group.addView(rb)
            if (Prefs.hijriOffset(this) == offsets[i]) rb.isChecked = true
        }
        group.setOnCheckedChangeListener { g, id ->
            val off = g.findViewById<RadioButton>(id)?.tag as? Int ?: 0
            Prefs.setHijriOffset(this, off)
            WidgetProvider.updateAll(this)
        }
        root.addView(group)

        // Location
        root.addView(text("موقعیت مکانی", 16f, bold = true).apply { setPadding(0, dp(24), 0, dp(4)) })
        root.addView(text("برای اوقات دقیق محل شما، دسترسی «همیشه» به موقعیت را بدهید. بدون آن، جدول نزدیک‌ترین مرکز استان (یا تهران) نمایش داده می‌شود.", 13f).apply { alpha = 0.7f })
        root.addView(button("اجازه دسترسی به موقعیت") { askLocation() })
        root.addView(button("به‌روزرسانی الان") { refreshInBackground() })

        // Battery
        root.addView(text("باتری", 16f, bold = true).apply { setPadding(0, dp(24), 0, dp(4)) })
        root.addView(text("اندروید به‌روزرسانی برنامه‌های پس‌زمینه را محدود می‌کند. برای اینکه ویجت سر وقت اذان بعدی را نشان دهد، محدودیت باتری را برای این برنامه بردارید.", 13f).apply { alpha = 0.7f })
        root.addView(button("برداشتن محدودیت باتری") { askBattery() })

        status = text("", 13f)
        status.setPadding(0, dp(20), 0, dp(12))
        root.addView(status)

        root.addView(button("بستن") { finish() })

        val scroll = ScrollView(this)
        scroll.addView(root)
        setContentView(scroll)

        Sched.ensurePeriodic(this)
        Sched.refreshNow(this)
        if (Loc.hasPermission(this)) grabLocation()
        updateStatus()

        // First launch: ask to lift the battery restriction so the per-minute countdown stays on time.
        val p = getSharedPreferences("azan", MODE_PRIVATE)
        val pm = getSystemService(PowerManager::class.java)
        if (!p.getBoolean("askedBattery", false) && pm != null && !pm.isIgnoringBatteryOptimizations(packageName)) {
            p.edit().putBoolean("askedBattery", true).apply()
            askBattery()
        }
    }

    private fun askBattery() {
        val pm = getSystemService(PowerManager::class.java)
        try {
            if (pm != null && !pm.isIgnoringBatteryOptimizations(packageName)) {
                startActivity(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName")))
            } else {
                startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
            }
        } catch (e: Exception) {
            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
        }
        updateStatus()
    }

    private fun setOpacityLabel(p: Int) {
        opacityLabel.text = "شفافیت پس‌زمینه: " + Fa.num(p) + "٪"
    }

    private fun askLocation() {
        if (!Loc.hasPermission(this)) {
            requestPermissions(arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION), 1)
        } else if (Build.VERSION.SDK_INT >= 29 &&
            checkSelfPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION) != PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION), 2)
        } else {
            grabLocation()
        }
    }

    override fun onRequestPermissionsResult(code: Int, perms: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, perms, results)
        val ok = results.isNotEmpty() && results[0] == PackageManager.PERMISSION_GRANTED
        if (code == 1 && ok) {
            grabLocation()
            if (Build.VERSION.SDK_INT >= 29) {
                requestPermissions(arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION), 2)
            }
        }
        updateStatus()
    }

    private fun grabLocation() {
        val last = Loc.lastKnown(this)
        if (last != null) onLocation(last)
        if (Build.VERSION.SDK_INT >= 30) {
            try {
                val lm = getSystemService(LocationManager::class.java) ?: return
                val provider = when {
                    lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER) -> LocationManager.NETWORK_PROVIDER
                    lm.isProviderEnabled(LocationManager.GPS_PROVIDER) -> LocationManager.GPS_PROVIDER
                    else -> return
                }
                lm.getCurrentLocation(provider, null, mainExecutor) { l -> if (l != null) onLocation(l) }
            } catch (e: SecurityException) {
            }
        }
    }

    private fun onLocation(l: Location) {
        Prefs.setLoc(this, l.latitude, l.longitude)
        refreshInBackground()
    }

    private fun refreshInBackground() {
        status.text = "در حال به‌روزرسانی…"
        val ctx = applicationContext
        Thread {
            try {
                Work.refresh(ctx)
            } catch (e: Throwable) {
            }
            WidgetProvider.updateAll(ctx)
            runOnUiThread { updateStatus() }
        }.start()
    }

    private fun updateStatus() {
        val sb = StringBuilder()
        val src = Repo.source(this, Calendar.getInstance())
        if (src == null) {
            sb.append("اوقات شرعی: جدولی برای امروز پیدا نشد.")
        } else if (src.exact) {
            sb.append("اوقات شرعی: جدول دقیق برای موقعیت شما (")
                .append(Fa.digits((src.table.firstKey() / 10000).toString())).append("–")
                .append(Fa.digits((src.table.lastKey() / 10000).toString())).append(")")
        } else {
            sb.append("اوقات شرعی: جدول داخلی ").append(src.city.fa)
                .append(" (").append(Fa.digits((src.table.firstKey() / 10000).toString())).append("–")
                .append(Fa.digits((src.table.lastKey() / 10000).toString())).append(")")
        }
        sb.append("\nموقعیت: ").append(if (Loc.hasPermission(this)) "مجاز" else "بدون دسترسی")
        val pm = getSystemService(PowerManager::class.java)
        sb.append("\nمحدودیت باتری: ").append(if (pm != null && pm.isIgnoringBatteryOptimizations(packageName)) "برداشته شده" else "فعال")
        val w = Prefs.weather(this)
        if (w != null) {
            val c = Calendar.getInstance()
            c.timeInMillis = w.time
            sb.append("\nآخرین به‌روزرسانی هوا: ")
                .append(Fa.time(c.get(Calendar.HOUR_OF_DAY) * 60 + c.get(Calendar.MINUTE)))
        }
        sb.append("\nمنبع اوقات: AlAdhan (روش مؤسسه ژئوفیزیک) · منبع هوا: Open-Meteo")
        status.text = sb.toString()
    }

    private fun text(s: String, size: Float, bold: Boolean = false): TextView {
        val t = TextView(this)
        t.text = s
        t.textSize = size
        t.gravity = Gravity.START
        if (bold) t.setTypeface(t.typeface, Typeface.BOLD)
        return t
    }

    private fun button(label: String, onClick: () -> Unit): Button {
        val b = Button(this)
        b.text = label
        b.setOnClickListener { onClick() }
        val lp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT)
        lp.topMargin = dp(8)
        b.layoutParams = lp
        return b
    }

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()
}
