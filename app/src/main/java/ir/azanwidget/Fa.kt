package ir.azanwidget

import java.util.Calendar

/** Persian text helpers: digits, names, and Gregorian -> Jalali date conversion. */
object Fa {
    private const val DIGITS = "۰۱۲۳۴۵۶۷۸۹"
    private val WEEKDAYS = arrayOf("یکشنبه", "دوشنبه", "سه‌شنبه", "چهارشنبه", "پنجشنبه", "جمعه", "شنبه")
    private val JALALI_MONTHS = arrayOf(
        "فروردین", "اردیبهشت", "خرداد", "تیر", "مرداد", "شهریور",
        "مهر", "آبان", "آذر", "دی", "بهمن", "اسفند"
    )
    private val HIJRI_MONTHS = arrayOf(
        "محرم", "صفر", "ربیع‌الاول", "ربیع‌الثانی", "جمادی‌الاول", "جمادی‌الثانی",
        "رجب", "شعبان", "رمضان", "شوال", "ذی‌القعده", "ذی‌الحجه"
    )
    private val GREG_MONTHS = arrayOf(
        "ژانویه", "فوریه", "مارس", "آوریل", "مه", "ژوئن",
        "ژوئیه", "اوت", "سپتامبر", "اکتبر", "نوامبر", "دسامبر"
    )

    fun digits(s: String): String {
        val sb = StringBuilder(s.length)
        for (c in s) sb.append(if (c in '0'..'9') DIGITS[c - '0'] else c)
        return sb.toString()
    }

    fun num(n: Int): String = if (n < 0) "-" + digits((-n).toString()) else digits(n.toString())

    /** minutes since 00:00 (may be >= 1440 for after-midnight) -> "HH:mm" in Persian digits */
    fun time(minutes: Int): String {
        val m = ((minutes % 1440) + 1440) % 1440
        val h = m / 60
        val mm = m % 60
        return digits((if (h < 10) "0" else "") + h + ":" + (if (mm < 10) "0" else "") + mm)
    }

    /** "۱۱ دقیقه" or "۲ ساعت و ۱۵ دقیقه" */
    fun remaining(minutes: Int): String {
        if (minutes < 60) return num(minutes) + " دقیقه"
        val h = minutes / 60
        val m = minutes % 60
        return if (m == 0) num(h) + " ساعت" else num(h) + " ساعت و " + num(m) + " دقیقه"
    }

    private val WEEKDAYS_SHORT = arrayOf("ی", "د", "س", "چ", "پ", "ج", "ش")
    fun weekdayShort(cal: Calendar): String = WEEKDAYS_SHORT[cal.get(Calendar.DAY_OF_WEEK) - 1]

    fun weekday(cal: Calendar): String = WEEKDAYS[cal.get(Calendar.DAY_OF_WEEK) - 1]

    fun jalaliText(cal: Calendar): String {
        val j = toJalali(cal.get(Calendar.YEAR), cal.get(Calendar.MONTH) + 1, cal.get(Calendar.DAY_OF_MONTH))
        return weekday(cal) + " " + num(j[2]) + " " + JALALI_MONTHS[j[1] - 1]
    }

    fun hijriText(day: Int, month: Int): String {
        if (month !in 1..12) return ""
        return num(day) + " " + HIJRI_MONTHS[month - 1]
    }

    fun gregText(cal: Calendar): String =
        num(cal.get(Calendar.DAY_OF_MONTH)) + " " + GREG_MONTHS[cal.get(Calendar.MONTH)]

    /** Standard arithmetic Gregorian -> Solar Hijri conversion. Returns [year, month, day]. */
    fun toJalali(gy: Int, gm: Int, gd: Int): IntArray {
        val gdm = intArrayOf(0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334)
        val gy2 = if (gm > 2) gy + 1 else gy
        var days = 355666 + 365 * gy + (gy2 + 3) / 4 - (gy2 + 99) / 100 + (gy2 + 399) / 400 + gd + gdm[gm - 1]
        var jy = -1595 + 33 * (days / 12053)
        days %= 12053
        jy += 4 * (days / 1461)
        days %= 1461
        if (days > 365) {
            jy += (days - 1) / 365
            days = (days - 1) % 365
        }
        val jm: Int
        val jd: Int
        if (days < 186) {
            jm = 1 + days / 31
            jd = 1 + days % 31
        } else {
            jm = 7 + (days - 186) / 30
            jd = 1 + (days - 186) % 30
        }
        return intArrayOf(jy, jm, jd)
    }
}
