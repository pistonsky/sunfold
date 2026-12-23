import Foundation
import XCTest
@testable import SolarClockKit

final class SolarTests: XCTestCase {
    private let home = SolarSite(latitude: 53.63, longitude: 55.93)!
    private func utc(_ text: String) -> Date { ISO8601DateFormatter().date(from: text)! }

    func testFourAnchorsAndAsymmetricSlopes() throws {
        let t = utc("2026-12-22T00:00:00Z")
        func plus(_ h: Double) -> Date { t.addingTimeInterval(3600*h) }
        let cycle = try SolarCycle(midnight: t, sunrise: plus(8), noon: plus(12),
                                   sunset: plus(17), nextMidnight: plus(24.01))
        for (h,real) in [(0,0.0),(3,4),(6,8),(9,10),(12,12),(15,14.5),(18,17),(21,20.505)] {
            let r = try XCTUnwrap(cycle.reading(at: plus(real)))
            XCTAssertEqual(r.hour, h)
            XCTAssertEqual(r.minute, 0)
            XCTAssertEqual(r.second, 0)
            XCTAssertEqual(cycle.instant(at: Double(h)), plus(real))
        }
        XCTAssertEqual(try XCTUnwrap(cycle.reading(at: plus(10))).speed, 1.5, accuracy: 1e-8)
        XCTAssertEqual(try XCTUnwrap(cycle.reading(at: plus(15))).realSecondsPerHour, 3000, accuracy: 1e-6)
        XCTAssertNil(cycle.reading(at: plus(24.01)))
        XCTAssertNil(cycle.reading(at: plus(-1)))
    }

    func testPublishedEvents() throws {
        // Minute-rounded timeanddate.com/sun tables. See the handoff for URLs.
        let ny = SolarSite(latitude: 40.7128, longitude: -74.006)!
        for (site, day, rise, noon, set) in [
            (home,"2026-12-22","04:31","08:14","11:57"),
            (home,"2026-06-21","23:45","08:17","16:49"),
            (ny,  "2026-03-08","11:18","17:06","22:55")
        ] {
            let cycle = try site.cycle(containing: utc(day+"T"+noon+":00Z"))
            let riseDay = day == "2026-06-21" ? "2026-06-20" : day
            for (actual, expected) in [(try XCTUnwrap(cycle.sunrise), riseDay+"T"+rise),
                                        (cycle.noon, day+"T"+noon),
                                        (try XCTUnwrap(cycle.sunset), day+"T"+set)] {
                XCTAssertEqual(actual.timeIntervalSince(utc(expected+":00Z")), 0, accuracy: 120, expected)
            }
        }
    }

    func testRoundTripsAndAdjacentDays() throws {
        for longitude in [-180.0,-75,0,55.93,179.999,180] {
            let site = SolarSite(latitude: 51.52, longitude: longitude)!
            let c = try site.cycle(containing: utc("2026-03-20T00:03:00Z"))
            let next = try site.cycle(containing: c.nextMidnight)
            XCTAssertEqual(next.midnight,c.nextMidnight)
            XCTAssertEqual(try site.cycle(containing: c.midnight), c)
            XCTAssertEqual(c.reading(at: c.nextMidnight.addingTimeInterval(-0.001))?.hour,23)
            XCTAssertEqual(next.reading(at: c.nextMidnight)?.hour,0)
            var previous = c.midnight.addingTimeInterval(-1)
            for minute in 0..<1440 {
                let t = try XCTUnwrap(c.instant(at: Double(minute)/60))
                let r = try XCTUnwrap(c.reading(at: t))
                XCTAssertGreaterThan(t,previous)
                XCTAssertEqual(r.hour*60 + r.minute, minute)
                XCTAssertEqual(r.second,0)
                XCTAssertTrue(r.interval.contains(t))
                XCTAssertEqual(try XCTUnwrap(c.instant(at: r.fractionalHour)).timeIntervalSince(t),0,accuracy:0.001)
                previous = t
            }
        }
    }

    func testPolarAndTransition() throws {
        let north = SolarSite(latitude:69.6492,longitude:18.9553)!
        let summer = try north.cycle(containing: utc("2026-06-21T12:00:00Z"))
        let winter = try north.cycle(containing: utc("2026-12-22T12:00:00Z"))
        XCTAssertEqual(summer.state,.polarDay)
        XCTAssertEqual(winter.state,.polarNight)
        let start = utc("2026-05-01T12:00:00Z")
        let may = try (0..<31).map { try north.cycle(containing: start.addingTimeInterval(Double($0)*86400)) }
        let transition = try XCTUnwrap(may.first(where: { $0.state == .transition }))
        for cycle in [summer, winter, transition] {
            XCTAssertNil(cycle.sunrise)
            XCTAssertNil(cycle.sunset)
            XCTAssertEqual(cycle.reading(at: cycle.noon)?.hour,12)
            XCTAssertEqual(cycle.reading(at: cycle.midnight)?.hour,0)
        }
    }

    func testSouthernHemisphereReversesPace() throws {
        let sydney = SolarSite(latitude:-33.8688,longitude:151.2093)!
        let date = utc("2026-12-22T06:00:00Z")
        let south = try sydney.cycle(containing: date)
        let north = try home.cycle(containing: date)
        XCTAssertLessThan(try XCTUnwrap(south.reading(at: south.noon)).speed,1)
        XCTAssertGreaterThan(try XCTUnwrap(north.reading(at: north.noon)).speed,1)
    }

    func testDSTDoesNotChangeElapsedTime() throws {
        let ny = SolarSite(latitude:40.7128,longitude:-74.006)!
        for text in ["2026-03-08T06:59:59Z","2026-11-01T05:59:59Z"] {
            let t = utc(text)
            let c = try ny.cycle(containing:t)
            let r = try XCTUnwrap(c.reading(at:t))
            let later = try XCTUnwrap(c.reading(at:t.addingTimeInterval(2)))
            XCTAssertEqual((later.fractionalHour-r.fractionalHour)*3600,2*r.speed,accuracy:1e-5)
        }
    }

    func testInvalidInput() throws {
        XCTAssertNil(SolarSite(latitude:91,longitude:0))
        XCTAssertNil(SolarSite(latitude:0,longitude:.nan))
        XCTAssertThrowsError(try home.cycle(containing:.distantPast))
        let c = try home.cycle(containing:utc("2026-12-22T08:00:00Z"))
        XCTAssertNil(c.instant(at:.nan))
        XCTAssertNil(c.instant(at:-1))
        XCTAssertNil(c.instant(at:24.001))
        XCTAssertThrowsError(try SolarCycle(midnight:c.midnight, sunrise:c.noon, noon:c.noon,
                                           sunset:c.noon, nextMidnight:c.nextMidnight))
    }
}
