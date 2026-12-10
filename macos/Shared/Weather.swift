import Foundation

enum HTTP {
    static func get(_ url: URL, timeout: TimeInterval = 15) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        request.setValue("AzanWidget/1.0 (macOS)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw URLError(.badServerResponse)
        }
        return data
    }
}

/// Weather from Open-Meteo (open data, no key). Same endpoint and payload as the Android app.
enum WeatherService {
    static func fetch(lat: Double, lon: Double) async throws -> (WeatherData, String) {
        let urlString = String(
            format: "https://api.open-meteo.com/v1/forecast?latitude=%.4f&longitude=%.4f"
                + "&current=weather_code,temperature_2m"
                + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"
                + "&timezone=auto&forecast_days=7",
            lat, lon
        )
        guard let url = URL(string: urlString) else { throw URLError(.badURL) }
        let data = try await HTTP.get(url)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let daily = root["daily"] as? [String: Any],
              let dates = daily["time"] as? [String],
              let codes = daily["weather_code"] as? [Any],
              let maxs = daily["temperature_2m_max"] as? [Any],
              let mins = daily["temperature_2m_min"] as? [Any] else {
            throw URLError(.cannotParseResponse)
        }

        func intValue(_ any: Any?) -> Int {
            if let n = any as? NSNumber { return Int(n.doubleValue.rounded()) }
            if let d = any as? Double { return Int(d.rounded()) }
            return 0
        }
        func isNull(_ any: Any?) -> Bool { any is NSNull || any == nil }

        let max0 = intValue(maxs.first)
        let min0 = intValue(mins.first)

        let current = root["current"] as? [String: Any]
        let code: Int
        if let c = current?["weather_code"] as? NSNumber {
            code = c.intValue
        } else {
            code = isNull(codes.first) ? 3 : intValue(codes.first)
        }
        let curT: Int
        if let c = current?["temperature_2m"] as? NSNumber {
            curT = Int(c.doubleValue.rounded())
        } else {
            curT = (max0 + min0) / 2
        }

        let weather = WeatherData(code: code, cur: curT, max: max0, min: min0, time: Date())

        let rains = daily["precipitation_probability_max"] as? [Any]
        var forecast = dates.first?.replacingOccurrences(of: "-", with: "") ?? ""
        forecast += ";"
        for i in 0..<dates.count {
            if i > 0 { forecast += "|" }
            let rain = (rains == nil || i >= rains!.count || isNull(rains![i])) ? -1 : intValue(rains![i])
            let c = (i < codes.count && !isNull(codes[i])) ? intValue(codes[i]) : 3
            let mx = i < maxs.count ? intValue(maxs[i]) : 0
            let mn = i < mins.count ? intValue(mins[i]) : 0
            forecast += "\(c),\(mx),\(mn),\(rain)"
        }
        return (weather, forecast)
    }
}
