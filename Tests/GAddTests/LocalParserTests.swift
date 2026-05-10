import XCTest
#if SWIFT_PACKAGE
@testable import GAddCore
#else
@testable import GAdd
#endif

final class LocalParserTests: XCTestCase {
    private let parser = LocalParser()

    func testDurationFromForPhrase() throws {
        let event = try parser.parse("call sam tomorrow 1pm for 90min")
        XCTAssertEqual(event.title.lowercased(), "call sam")
        XCTAssertEqual(event.durationMinutes, 90)
        XCTAssertFalse(event.allDay)
    }

    func testRelativeMinutesIsNotEatenByDurationRegex() throws {
        // Regression for the duration-regex bug: "10 minutes" without "for"
        // must NOT be consumed as a duration. The parser may still throw
        // noDateFound if NSDataDetector can't parse the phrase, but it must
        // not throw emptyTitle (which is what happened when the regex ate
        // "10 minutes" leaving only "in" and a stray weekday).
        do {
            _ = try parser.parse("in 10 minutes call alice")
        } catch LocalParseError.emptyTitle {
            XCTFail("duration regex still consuming '10 minutes'")
        } catch {
            // noDateFound is acceptable here — the contract we're pinning
            // is "duration regex doesn't eat relative-time phrases".
        }
    }

    func testWeekdayOnlyIsAllDay() throws {
        let event = try parser.parse("meeting friday")
        XCTAssertEqual(event.title.lowercased(), "meeting")
        XCTAssertTrue(event.allDay)
    }

    func testTimedDefaultsToSixtyMinutes() throws {
        let event = try parser.parse("standup monday 9am")
        XCTAssertEqual(event.title.lowercased(), "standup")
        XCTAssertFalse(event.allDay)
        XCTAssertEqual(event.durationMinutes, 60)
        let hour = Calendar.current.component(.hour, from: event.start)
        XCTAssertEqual(hour, 9)
    }

    func testRecurrenceIsPunted() {
        XCTAssertThrowsError(try parser.parse("lunch every sunday at 10")) { err in
            guard case LocalParseError.recurrenceLikely = err else {
                XCTFail("expected recurrenceLikely, got \(err)"); return
            }
        }
    }

    func testEmptyInputThrows() {
        XCTAssertThrowsError(try parser.parse("")) { err in
            guard case LocalParseError.emptyTitle = err else {
                XCTFail("expected emptyTitle, got \(err)"); return
            }
        }
    }

    func testNoDateThrows() {
        XCTAssertThrowsError(try parser.parse("asdf")) { err in
            guard case LocalParseError.noDateFound = err else {
                XCTFail("expected noDateFound, got \(err)"); return
            }
        }
    }

    func testTitleStripsLeadingFiller() throws {
        let event = try parser.parse("on tuesday standup")
        XCTAssertEqual(event.title.lowercased(), "standup")
    }
}
