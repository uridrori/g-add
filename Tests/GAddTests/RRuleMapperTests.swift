import XCTest
import EventKit
#if SWIFT_PACKAGE
@testable import GAddCore
#else
@testable import GAdd
#endif

final class RRuleMapperTests: XCTestCase {
    func testWeeklyWithBYDAY() throws {
        let rule = try XCTUnwrap(RRuleMapper.toEKRecurrenceRule("FREQ=WEEKLY;BYDAY=MO,WE,FR"))
        XCTAssertEqual(rule.frequency, .weekly)
        XCTAssertEqual(rule.interval, 1)
        let days = rule.daysOfTheWeek?.map { $0.dayOfTheWeek } ?? []
        XCTAssertEqual(Set(days), Set([.monday, .wednesday, .friday]))
    }

    func testDailyWithInterval() throws {
        let rule = try XCTUnwrap(RRuleMapper.toEKRecurrenceRule("FREQ=DAILY;INTERVAL=2"))
        XCTAssertEqual(rule.frequency, .daily)
        XCTAssertEqual(rule.interval, 2)
    }

    func testWeeklyWithCount() throws {
        let rule = try XCTUnwrap(RRuleMapper.toEKRecurrenceRule("FREQ=WEEKLY;COUNT=4"))
        XCTAssertEqual(rule.frequency, .weekly)
        XCTAssertEqual(rule.recurrenceEnd?.occurrenceCount, 4)
    }

    func testYearlyWithUntil() throws {
        let rule = try XCTUnwrap(RRuleMapper.toEKRecurrenceRule("FREQ=YEARLY;UNTIL=20271231T000000Z"))
        XCTAssertEqual(rule.frequency, .yearly)
        XCTAssertNotNil(rule.recurrenceEnd?.endDate)
    }

    func testStripsRRulePrefix() throws {
        let rule = try XCTUnwrap(RRuleMapper.toEKRecurrenceRule("RRULE:FREQ=MONTHLY"))
        XCTAssertEqual(rule.frequency, .monthly)
    }

    func testUnknownFrequencyReturnsNil() {
        XCTAssertNil(RRuleMapper.toEKRecurrenceRule("FREQ=BOGUS"))
    }

    func testMissingFrequencyReturnsNil() {
        XCTAssertNil(RRuleMapper.toEKRecurrenceRule("INTERVAL=2"))
    }
}
