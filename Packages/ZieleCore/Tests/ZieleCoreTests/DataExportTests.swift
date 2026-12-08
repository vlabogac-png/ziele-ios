import Foundation
import SwiftData
import Testing
@testable import ZieleCore

@MainActor @Test func exportRoundTrips() throws {
    let store = makeStore()
    try store.startDay(day("2026-10-14"), main: item("Reel"), secondary: [item("Gym")], todos: [])
    try store.startDay(day("2026-10-12"), main: item("Mo"), secondary: [], todos: [item("Mail")])
    try store.closeDay(day("2026-10-14"), ReflectionInput(good: "Fokus", grateful: "", improve: "", noteForTomorrow: ""), carry: [])

    let data = try DataExport.json(plans: try store.allPlans(), reflections: try store.allReflections(),
                                   cycles: [], goals: [], tactics: [], logs: [], exportedAt: date("2026-10-14T08:00"))
    let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(root["schemaVersion"] as? Int == DataExport.schemaVersion)
    #expect(root["exportedAt"] as? String == "2026-10-14T06:00:00Z")
    let days = try #require(root["days"] as? [[String: Any]])
    #expect(days.map { $0["date"] as? String } == ["2026-10-12", "2026-10-14"])
    #expect(days[0]["reflection"] is NSNull)
    let reflection = try #require(days[1]["reflection"] as? [String: Any])
    #expect(reflection["good"] as? String == "Fokus")
    let main = try #require(days[1]["main"] as? [String: Any])
    #expect(main["text"] as? String == "Reel")
}

@Test func exportEmptyIsValid() throws {
    let data = try DataExport.json(plans: [], reflections: [], cycles: [], goals: [], tactics: [], logs: [],
                                   exportedAt: date("2026-10-14T08:00"))
    let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect((root["days"] as? [Any])?.isEmpty == true)
}

@MainActor @Test func exportSchema2ContainsCycles() throws {
    let store = makeCycleStore()
    let (cycle, goal, tactics) = try makeCycle(store, tactics: [checkTactic("1 Post")])
    try store.setDone(true, tactic: tactics[0], on: day("2026-10-13"))
    try store.setDone(true, tactic: tactics[0], on: day("2026-10-14"))
    let data = try DataExport.json(plans: [], reflections: [], cycles: [cycle], goals: [goal], tactics: tactics,
                                   logs: try store.logs(of: tactics[0]), exportedAt: date("2026-10-14T08:00"))
    let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    let cycles = try #require(root["cycles"] as? [[String: Any]])
    #expect(cycles.count == 1)
    #expect(cycles[0]["start"] as? String == "2026-10-12")
    let goals = try #require(cycles[0]["goals"] as? [[String: Any]])
    let exported = try #require(goals[0]["tactics"] as? [[String: Any]])
    let logs = try #require(exported[0]["logs"] as? [[String: Any]])
    #expect(logs.map { $0["date"] as? String } == ["2026-10-13", "2026-10-14"])
    #expect((goals[0]["metrics"] as? [Any])?.count == 1)
}

@MainActor @Test func exportSchema3ContainsWeekPlansAndCycleReview() throws {
    let store = makeCycleStore()
    let (cycle, goal, tactics) = try makeCycle(store, tactics: [checkTactic("1 Post")])
    try store.saveWeekGoals(cycle, week: 1, main: [item("Launch")], extra: [item("Lesen")])
    let mainID = try #require(try store.weekPlan(cycle, week: 1)?.mainGoals.first?.id)
    try store.setWeekGoalDone(true, itemID: mainID, cycle: cycle, week: 1)
    try store.saveWeekReview(cycle, week: 1, good: "Fokus", improve: "Früher schlafen")
    try store.saveCycleReview(cycle, good: "Konstanz", blocked: "Krank", takeaway: "Weniger")
    let data = try DataExport.json(plans: [], reflections: [], cycles: [cycle], goals: [goal], tactics: tactics, logs: [],
                                   weekPlans: try store.context.fetch(FetchDescriptor<WeekPlan>()),
                                   exportedAt: date("2026-10-14T08:00"))
    let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(root["schemaVersion"] as? Int == 3)
    let exported = try #require((root["cycles"] as? [[String: Any]])?.first)
    let review = try #require(exported["review"] as? [String: Any])
    #expect(review["good"] as? String == "Konstanz")
    #expect(review["blocked"] as? String == "Krank")
    #expect(review["takeaway"] as? String == "Weniger")
    let weeks = try #require(exported["weeks"] as? [[String: Any]])
    #expect(weeks.count == 1)
    #expect(weeks[0]["week"] as? Int == 1)
    #expect(weeks[0]["good"] as? String == "Fokus")
    #expect(weeks[0]["improve"] as? String == "Früher schlafen")
    let mains = try #require(weeks[0]["mainGoals"] as? [[String: Any]])
    #expect(mains.first?["text"] as? String == "Launch")
    #expect(mains.first?["done"] as? Bool == true)
    #expect((weeks[0]["extraGoals"] as? [[String: Any]])?.first?["text"] as? String == "Lesen")
}
