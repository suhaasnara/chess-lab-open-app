import Foundation

/*
 A glance (roadmap #34): what the home-screen widget (iPhone, iPad) and the watch complication show, written by the app
 and read by the widget, which can't see the app's own storage (a widget is a separate program, an "app extension"; the
 two share only an App Group folder, `group`). It is a short forecast: a list of points, each saying what waits from
 that moment on, so the widget can change on time by itself (a review that comes due on Thursday at 15:00 shows then)
 without the app running.

 - iPhone: Open's page writes it (shared/native.js `glance()`, through WatchBridge.setGlance) from its review counters,
   the same numbers as the review reminder.
 - Watch: the watch app writes it (`Glance.watch`) from its own progress: tactics to try again and Blind tactics due.

 The file is small JSON:
   {"v":1, "made":<ms>, "title":"Tactics 1850", "points":[{"at":<ms>, "n":3, "lines":["2 drills","1 endgame"], "hash":"#drills"}, …]}
 `at` is when a point starts; the first point is "now" when it was made, later ones only where the counts change.
*/
public struct Glance: Codable, Equatable {
    public struct Point: Codable, Equatable {
        public var at: Double           // ms since 1970: from this moment on
        public var n: Int               // how many things wait
        public var lines: [String]      // what they are, most first ("2 drills", "1 Blind tactic")
        public var hash: String?        // where a tap goes: Open's page ("#drills") or a watch set ("blind")

        public init(at: Double, n: Int, lines: [String], hash: String? = nil) {
            self.at = at; self.n = n; self.lines = lines; self.hash = hash
        }
    }

    public var v: Int
    public var made: Double
    public var title: String?           // a second fact for the watch ("Tactics 1850"); none on the iPhone
    public var points: [Point]

    public init(made: Double, title: String? = nil, points: [Point]) {
        self.v = 1; self.made = made; self.title = title; self.points = points
    }

    /// The App Group both halves can read (the app and its widget; on the watch, the watch app and its complication).
    public static let group = "group.com.suhaasnarayanan.chessopen"
    public static let file = "glance.json"

    /// Reads a glance, or nil when it is not one this code understands. Points are put in time order; a negative count
    /// becomes 0, and at most 8 lines of 80 characters are kept (the page writes it; the widget only shows it).
    public static func decode(_ data: Data) -> Glance? {
        guard var g = try? JSONDecoder().decode(Glance.self, from: data), g.v == 1 else { return nil }
        g.points = g.points.filter { $0.at.isFinite }.sorted { $0.at < $1.at }.map {
            Point(at: $0.at, n: max(0, $0.n), lines: Array($0.lines.prefix(8)).map { String($0.prefix(80)) },
                  hash: $0.hash.map { String($0.prefix(40)) })
        }
        g.points = Glance.compact(g.points)
        if let t = g.title { g.title = String(t.prefix(40)) }
        return g
    }

