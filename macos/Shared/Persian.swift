import Foundation

/// Persian text helpers: digits, names, and Gregorian -> Jalali conversion.
/// A direct port of app/src/main/java/ir/azanwidget/Fa.kt so both apps show identical strings.
enum Fa {
    private static let digitsTable = Array("۰۱۲۳۴۵۶۷۸۹")
    private static let weekdays = ["یکشنبه", "دوشنبه", "سه‌شنبه", "چهارشنبه", "پنجشنبه", "جمعه", "شنبه"]
    private static let weekdaysShort = ["ی", "د", "س", "چ", "پ", "ج", "ش"]
    private static let jalaliMonths = [
        "فروردین", "اردیبهشت", "خرداد", "تیر", "مرداد", "شهریور",
        "مهر", "آبان", "آذر", "دی", "بهمن", "اسفند"
    ]
    private static let hijriMonths = [
        "محرم", "صفر", "ربیع‌الاول", "ربیع‌الثانی", "جمادی‌الاول", "جمادی‌الثانی",
        "رجب", "شعبان", "رمضان", "شوال", "ذی‌القعده", "ذی‌الحجه"
    ]
    private static let gregMonths = [
        "ژانویه", "فوریه", "مارس", "آوریل", "مه", "ژوئن",
        "ژوئیه", "اوت", "سپتامبر", "اکتبر", "نوامبر", "دسامبر"
    ]

    static func digits(_ s: String) -> String {
        var out = String()
        out.reserveCapacity(s.count)
        for c in s {
            if let d = c.wholeNumberValue, c.isNumber, c.isASCII {
                out.append(digitsTable[d])
            } else {
                out.append(c)
            }
        }
        return out
    }

    static func num(_ n: Int) -> String {
        n < 0 ? "-" + digits(String(-n)) : digits(String(n))
    }

    /// minutes since 00:00 (may be >= 1440 for after-midnight) -> "HH:mm" in Persian digits
    static func time(_ minutes: Int) -> String {
        let m = ((minutes % 1440) + 1440) % 1440
        let h = m / 60
        let mm = m % 60
        return digits((h < 10 ? "0" : "") + String(h) + ":" + (mm < 10 ? "0" : "") + String(mm))
    }

    /// "۱۱ دقیقه" or "۲ ساعت و ۱۵ دقیقه"
    static func remaining(_ minutes: Int) -> String {
        if minutes < 60 { return num(minutes) + " دقیقه" }
        let h = minutes / 60
        let m = minutes % 60
        return m == 0 ? num(h) + " ساعت" : num(h) + " ساعت و " + num(m) + " دقیقه"
    }

    static func weekdayShort(_ date: Date, calendar: Calendar) -> String {
        weekdaysShort[calendar.component(.weekday, from: date) - 1]
    }

    static func weekday(_ date: Date, calendar: Calendar) -> String {
        weekdays[calendar.component(.weekday, from: date) - 1]
    }

    static func jalaliText(_ date: Date, calendar: Calendar) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let j = toJalali(gy: comps.year ?? 1970, gm: comps.month ?? 1, gd: comps.day ?? 1)
        return weekday(date, calendar: calendar) + " " + num(j[2]) + " " + jalaliMonths[j[1] - 1]
    }

    static func hijriText(day: Int, month: Int) -> String {
        guard (1...12).contains(month) else { return "" }
        return num(day) + " " + hijriMonths[month - 1]
    }

    static func gregText(_ date: Date, calendar: Calendar) -> String {
        let comps = calendar.dateComponents([.month, .day], from: date)
        return num(comps.day ?? 1) + " " + gregMonths[(comps.month ?? 1) - 1]
    }

    /// Standard arithmetic Gregorian -> Solar Hijri conversion. Returns [year, month, day].
    static func toJalali(gy: Int, gm: Int, gd: Int) -> [Int] {
        let gdm = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]
        let gy2 = gm > 2 ? gy + 1 : gy
        var days = 355666 + 365 * gy + (gy2 + 3) / 4 - (gy2 + 99) / 100 + (gy2 + 399) / 400 + gd + gdm[gm - 1]
        var jy = -1595 + 33 * (days / 12053)
        days %= 12053
        jy += 4 * (days / 1461)
        days %= 1461
        if days > 365 {
            jy += (days - 1) / 365
            days = (days - 1) % 365
        }
        let jm: Int
        let jd: Int
        if days < 186 {
            jm = 1 + days / 31
            jd = 1 + days % 31
        } else {
            jm = 7 + (days - 186) / 30
            jd = 1 + (days - 186) % 30
        }
        return [jy, jm, jd]
    }
}
