import Foundation

/// A day runs from one lower meridian transit up to (excluding) the next.
public struct SolarCycle: Sendable, Equatable {
    public enum State: Sendable, Equatable {
        case regular, polarDay, polarNight, transition
    }
    public enum Problem: Error { case outOfRange, invalidAnchors }
    public let midnight: Date
    public let sunrise: Date?
    public let noon: Date
    public let sunset: Date?
    public let nextMidnight: Date
    public let state: State

    public init(midnight: Date, sunrise: Date, noon: Date, sunset: Date, nextMidnight: Date) throws {
        guard midnight < sunrise, sunrise < noon, noon < sunset, sunset < nextMidnight,
              nextMidnight.timeIntervalSince(midnight).isFinite else { throw Problem.invalidAnchors }
        self.midnight = midnight
        self.sunrise = sunrise
        self.noon = noon
        self.sunset = sunset
        self.nextMidnight = nextMidnight
        state = .regular
    }

    internal init(start: Date, transit: Date, end: Date, fallback: State) {
        midnight = start
        noon = transit
        nextMidnight = end
        sunrise = nil
        sunset = nil
        state = fallback
    }

    public struct Reading: Sendable {
        public let hour: Int
        public let minute: Int
        public let second: Int
        public let fractionalHour: Double
        public let interval: ClosedRange<Date>
        public var realSecondsPerHour: Double { interval.upperBound.timeIntervalSince(interval.lowerBound) }
        public var speed: Double { 3600 / realSecondsPerHour }
    }

    public func contains(_ instant: Date) -> Bool {
        midnight <= instant && instant < nextMidnight
    }

    private var anchors: [Date] {
        if let sunrise, let sunset { return [midnight, sunrise, noon, sunset, nextMidnight] }
        return [midnight, noon, nextMidnight]
    }

    /// The end point 24 is available for constructing intervals only.
    public func instant(at hour: Double) -> Date? {
        guard (0...24).contains(hour) else { return nil }
        if hour == 24 { return nextMidnight }
        let dates = anchors
        let width = 24.0 / Double(dates.count - 1)
        let index = Int(hour / width)
        let fraction = (hour - Double(index) * width) / width
        return dates[index].addingTimeInterval(dates[index+1].timeIntervalSince(dates[index]) * fraction)
    }

    public func reading(at time: Date) -> Reading? {
        guard contains(time) else { return nil }
        let dates = anchors
        guard let upper = dates.firstIndex(where: { time < $0 }) else { return nil }
        let start = dates[upper-1]
        let width = 24.0 / Double(dates.count - 1)
        let fraction = time.timeIntervalSince(start) / dates[upper].timeIntervalSince(start)
        let h = min((Double(upper-1) + fraction) * width, Double(24).nextDown)
        // An inverse-mapped boundary can differ by a fraction of one Date ULP.
        var tick = min(86399, Int(h * 3600))
        if tick < 86399, let next = instant(at: Double(tick+1) / 3600), next <= time { tick += 1 }
        if tick > 0, let current = instant(at: Double(tick) / 3600), current > time { tick -= 1 }
        let hour = tick / 3600
        guard let a = instant(at: Double(hour)), let b = instant(at: Double(hour+1)), b > a else { return nil }
        return Reading(hour: hour, minute: tick / 60 % 60, second: tick % 60, fractionalHour: h, interval: a...b)
    }
}
