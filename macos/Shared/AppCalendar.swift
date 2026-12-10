import Foundation

/// The widget always works in Gregorian dates internally, because the prayer tables are keyed by
/// Gregorian yyyymmdd. `Calendar.current` can be the Persian calendar on this machine's locale,
/// which would break both the table lookup and the Jalali conversion, so never use it.
enum AppCalendar {
    static var gregorian: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone.current
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }
}
