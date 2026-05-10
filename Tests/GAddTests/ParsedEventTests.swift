import XCTest
#if SWIFT_PACKAGE
@testable import GAddCore
#else
@testable import GAdd
#endif

final class ParsedEventTests: XCTestCase {
    func testDurationMinutesNinety() {
        let start = Date(timeIntervalSince1970: 0)
        let end = start.addingTimeInterval(90 * 60)
        let e = ParsedEvent(title: "x", start: start, end: end, allDay: false, rrule: nil)
        XCTAssertEqual(e.durationMinutes, 90)
    }

    func testDurationMinutesNeverNegative() {
        let start = Date(timeIntervalSince1970: 1000)
        let end = start.addingTimeInterval(-60)
        let e = ParsedEvent(title: "x", start: start, end: end, allDay: false, rrule: nil)
        XCTAssertEqual(e.durationMinutes, 0)
    }
}
