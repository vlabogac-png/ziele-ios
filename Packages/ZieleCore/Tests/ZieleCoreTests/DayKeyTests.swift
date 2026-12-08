import Testing
@testable import ZieleCore

@Test func dayKeyFromDate() {
    #expect(DayKey(date("2026-10-14T23:59"), calendar: berlin).rawValue == "2026-10-14")
    #expect(DayKey(date("2026-10-15T00:00"), calendar: berlin).rawValue == "2026-10-15")
}

@Test func rejectsInvalidRaw() {
    #expect(DayKey("2026-13-01") == nil)
    #expect(DayKey("2026-02-30") == nil)
    #expect(DayKey("14.10.2026") == nil)
    #expect(DayKey("2026-10-14") != nil)
}

@Test func germanFormats() {
    let d = day("2026-10-14")
    #expect(d.weekdayLong == "Mittwoch")
    #expect(d.weekdayShort == "Mi")
    #expect(d.weekdayInitial == "M")
    #expect(d.dayMonth == "14.10.")
    #expect(d.shortWithWeekday == "Mi, 14.10.")
    #expect(d.full == "14.10.2026")
}

@Test func addingDaysAcrossMonthAndYear() {
    #expect(day("2026-10-31").adding(days: 1, calendar: berlin) == day("2026-11-01"))
    #expect(day("2026-12-31").adding(days: 1, calendar: berlin) == day("2027-01-01"))
    #expect(day("2026-10-14").adding(days: -3, calendar: berlin) == day("2026-10-11"))
}

@Test func ordering() {
    #expect(day("2026-10-12") < day("2026-10-14"))
}
