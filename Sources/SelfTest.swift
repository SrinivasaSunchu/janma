import Foundation

func runSelfTest() throws {
    func check(_ result: Bool, _ message: String) throws {
        if !result { throw ChartError("Self-test: \(message)") }
    }

    let chart = try NatalChart.calculate(Birth())
    try check(chart.date.ISO8601Format() == "1990-01-01T06:30:00Z", "Hyderabad birth time conversion")
    // Swiss Ephemeris 2.10.03 swetest -b1.1.1990 -ut06:30:00 -emos -sid1
    // -p0123456m -house78.4867,17.385,W -fPl -head
    let expected: [String: Double] = [
        "Lagna": 344.6407080, "Sun": 256.8599181, "Moon": 306.4652949,
        "Mercury": 272.0144162, "Venus": 282.5298808, "Mars": 226.1181171,
        "Jupiter": 71.4588522, "Saturn": 261.9097145, "Rahu": 294.7264138,
        "Ketu": 114.7264138
    ]
    try check(chart.placements.count == expected.count, "number of placements")
    for placement in chart.placements {
        guard let degrees = expected[placement.id] else { throw ChartError("Unexpected body \(placement.id)") }
        try check(abs(placement.longitude - degrees) < 0.000001, placement.id)
    }
    let moon = chart.placements[2]
    try check(moon.d1 == 10 && moon.d9 == 7 && moon.nakshatra == 22 && moon.pada == 4, "Moon divisions")
    try check(chart.periods.first?.lord == "Mars" && chart.periods.first?.start == chart.date, "daśā at birth")
    try check(chart.periods.last?.end == chart.date.addingTimeInterval(120 * 365.25 * 86400), "cycle length")
    for (period, next) in zip(chart.periods, chart.periods.dropFirst()) {
        try check(period.end == next.start, "adjacent mahādaśās")
    }
    for period in chart.periods {
        try check(period.subperiods.first?.start == period.start && period.subperiods.last?.end == period.end,
                  "antardaśā coverage")
        for (subperiod, next) in zip(period.subperiods, period.subperiods.dropFirst()) {
            try check(abs(subperiod.end.timeIntervalSince(next.start)) < 0.001, "adjacent antardaśās")
        }
    }

    var birth = Birth(day: "2024-11-03", time: "01:30:00", zone: "America/Los_Angeles")
    let first = try birth.resolve().0
    birth.secondOccurrence = true
    let second = try birth.resolve().0
    try check(first.ISO8601Format() == "2024-11-03T08:30:00Z", "first repeated hour")
    try check(second.ISO8601Format() == "2024-11-03T09:30:00Z", "second repeated hour")
    birth.day = "2024-03-10"
    birth.time = "02:30:00"
    try check((try? birth.resolve()) == nil, "reject skipped hour")
}
