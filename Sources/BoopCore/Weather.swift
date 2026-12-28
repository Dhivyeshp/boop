import Foundation

/// The weather now, from open-meteo.com.
public struct Weather: Equatable, Sendable {
    public struct Place: Codable, Equatable, Sendable {
        public let name: String
        public let latitude: Double
        public let longitude: Double

        public init(name: String, latitude: Double, longitude: Double) {
            (self.name, self.latitude, self.longitude) = (name, latitude, longitude)
        }
    }

    public let temperature: Double
    public let code: Int
    public let isDay: Bool
    public let high: Double
    public let low: Double

    public static func search(_ city: String) -> URL? {
        let name = city.trimmingCharacters(in: .whitespacesAndNewlines)
        var parts = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        parts?.queryItems = [URLQueryItem(name: "name", value: name), URLQueryItem(name: "count", value: "1")]
        return name.isEmpty ? nil : parts?.url
    }

    public static func place(from data: Data) -> Place? {
        struct Answer: Decodable { let results: [Place]? }
        return (try? JSONDecoder().decode(Answer.self, from: data))?.results?.first
    }

    /// A tenth of a degree is close enough for the weather, and says less about where someone is.
    public static func url(for place: Place, fahrenheit: Bool) -> URL? {
        func rough(_ value: Double) -> String { String(format: "%.1f", value) }
        var parts = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        parts?.queryItems = [
            URLQueryItem(name: "latitude", value: rough(place.latitude)), URLQueryItem(name: "longitude", value: rough(place.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code,is_day"),
            URLQueryItem(name: "daily", value: "temperature_2m_max,temperature_2m_min"), URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "forecast_days", value: "1"), URLQueryItem(name: "temperature_unit", value: fahrenheit ? "fahrenheit" : "celsius"),
        ]
        return parts?.url
    }

    public init?(_ data: Data) {
        struct Answer: Decodable {
            struct Current: Decodable { let temperature_2m: Double, weather_code: Int, is_day: Int }
            struct Daily: Decodable { let temperature_2m_max: [Double], temperature_2m_min: [Double] }
            let current: Current, daily: Daily
        }
        guard let answer = try? JSONDecoder().decode(Answer.self, from: data),
              let high = answer.daily.temperature_2m_max.first, let low = answer.daily.temperature_2m_min.first else { return nil }
        temperature = answer.current.temperature_2m
        code = answer.current.weather_code
        isDay = answer.current.is_day == 1
        (self.high, self.low) = (high, low)
    }

    public var words: String {
        switch code {
        case 0: return isDay ? "Sunny" : "Clear"
        case 1, 2: return "Partly cloudy"
        case 3: return "Cloudy"
        case 45, 48: return "Fog"
        case 51...57: return "Drizzle"
        case 61...67, 80...82: return "Rain"
        case 71...77, 85, 86: return "Snow"
        case 95...99: return "Thunderstorm"
        default: return "Weather"
        }
    }

    public var symbol: String {
        switch code {
        case 0: return isDay ? "sun.max.fill" : "moon.stars.fill"
        case 1, 2: return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...57: return "cloud.drizzle.fill"
        case 61...67, 80...82: return "cloud.rain.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }

    public static func degrees(_ value: Double) -> String { "\(Int(value.rounded()))°" }
}
