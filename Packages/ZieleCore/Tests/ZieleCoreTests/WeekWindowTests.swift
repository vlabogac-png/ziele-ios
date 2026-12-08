import Testing
@testable import ZieleCore

@Test func mondayWeekContainingWednesday() {
    let w = WeekWindow.containing(day("2026-10-14"), anchor: nil, calendar: berlin)
    #expect(w.days.count == 7)
    #expect(w.days.first == day("2026-10-12"))
    #expect(w.days.last == day("2026-10-18"))
    #expect(w.label == "12.–18.10.")
    #expect(w.contains(day("2026-10-18")))
    #expect(!w.contains(day("2026-10-19")))
}

@Test func sundayBelongsToPreviousMondayWeek() {
    let w = WeekWindow.containing(day("2026-10-18"), anchor: nil, calendar: berlin)
    #expect(w.days.first == day("2026-10-12"))
}

@Test func labelAcrossMonths() {
    #expect(WeekWindow.containing(day("2026-10-01"), anchor: nil, calendar: berlin).label == "28.09.–04.10.")
}

@Test func anchoredWeek() {
    // Cycle started Wed 2026-10-07 → W2 = 14.–20.10.
    let w = WeekWindow.containing(day("2026-10-16"), anchor: day("2026-10-07"), calendar: berlin)
    #expect(w.days.first == day("2026-10-14"))
    #expect(w.days.last == day("2026-10-20"))
}

@Test func dstWeekHasSevenDays() {
    let w = WeekWindow.containing(day("2026-03-29"), anchor: nil, calendar: berlin)
    #expect(Set(w.days).count == 7)
    #expect(w.days.first == day("2026-03-23"))
    #expect(w.days.last == day("2026-03-29"))
}
