import Foundation

let signs = ["Aries", "Taurus", "Gemini", "Cancer", "Leo", "Virgo",
             "Libra", "Scorpio", "Sagittarius", "Capricorn", "Aquarius", "Pisces"]
let nakshatras = ["Ashwini", "Bharani", "Krittika", "Rohini", "Mrigashira", "Ardra",
                 "Punarvasu", "Pushya", "Ashlesha", "Magha", "Purva Phalguni",
                 "Uttara Phalguni", "Hasta", "Chitra", "Swati", "Vishakha", "Anuradha",
                 "Jyeshtha", "Mula", "Purva Ashadha", "Uttara Ashadha", "Shravana",
                 "Dhanishtha", "Shatabhisha", "Purva Bhadrapada", "Uttara Bhadrapada", "Revati"]

enum Ayanamsha: String, CaseIterable, Identifiable {
    case lahiri = "Lahiri", raman = "Raman", kp = "Krishnamurti"
    var id: Self { self }
    var mode: Int32 {
        switch self {
        case .lahiri: SE_SIDM_LAHIRI
        case .raman: SE_SIDM_RAMAN
        case .kp: SE_SIDM_KRISHNAMURTI
        }
    }
}

struct Birth {
    var day = "1990-01-01"
    var time = "12:00:00"
    var zone = "Asia/Kolkata"
    var latitude = "17.3850"
    var longitude = "78.4867"
    var ayanamsha = Ayanamsha.lahiri
    var trueNode = false
    var secondOccurrence = false

    func resolve() throws -> (Date, Double, Double) {
        guard let lat = Double(latitude), lat.isFinite, abs(lat) < 90,
              let lon = Double(longitude), lon.isFinite, abs(lon) <= 180 else {
            throw ChartError("Enter latitude between −90 and 90, excluding the poles, and longitude from −180 to 180.")
        }
        guard let zone = TimeZone(identifier: zone.trimmingCharacters(in: .whitespaces)) else {
            throw ChartError("Enter a time-zone ID such as Asia/Kolkata or America/Los_Angeles.")
        }
        let wallTime = "\(day) \(time)"
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.calendar = utc
        parser.timeZone = .gmt
        parser.dateFormat = "yyyy-MM-dd HH:mm:ss"
        guard let nominal = parser.date(from: wallTime), parser.string(from: nominal) == wallTime,
              (1850...2150).contains(utc.component(.year, from: nominal)) else {
            throw ChartError("Use YYYY-MM-DD and HH:MM:SS, with a year from 1850 to 2150.")
        }
        var local = utc
        local.timeZone = zone
        let components = utc.dateComponents([.year, .month, .day, .hour, .minute, .second], from: nominal)
        guard let date = local.nextDate(after: nominal.addingTimeInterval(-172800),
                                        matching: components, matchingPolicy: .strict,
                                        repeatedTimePolicy: secondOccurrence ? .last : .first),
              local.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date) == components else {
            throw ChartError("This local time does not exist in the selected time zone.")
        }
        return (date, lat, lon)
    }
}

struct ChartError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

func normalized(_ degrees: Double) -> Double {
    let remainder = degrees.truncatingRemainder(dividingBy: 360)
    return remainder < 0 ? remainder + 360 : remainder
}

struct Placement: Identifiable {
    let id: String
    let short: String
    let longitude: Double
    let retrograde: Bool
    var d1: Int { Int(longitude / 30) }
    var d9: Int { Int(longitude * 3 / 10) % 12 }
    var nakshatra: Int { Int(longitude * 3 / 40) }
    var pada: Int { Int(longitude * 3 / 10) % 4 + 1 }

    var degrees: String {
        let arcSeconds = Int((longitude.truncatingRemainder(dividingBy: 30) * 3600).rounded(.down))
        return String(format: "%02d° %02d′ %02d″", arcSeconds / 3600, arcSeconds / 60 % 60, arcSeconds % 60)
    }
}

