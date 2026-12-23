import Foundation

public struct Moment {
    public let cycle: SolarCycle
    public let date: Date
    public let reading: SolarCycle.Reading

    public init?(_ cycle: SolarCycle, at date: Date) {
        guard let reading = cycle.reading(at: date) else { return nil }
        self.cycle = cycle
        self.date = date
        self.reading = reading
    }

    public func pinned(_ hour: Double) -> Moment? {
        cycle.instant(at: hour).flatMap { Moment(cycle, at: $0) }
    }

    public var next: (hour: Int, date: Date) {
        let step = cycle.state == .regular ? 6 : 12
        let h = (reading.hour / step + 1) * step
        return (h, cycle.instant(at: Double(h))!)
    }
}

/// One instance per view or timeline request. Confine to the caller's queue.
public final class SeasonalClock {
    private var cache: (SolarSite, SolarCycle)?
    public init() {}
    public func invalidate() { cache = nil }
    public func live(_ site: SolarSite, at date: Date) -> Moment? {
        guard abs(site.latitude) < 90 else { return nil }
        if let (key, cycle) = cache, key == site, cycle.contains(date) {
            return Moment(cycle, at: date)
        }
        guard let cycle = try? site.cycle(containing: date) else { return nil }
        cache = (site, cycle)
        return Moment(cycle, at: date)
    }
}

public struct Slot {
    public let date: Date
    public let moment: Moment?
    public let endHour: Int
    public let end: Date
    public var grouped: Bool { endHour != (moment?.reading.hour ?? -1) + 1 }

    public static func schedule(_ site: SolarSite?, from start: Date) -> [Slot] {
        let clock = SeasonalClock()
        var result = [Slot]()
        var cursor = start
        while let site, cursor.timeIntervalSince(start) < 30 * 3600,
              let m = clock.live(site, at: cursor) {
            let r = m.reading
            var end = r.interval.upperBound
            var hour = r.hour + 1
            // Keep the current event visible across brief hours and late starts.
            while end.timeIntervalSince(cursor) < 300, hour < 24 {
                hour += 1
                end = m.cycle.instant(at: Double(hour))!
            }
            result.append(Slot(date: cursor, moment: m, endHour: hour, end: end))
            cursor = max(end, cursor.addingTimeInterval(300))
        }
        result.append(Slot(date: cursor, moment: nil, endHour: 0, end: cursor))
        return result
    }
}
