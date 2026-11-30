package ir.azanwidget

import android.location.Location

class City(val id: String, val fa: String, val lat: Double, val lon: Double)

/** Iran's 31 provincial capitals. Built-in tables (assets/tables/<id>.txt) exist for each. */
object Cities {
    val TEHRAN = City("tehran", "تهران", 35.6892, 51.3890)

    val ALL = listOf(
        TEHRAN,
        City("mashhad", "مشهد", 36.2605, 59.6168),
        City("isfahan", "اصفهان", 32.6546, 51.6680),
        City("tabriz", "تبریز", 38.0800, 46.2919),
        City("shiraz", "شیراز", 29.5918, 52.5837),
        City("ahvaz", "اهواز", 31.3183, 48.6706),
        City("karaj", "کرج", 35.8400, 50.9391),
        City("qom", "قم", 34.6399, 50.8759),
        City("kermanshah", "کرمانشاه", 34.3142, 47.0650),
        City("urmia", "ارومیه", 37.5527, 45.0761),
        City("rasht", "رشت", 37.2808, 49.5832),
        City("zahedan", "زاهدان", 29.4963, 60.8629),
        City("kerman", "کرمان", 30.2832, 57.0788),
        City("hamadan", "همدان", 34.7983, 48.5148),
        City("arak", "اراک", 34.0954, 49.7013),
        City("yazd", "یزد", 31.8974, 54.3569),
        City("ardabil", "اردبیل", 38.2498, 48.2933),
        City("bandarabbas", "بندرعباس", 27.1832, 56.2666),
        City("qazvin", "قزوین", 36.2688, 50.0041),
        City("zanjan", "زنجان", 36.6736, 48.4787),
        City("sanandaj", "سنندج", 35.3219, 46.9862),
        City("khorramabad", "خرم‌آباد", 33.4878, 48.3558),
        City("gorgan", "گرگان", 36.8456, 54.4393),
        City("sari", "ساری", 36.5633, 53.0601),
        City("bushehr", "بوشهر", 28.9234, 50.8203),
        City("birjand", "بیرجند", 32.8649, 59.2262),
        City("bojnurd", "بجنورد", 37.4747, 57.3290),
        City("ilam", "ایلام", 33.6374, 46.4227),
        City("shahrekord", "شهرکرد", 32.3256, 50.8644),
        City("yasuj", "یاسوج", 30.6682, 51.5880),
        City("semnan", "سمنان", 35.5729, 53.3971)
    )

    fun nearest(lat: Double, lon: Double): City {
        var best = TEHRAN
        var bestD = Float.MAX_VALUE
        for (c in ALL) {
            val d = dist(lat, lon, c.lat, c.lon)
            if (d < bestD) {
                bestD = d
                best = c
            }
        }
        return best
    }
}

fun dist(lat1: Double, lon1: Double, lat2: Double, lon2: Double): Float {
    val r = FloatArray(1)
    Location.distanceBetween(lat1, lon1, lat2, lon2, r)
    return r[0]
}