struct DashaPeriod: Identifiable {
    var id: Date { start }
    let lord: String
    let start: Date
    let end: Date
    let subperiods: [DashaPeriod]
}

struct NatalChart {
    let date: Date
    let placements: [Placement]
    let periods: [DashaPeriod]

    static func calculate(_ birth: Birth) throws -> Self {
        let (date, lat, lon) = try birth.resolve()
        let julianDay = date.timeIntervalSince1970 / 86400 + 2440587.5
        swe_set_sid_mode(birth.ayanamsha.mode, 0, 0)
        let flags = SEFLG_MOSEPH | SEFLG_SPEED | SEFLG_SIDEREAL
        var cusps = [Double](repeating: 0, count: 13)
        var angles = [Double](repeating: 0, count: 10)
        guard swe_houses_ex(julianDay, SEFLG_SIDEREAL, lat, lon, 87, &cusps, &angles) >= 0 else {
            throw ChartError("Could not calculate the ascendant for these coordinates.")
        }
        let bodies: [(Int32, String, String)] = [
            (SE_SUN, "Sun", "Su"), (SE_MOON, "Moon", "Mo"), (SE_MARS, "Mars", "Ma"),
            (SE_MERCURY, "Mercury", "Me"), (SE_JUPITER, "Jupiter", "Ju"),
            (SE_VENUS, "Venus", "Ve"), (SE_SATURN, "Saturn", "Sa"),
            (birth.trueNode ? SE_TRUE_NODE : SE_MEAN_NODE, "Rahu", "Ra")
        ]
        var placements = [Placement(id: "Lagna", short: "As", longitude: normalized(angles[0]), retrograde: false)]
        for (body, name, short) in bodies {
            var position = [Double](repeating: 0, count: 6)
            var error = [CChar](repeating: 0, count: 256)
            guard swe_calc_ut(julianDay, body, flags, &position, &error) >= 0 else {
                throw ChartError("Swiss Ephemeris could not calculate \(name).")
            }
            placements.append(.init(id: name, short: short, longitude: normalized(position[0]), retrograde: position[3] < 0))
        }
        if let rahu = placements.last {
            placements.append(.init(id: "Ketu", short: "Ke", longitude: normalized(rahu.longitude + 180),
                                    retrograde: rahu.retrograde))
        }
        return Self(date: date, placements: placements, periods: dashas(moon: placements[2], birth: date))
    }

    private static func dashas(moon: Placement, birth: Date) -> [DashaPeriod] {
        let lords = ["Ketu", "Venus", "Sun", "Moon", "Mars", "Rahu", "Jupiter", "Saturn", "Mercury"]
        let years: [Double] = [7, 20, 6, 10, 7, 18, 16, 19, 17]
        let year = 365.25 * 86400
        let first = moon.nakshatra % 9
        let fractionElapsed = moon.longitude * 3 / 40 - Double(moon.nakshatra)
        var start = birth.addingTimeInterval(-fractionElapsed * years[first] * year)
        return (0...9).compactMap { step in
            let lord = (first + step) % 9
            let fullStart = start
            let cycleEnd = birth.addingTimeInterval(120 * year)
            let duration = years[lord] * year
            let fullEnd = fullStart.addingTimeInterval(duration)
            start = fullEnd
            guard fullStart < cycleEnd else { return nil }
            var elapsed = 0.0
            let subperiods = (0..<9).compactMap { offset -> DashaPeriod? in
                let sub = (lord + offset) % 9
                let subStart = fullStart.addingTimeInterval(elapsed)
                elapsed += duration * years[sub] / 120
                let subEnd = offset == 8 ? fullEnd : fullStart.addingTimeInterval(elapsed)
                guard subEnd > birth, subStart < cycleEnd else { return nil }
                return DashaPeriod(lord: lords[sub], start: max(birth, subStart),
                                   end: min(cycleEnd, subEnd), subperiods: [])
            }
            return DashaPeriod(lord: lords[lord], start: max(birth, fullStart),
                               end: min(cycleEnd, fullEnd), subperiods: subperiods)
        }
    }
}
