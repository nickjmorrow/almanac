import Foundation
import CoreLocation
import WeatherKit

public enum WeatherProvider {
    /// WeatherKit's daily forecast (10 days), in the locale's temperature unit.
    public static func forecast(latitude: Double, longitude: Double) async throws -> [DayForecast] {
        let location = CLLocation(latitude: latitude, longitude: longitude)
        let daily = try await WeatherService.shared.weather(for: location, including: .daily)
        let unit = UnitTemperature(forLocale: .current)
        let calendar = Calendar.current
        return daily.forecast.prefix(10).map { day in
            DayForecast(
                date: calendar.startOfDay(for: day.date),
                symbol: day.symbolName,
                high: day.highTemperature.converted(to: unit).value,
                low: day.lowTemperature.converted(to: unit).value,
                precipChance: day.precipitationChance,
                sunrise: day.sun.sunrise,
                sunset: day.sun.sunset
            )
        }
    }
}
