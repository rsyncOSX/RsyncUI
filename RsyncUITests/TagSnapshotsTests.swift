//
//  TagSnapshotsTests.swift
//  RsyncUITests
//

import Foundation
@testable import RsyncUI
import Testing

@Suite("Snapshot tagging around New Year")
struct TagSnapshotsTests {
    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
    }

    private func record(_ date: Date) -> LogRecordSnapshot {
        LogRecordSnapshot(idlogrecord: UUID(),
                          dateExecuted: date.localized_string_from_date(),
                          resultExecuted: "(1) 10 files : 1.00 MB in 1.00 seconds")
    }

    @Test("A week spanning New Year is one week")
    func weekAcrossNewYear() throws {
        #expect(TagSnapshots.isSameWeek(try date(2026, 12, 29), try date(2027, 1, 2)))
        #expect(TagSnapshots.isSameWeek(try date(2026, 12, 15), try date(2027, 1, 2)) == false)
        #expect(TagSnapshots.isSameWeek(try date(2025, 12, 30), try date(2026, 12, 29)) == false)
    }

    @Test("December is the previous month in January")
    func previousMonthInJanuary() throws {
        #expect(TagSnapshots.isPreviousMonth(try date(2026, 12, 10), try date(2027, 1, 2)))
        #expect(TagSnapshots.isPreviousMonth(try date(2026, 11, 10), try date(2027, 1, 2)) == false)
        #expect(TagSnapshots.isPreviousMonth(try date(2026, 10, 10), try date(2026, 11, 2)))
    }

    @Test("The last weekday of a month is found also before the 25th")
    func lastWeekdayInMonth() throws {
        // April 2026 has 30 days; its last Friday is the 24th.
        #expect(TagSnapshots.isLastWeekdayInMonth(try date(2026, 4, 24)))
        #expect(TagSnapshots.isLastWeekdayInMonth(try date(2026, 4, 17)) == false)
        // February 2027 has 28 days; its last Monday is the 22nd.
        #expect(TagSnapshots.isLastWeekdayInMonth(try date(2027, 2, 22)))
        #expect(TagSnapshots.isLastWeekdayInMonth(try date(2027, 2, 15)) == false)
        // March 2026 has 31 days: the 24th is not last, the 25th and 31st are.
        #expect(TagSnapshots.isLastWeekdayInMonth(try date(2026, 3, 24)) == false)
        #expect(TagSnapshots.isLastWeekdayInMonth(try date(2026, 3, 25)))
        #expect(TagSnapshots.isLastWeekdayInMonth(try date(2026, 3, 31)))
    }

    @Test("Plan last keeps the last Friday of April 2026, the 24th")
    func planLastKeepsApril24() throws {
        let now = try date(2026, 6, 15)
        let data = [record(try date(2026, 4, 24)), record(try date(2026, 4, 17)), record(try date(2026, 1, 1))]
        let tagged = TagSnapshots(plan: 0, snapdayoffweek: "friday", data: data, now: now)
        #expect(tagged.logrecordssnapshot?[0].period?.hasPrefix("Keep") == true)
        #expect(tagged.logrecordssnapshot?[1].period?.hasPrefix("Delete") == true)
    }

    @Test("A snapshot from late December is kept as this week in early January")
    func lateDecemberSnapshotIsKept() throws {
        let now = try date(2027, 1, 2)
        // The last element is never tagged, so an older record goes last.
        let data = [record(try date(2026, 12, 29)), record(try date(2026, 6, 1))]
        let tagged = TagSnapshots(plan: 1, snapdayoffweek: "sunday", data: data, now: now)
        #expect(tagged.logrecordssnapshot?[0].period == "Keep this week")
    }
}