    public func encoded() -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        return (try? e.encode(self)) ?? Data()
    }

    /// The shared file, or nil where the App Group isn't there (an unsigned build, `swift test`, Linux: App Groups are
    /// Apple's, and kit.yml builds this package on Linux, where FileManager has no containerURL).
    public static var url: URL? {
        #if canImport(Darwin)
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent(file)
        #else
        nil
        #endif
    }

    public static func read() -> Glance? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return decode(data)
    }

    /// Writes the glance for the widget; returns true when what it shows from `now` on changed (then the widget is
    /// asked to redraw: iOS and watchOS allow a widget only so many redraws a day, so not for every result).
    @discardableResult
    public func write(now: Double) -> Bool {
        guard let url = Glance.url else { return false }
        let old = Glance.read()
        try? encoded().write(to: url, options: .atomic)
        return old.map { !sameForecast($0, from: now) } ?? true
    }

    /// The two say the same from `now` on (the point showing now, and every later one).
    public func sameForecast(_ other: Glance, from now: Double) -> Bool {
        func strip(_ p: Point?) -> Point? { p.map { Point(at: 0, n: $0.n, lines: $0.lines, hash: $0.hash) } }
        return title == other.title && strip(point(at: now)) == strip(other.point(at: now))
            && points.filter { $0.at > now } == other.points.filter { $0.at > now }
    }

    /// What shows at `at`: the last point that has started. Before the first point (a clock set back), the first one.
    public func point(at: Double) -> Point? {
        points.last { $0.at <= at } ?? points.first
    }

    /// When nothing waits at `at`: the next point when something does (the widget's "Next: Thursday").
    public func next(after at: Double) -> Point? {
        points.first { $0.at > at && $0.n > 0 }
    }

    /// The moments the widget should redraw, from `from` on: `from` itself, then each later point (at most `limit`).
    public func dates(from: Double, limit: Int = 60) -> [Double] {
        [from] + points.filter { $0.at > from }.prefix(max(0, limit - 1)).map(\.at)
    }

    /// Drops each point that says the same as the one before it.
    public static func compact(_ points: [Point]) -> [Point] {
        var out: [Point] = []
        for p in points {
            if let last = out.last, last.n == p.n, last.lines == p.lines, last.hash == p.hash { continue }
            out.append(p)
        }
        return out
    }
}

// MARK: the watch's glance

extension Rules {
    /// The moment a record of the review rule (`due`) becomes due: a miss at the start of the next day, a solve 3, 7 or
    /// 21 days after it. From then on it stays due until it is tried again. rec = [n, ok, okN, t]; ms.
    public static func dueFrom(_ rec: [Double], calendar: Calendar = .current) -> Double? {
        guard rec.count >= 4 else { return nil }
        let ok = rec[1] > 0, okN = Rules.whole(rec[2]), t = rec[3]
        if ok { return t + [3.0, 7, 21][min(2, max(1, okN) - 1)] * 864e5 }
        let day = calendar.startOfDay(for: Date(timeIntervalSince1970: t / 1000))
        guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { return nil }
        return next.timeIntervalSince1970 * 1000
    }

    /// The same for Tactics' second chance (`missDue`): only a miss comes back. rec = [ok, t].
    public static func missDueFrom(_ rec: [Double], calendar: Calendar = .current) -> Double? {
        guard rec.count >= 2, rec[0] == 0 else { return nil }
        return dueFrom([1, 0, 0, rec[1]], calendar: calendar)
    }
}

extension Glance {
    /// The watch's glance at `now`: tactics to try again (#285) and Blind tactics due, from the records of the puzzles
    /// the watch carries (`tactic`: [ok, t]; `blind`: [n, ok, okN, t]). A point now, then one at each moment a puzzle
    /// comes due (at most `limit`), so the complication counts up by itself. `rating`: the Tactics rating, if rated.
    public static func watch(tactic: [[Double]], blind: [[Double]], rating: Int?, now: Double, limit: Int = 60,
                             calendar: Calendar = .current) -> Glance {
        let tFrom = tactic.compactMap { Rules.missDueFrom($0, calendar: calendar) }.sorted()
        let bFrom = blind.compactMap { Rules.dueFrom($0, calendar: calendar) }.sorted()
        func point(_ at: Double) -> Point {
            let m = count(tFrom, at), d = count(bFrom, at)
            var lines: [String] = []
            if m > 0 { lines.append("\(m) to try again") }
            if d > 0 { lines.append("\(d) Blind due") }
            return Point(at: at, n: m + d, lines: lines, hash: d > 0 ? "blind" : "tactics")
        }
        let later = Set((tFrom + bFrom).filter { $0 > now }).sorted().prefix(max(0, limit - 1))
        return Glance(made: now, title: rating.map { "Tactics \($0)" }, points: compact([point(now)] + later.map(point)))
    }

    /// How many of the sorted times are at or before `at`.
    private static func count(_ sorted: [Double], _ at: Double) -> Int {
        var lo = 0, hi = sorted.count
        while lo < hi { let mid = (lo + hi) / 2; if sorted[mid] <= at { lo = mid + 1 } else { hi = mid } }
        return lo
    }
}
