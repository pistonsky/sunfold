import Foundation
import SolarClockKit
import SwiftUI

struct Place: Codable, Hashable {
    let name: String
    let latitude: Double
    let longitude: Double
    let zoneID: String
    var fix: Date? = nil
    var example = false

    static let presets = [
        Place(name: "Sterlitamak", latitude: 53.63, longitude: 55.93, zoneID: "Asia/Yekaterinburg"),
        Place(name: "New York", latitude: 40.7128, longitude: -74.006, zoneID: "America/New_York"),
        Place(name: "Sydney", latitude: -33.8688, longitude: 151.2093, zoneID: "Australia/Sydney"),
        Place(name: "Tromsø", latitude: 69.6492, longitude: 18.9553, zoneID: "Europe/Oslo")
    ]
    static var sample: Place {
        var place = presets[0]
        place.example = true
        return place
    }
    var site: SolarSite { SolarSite(latitude: latitude, longitude: longitude)! }
    var zone: TimeZone { TimeZone(identifier: zoneID) ?? .current }
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone
        return c
    }
    func civil(_ date: Date, full: Bool = false) -> String {
        var style = Date.FormatStyle(date: full ? .abbreviated : .omitted, time: .shortened)
        style.timeZone = zone
        return date.formatted(style)
    }
    func offset(_ date: Date, from start: Date) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: start),
                                           to: calendar.startOfDay(for: date)).day ?? 0
        return days == 0 ? "" : String(format: " %+d", days)
    }
    static func decode(_ data: Data?) -> Place? {
        guard let data, let p = try? JSONDecoder().decode(Self.self, from: data),
              SolarSite(latitude: p.latitude, longitude: p.longitude) != nil,
              TimeZone(identifier: p.zoneID) != nil else { return nil }
        return p
    }
    static var shared: UserDefaults? {
        guard let id = Bundle.main.object(forInfoDictionaryKey: "SunfoldGroup") as? String,
              FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) != nil else { return nil }
        return UserDefaults(suiteName: id)
    }
}
extension Moment {
    var digits: String { String(format: "%02d:%02d", reading.hour, reading.minute) }
    var duration: String { String(localized: "1 hour = \(Int((reading.realSecondsPerHour / 60).rounded())) min") }
    var daylight: Bool {
        cycle.state == .polarDay || (cycle.state == .regular && (6..<18).contains(reading.hour))
    }
    var tint: Color { daylight ? Color(red: 1, green: 0.73, blue: 0.29) : Color(red: 0.43, green: 0.75, blue: 1) }
    var mode: LocalizedStringKey {
        switch cycle.state {
        case .regular: return "Seasonal time"
        case .polarDay: return "Polar day · Transit time"
        case .polarNight: return "Polar night · Transit time"
        case .transition: return "Transition · Transit time"
        }
    }
}
func event(_ h: Int) -> LocalizedStringKey {
    switch h {
    case 6: return "Sunrise"
    case 12: return "Solar noon"
    case 18: return "Sunset"
    case 0,24: return "Solar midnight"
    default: return "Until"
    }
}
