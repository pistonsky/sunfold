import Foundation

/// Standard unobstructed sea-level horizon. Coordinates in degrees, east positive.
/// USNO solar coordinates and equation of time: https://aa.usno.navy.mil/faq/sun_approx
/// Event definitions: https://aa.usno.navy.mil/faq/RST_defs
public struct SolarSite: Sendable, Equatable {
    public let latitude: Double
    public let longitude: Double

    public init?(latitude: Double, longitude: Double) {
        guard (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        self.latitude = latitude
        self.longitude = longitude == 180 ? -180 : longitude
    }

    private static let day = 86400.0
    private static let radians = Double.pi / 180
    private static func sun(_ t: Double) -> (correction: Double, declination: Double) {
        let days = (t - 946728000) / day
        let g = (357.529 + 0.98560028 * days) * radians
        let q = (280.459 + 0.98564736 * days) * radians
        let lambda = q + (1.915 * sin(g) + 0.020 * sin(2*g)) * radians
        let e = (23.439 - 0.00000036 * days) * radians
        let ra = atan2(cos(e) * sin(lambda), cos(lambda))
        let equationSeconds = (q - ra).remainder(dividingBy: 2 * .pi) * day / (2 * .pi)
        return (equationSeconds, asin(sin(e) * sin(lambda)))
    }

    private func transit(mean: Double) -> Double {
        var t = mean
        for _ in 0..<5 { t = mean - Self.sun(t).correction }
        return t
    }

    private func altitudeResidual(_ t: Double) -> Double {
        let sun = Self.sun(t)
        let phase = (t.truncatingRemainder(dividingBy: Self.day) + sun.correction + longitude * 240)
        let angle = (phase / Self.day - 0.5) * 2 * .pi
        let phi = latitude * Self.radians
        return sin(phi) * sin(sun.declination) + cos(phi) * cos(sun.declination) * cos(angle)
            + sin((50.0 / 60) * Self.radians)
    }

    private func crossing(_ a: Double, _ b: Double, rising: Bool) -> Double {
        var left = a, right = b
        for _ in 0..<40 {
            let t = (left + right) / 2
            if (altitudeResidual(t) > 0) == rising { right = t } else { left = t }
        }
        return (left + right) / 2
    }

    /// Build on location change or cycle rollover, then cache. Never use local calendar days here.
    public func cycle(containing date: Date) throws -> SolarCycle {
        let t = date.timeIntervalSince1970
        guard (-5364662400.0..<7258118400.0).contains(t) else { throw SolarCycle.Problem.outOfRange }
        let shift = longitude * 240
        var dayIndex = floor((t + shift) / Self.day)
        func lower(_ index: Double) -> Double { transit(mean: index * Self.day - shift) }
        func dateAt(_ x: Double) -> Date { Date(timeIntervalSince1970: x) }
        if date < dateAt(lower(dayIndex)) { dayIndex -= 1 }
        else if date >= dateAt(lower(dayIndex+1)) { dayIndex += 1 }
        let a = lower(dayIndex)
        let b = transit(mean: (dayIndex+0.5) * Self.day - shift)
        let c = lower(dayIndex+1)
        let start = dateAt(a), noon = dateAt(b), end = dateAt(c)
        let x = altitudeResidual(a), y = altitudeResidual(b), z = altitudeResidual(c)
        if x < 0 && y > 0 && z < 0 {
            return try SolarCycle(midnight: start, sunrise: dateAt(crossing(a,b,rising:true)),
                noon: noon, sunset: dateAt(crossing(b,c,rising:false)), nextMidnight: end)
        }
        // Leave a conservative margin near tangencies. Missing events are never synthesized.
        let margin = sin(0.05 * Self.radians)
        let state: SolarCycle.State
        if min(x,y,z) > margin { state = .polarDay }
        else if max(x,y,z) < -margin { state = .polarNight }
        else { state = .transition }
        return SolarCycle(start: start, transit: noon, end: end, fallback: state)
    }
}
