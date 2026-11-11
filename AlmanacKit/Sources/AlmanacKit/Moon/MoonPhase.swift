import Foundation

/// The moon on a given day, from the mean synodic month (good to within a day, enough for a glyph).
public struct MoonPhase: Equatable, Sendable {
    /// Days since the last new moon.
    public var age: Double
    /// 0…1
    public var illumination: Double
    public var name: String
    /// SF Symbol name.
    public var symbol: String

    static let synodicMonth = 29.530588853
    /// New moon of 2000-01-06 18:14 UTC.
    static let referenceNewMoon = Date(timeIntervalSince1970: 947_182_440)

    static let phases: [(name: String, symbol: String)] = [
        ("New Moon", "moonphase.new.moon"),
        ("Waxing Crescent", "moonphase.waxing.crescent"),
        ("First Quarter", "moonphase.first.quarter"),
        ("Waxing Gibbous", "moonphase.waxing.gibbous"),
        ("Full Moon", "moonphase.full.moon"),
        ("Waning Gibbous", "moonphase.waning.gibbous"),
        ("Last Quarter", "moonphase.last.quarter"),
        ("Waning Crescent", "moonphase.waning.crescent"),
    ]

    /// Evaluated at local noon, so a day shows one phase however late you look at it.
    public static func on(_ date: Date, calendar: Calendar = .current) -> MoonPhase {
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
        let days = noon.timeIntervalSince(referenceNewMoon) / 86_400
        let age = (days.truncatingRemainder(dividingBy: synodicMonth) + synodicMonth)
            .truncatingRemainder(dividingBy: synodicMonth)
        let illumination = (1 - cos(2 * .pi * age / synodicMonth)) / 2
        let bucket = Int((age / (synodicMonth / 8)).rounded()) % 8
        let phase = phases[bucket]
        return MoonPhase(age: age, illumination: illumination, name: phase.name, symbol: phase.symbol)
    }
}
