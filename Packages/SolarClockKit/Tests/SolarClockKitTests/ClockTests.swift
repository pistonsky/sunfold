import XCTest
import Foundation
import SolarClockKit

final class ClockTests: XCTestCase {
    let home = SolarSite(latitude: 53.63, longitude: 55.93)!
    func utc(_ s: String) -> Date { ISO8601DateFormatter().date(from: s)! }

    func testAnchorSecondsAndRollover() throws {
        let c = try home.cycle(containing: utc("2026-12-22T12:00:00Z"))
        for anchor in [0,6,12,18,24] {
            for delta in -1...1 {
                let tick = (anchor*3600+delta+86400)%86400
                let day = anchor*3600+delta < 0 ? try home.cycle(containing: c.midnight.addingTimeInterval(-1)) :
                    anchor*3600+delta >= 86400 ? try home.cycle(containing: c.nextMidnight) : c
                let t = try XCTUnwrap(day.instant(at: Double(tick)/3600))
                let m = try XCTUnwrap(SeasonalClock().live(home, at: t))
                XCTAssertEqual(m.reading.hour*3600+m.reading.minute*60+m.reading.second,tick)
                XCTAssertEqual(m.reading.fractionalHour * 3600, Double(tick), accuracy: 0.0001)
            }
        }
        XCTAssertGreaterThan(abs(c.noon.timeIntervalSince(c.sunrise!) - c.sunset!.timeIntervalSince(c.noon)),0.01)
    }

    func testIndependentLowerTransit() throws {
        // Sidereal angle minus apparent right ascension using low-order orbital elements.
        let c = try home.cycle(containing: utc("2026-06-21T08:00:00Z"))
        let rad = Double.pi / 180
        for date in [c.midnight, c.nextMidnight] {
            let d = date.timeIntervalSince1970 / 86400 - 10957.5
            let centuries = d/36525
            let gmst = 280.46061837 + 360.98564736629*d + 0.000387933*centuries*centuries
            let mean = 280.46646 + 36000.76983*centuries
            let anomaly = (357.52911 + 35999.05029*centuries)*rad
            let center = (1.914602-0.004817*centuries)*sin(anomaly) + 0.019993*sin(2*anomaly) + 0.000289*sin(3*anomaly)
            let lambda = (mean+center-0.00569-0.00478*sin((125.04-1934.136*centuries)*rad))*rad
            let ra = atan2(cos((23.43929-0.013004*centuries)*rad)*sin(lambda),cos(lambda))/rad
            XCTAssertEqual((gmst+home.longitude-ra-180).remainder(dividingBy: 360),0,accuracy:0.03)
        }
    }

    func testPreviewCannotChangeLiveOrTimeline() throws {
        let clock = SeasonalClock()
        for (date,minutes) in [("2026-12-22T08:00:00Z",37),("2026-06-21T08:00:00Z",85)] {
            let t = utc(date)
            let live = try XCTUnwrap(clock.live(home,at:t))
            let preview = try XCTUnwrap(live.pinned(17))
            XCTAssertEqual(preview.next.date.timeIntervalSince(preview.date)/60,Double(minutes),accuracy:0.5)
            XCTAssertEqual(clock.live(home, at:t)?.date,t)
            XCTAssertEqual(Slot.schedule(home,from:t).first?.moment?.date,t)
        }
        XCTAssertNil(clock.live(SolarSite(latitude:90,longitude:0)!, at:.now))
    }

    func testTimeline() throws {
        let t = utc("2026-12-22T11:00:00Z")
        XCTAssertNil(Slot.schedule(nil,from:t)[0].moment)
        let c = try home.cycle(containing:t)
        let slots = Slot.schedule(home,from:c.sunset!.addingTimeInterval(-2))
        XCTAssertTrue(slots[0].grouped)
        XCTAssertNil(slots.last?.moment)
        XCTAssertGreaterThan(slots.last!.date.timeIntervalSince(t),86400)
        XCTAssertEqual(slots.filter { $0.date == c.nextMidnight }.count,1)
        for (a,b) in zip(slots,slots.dropFirst()) {
            XCTAssertGreaterThanOrEqual(b.date.timeIntervalSince(a.date),300)
            XCTAssertEqual(a.end,b.date)
            XCTAssertEqual(a.moment?.reading.hour,c.contains(a.date) ? c.reading(at:a.date)?.hour :
                            try home.cycle(containing:a.date).reading(at:a.date)?.hour)
        }
        let short = try XCTUnwrap((0..<1000).compactMap { i -> SolarSite? in
            let s = SolarSite(latitude:67.2+Double(i)*0.0002,longitude:0)!
            guard let cycle = try? s.cycle(containing:t), let sunset = cycle.sunset,
                  sunset.timeIntervalSince(cycle.noon) < 1800 else { return nil }
            return s
        }.first)
        let noon = try short.cycle(containing:t).noon
        let brief = Slot.schedule(short,from:noon)
        XCTAssertTrue(brief[0].grouped)
        XCTAssertTrue(zip(brief,brief.dropFirst()).allSatisfy { $1.date.timeIntervalSince($0.date) >= 300 })
        let late = slots.last!.date.addingTimeInterval(600)
        XCTAssertEqual(Slot.schedule(home,from:late)[0].moment?.date,late)
    }

    func testDateLineAndZoneIndependence() throws {
        let t = utc("2026-01-01T00:00:00Z")
        let c = try home.cycle(containing:t)
        XCTAssertLessThan(c.midnight,t)
        for zone in ["Pacific/Honolulu","Asia/Yekaterinburg","Pacific/Kiritimati"] {
            var cal = Calendar(identifier:.gregorian)
            cal.timeZone = TimeZone(identifier:zone)!
            let parts = cal.dateComponents([.year,.month,.day,.hour,.minute,.second],from:t)
            XCTAssertEqual(try home.cycle(containing:cal.date(from:parts)!),c)
        }
        XCTAssertEqual(try SolarSite(latitude:0,longitude:180)!.cycle(containing:t),
                       try SolarSite(latitude:0,longitude:-180)!.cycle(containing:t))
    }
}
