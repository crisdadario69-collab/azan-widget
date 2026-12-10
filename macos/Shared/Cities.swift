import Foundation

struct City {
    let id: String
    let fa: String
    let lat: Double
    let lon: Double
}

/// Iran's 31 provincial capitals. Built-in tables (Tables/<id>.txt) exist for each.
enum Cities {
    static let tehran = City(id: "tehran", fa: "تهران", lat: 35.6892, lon: 51.3890)

    static let all: [City] = [
        tehran,
        City(id: "mashhad", fa: "مشهد", lat: 36.2605, lon: 59.6168),
        City(id: "isfahan", fa: "اصفهان", lat: 32.6546, lon: 51.6680),
        City(id: "tabriz", fa: "تبریز", lat: 38.0800, lon: 46.2919),
        City(id: "shiraz", fa: "شیراز", lat: 29.5918, lon: 52.5837),
        City(id: "ahvaz", fa: "اهواز", lat: 31.3183, lon: 48.6706),
        City(id: "karaj", fa: "کرج", lat: 35.8400, lon: 50.9391),
        City(id: "qom", fa: "قم", lat: 34.6399, lon: 50.8759),
        City(id: "kermanshah", fa: "کرمانشاه", lat: 34.3142, lon: 47.0650),
        City(id: "urmia", fa: "ارومیه", lat: 37.5527, lon: 45.0761),
        City(id: "rasht", fa: "رشت", lat: 37.2808, lon: 49.5832),
        City(id: "zahedan", fa: "زاهدان", lat: 29.4963, lon: 60.8629),
        City(id: "kerman", fa: "کرمان", lat: 30.2832, lon: 57.0788),
        City(id: "hamadan", fa: "همدان", lat: 34.7983, lon: 48.5148),
        City(id: "arak", fa: "اراک", lat: 34.0954, lon: 49.7013),
        City(id: "yazd", fa: "یزد", lat: 31.8974, lon: 54.3569),
        City(id: "ardabil", fa: "اردبیل", lat: 38.2498, lon: 48.2933),
        City(id: "bandarabbas", fa: "بندرعباس", lat: 27.1832, lon: 56.2666),
        City(id: "qazvin", fa: "قزوین", lat: 36.2688, lon: 50.0041),
        City(id: "zanjan", fa: "زنجان", lat: 36.6736, lon: 48.4787),
        City(id: "sanandaj", fa: "سنندج", lat: 35.3219, lon: 46.9862),
        City(id: "khorramabad", fa: "خرم‌آباد", lat: 33.4878, lon: 48.3558),
        City(id: "gorgan", fa: "گرگان", lat: 36.8456, lon: 54.4393),
        City(id: "sari", fa: "ساری", lat: 36.5633, lon: 53.0601),
        City(id: "bushehr", fa: "بوشهر", lat: 28.9234, lon: 50.8203),
        City(id: "birjand", fa: "بیرجند", lat: 32.8649, lon: 59.2262),
        City(id: "bojnurd", fa: "بجنورد", lat: 37.4747, lon: 57.3290),
        City(id: "ilam", fa: "ایلام", lat: 33.6374, lon: 46.4227),
        City(id: "shahrekord", fa: "شهرکرد", lat: 32.3256, lon: 50.8644),
        City(id: "yasuj", fa: "یاسوج", lat: 30.6682, lon: 51.5880),
        City(id: "semnan", fa: "سمنان", lat: 35.5729, lon: 53.3971),
    ]

    static func byID(_ id: String) -> City? {
        all.first { $0.id == id }
    }

    static func nearest(lat: Double, lon: Double) -> City {
        var best = tehran
        var bestD = Double.greatestFiniteMagnitude
        for c in all {
            let d = distance(lat1: lat, lon1: lon, lat2: c.lat, lon2: c.lon)
            if d < bestD {
                bestD = d
                best = c
            }
        }
        return best
    }
}

/// Great-circle distance in metres (same semantics as Android's Location.distanceBetween).
func distance(lat1: Double, lon1: Double, lat2: Double, lon2: Double) -> Double {
    let r = 6_371_008.8
    let p1 = lat1 * .pi / 180
    let p2 = lat2 * .pi / 180
    let dp = (lat2 - lat1) * .pi / 180
    let dl = (lon2 - lon1) * .pi / 180
    let a = sin(dp / 2) * sin(dp / 2) + cos(p1) * cos(p2) * sin(dl / 2) * sin(dl / 2)
    return 2 * r * asin(min(1, sqrt(a)))
}
