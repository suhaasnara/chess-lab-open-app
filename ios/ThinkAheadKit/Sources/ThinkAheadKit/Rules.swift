import Foundation

/*
 The small rules the watch shares with Open, each written after the site's own code so the two agree
 (checked against that code in RulesTests).
*/
public enum Rules {
    /// Calculation, "Play it" (js/calc.js submit): `matched` plies of the solution followed (both sides), of `total`.
    /// The whole line scores 1; a right first move at least 0.5; a wrong first move 0. (The site also asks Stockfish
    /// whether a different first move is just as good; the watch has no engine, so only the solution's moves count.)
    public static func calcScore(matched: Int, total: Int) -> Double {
        if matched <= 0 || total <= 0 { return 0 }
        if matched >= total { return 1 }
        return max(0.5, Double(matched) / Double(total))
    }

    /// A count or rating from a record as an Int, never a trap: rounded, and held within ±1e9 (a corrupt 1e30 or NaN in a
    /// state used to crash the watch at every launch, since the state is saved; 3 Dec 2026 review).
    public static func whole(_ x: Double) -> Int {
        guard x.isFinite else { return 0 }
        return Int(max(-1e9, min(1e9, x.rounded())))
    }

    /// The review rule of Blind tactics (and Drills, Endgames; shared/native.js Due.spaced): a miss is due from the
    /// next day; a solve comes back 3, 7, then 21 days after the last try. rec = [n, ok, okN, t]; at in ms.
    public static func due(_ rec: [Double]?, at: Double, calendar: Calendar = .current) -> Bool {
        guard let rec, rec.count >= 4 else { return false }
        let ok = rec[1] > 0, okN = whole(rec[2]), t = rec[3]
        if ok {
            let days = [3.0, 7, 21][min(2, max(1, okN) - 1)]
            return at - t >= days * 864e5
        }
        let startOfDay = calendar.startOfDay(for: Date(timeIntervalSince1970: at / 1000)).timeIntervalSince1970 * 1000
        return t < startOfDay
    }

    /// Tactics' second chance (roadmap #285): a puzzle whose last try was a miss comes back from the next day, as a missed
    /// Blind tactic does. rec = [ok, t] (Records.tactic). The retry isn't rated: only a first try is (WatchProgress).
    public static func missDue(_ rec: [Double]?, at: Double, calendar: Calendar = .current) -> Bool {
        guard let rec, rec.count >= 2, rec[0] == 0 else { return false }
        return due([1, 0, 0, rec[1]], at: at, calendar: calendar)
    }

    /// Blind tactics' Auto (shared/blind.js autoStep): one more hidden ply after 3 clean solves in a row, one fewer after
    /// 2 misses in a row, between 2 and 16. run counts the streak (+ clean, - not). Returns the new (plies, run).
    public static func autoStep(plies: Int, run: Int, clean: Bool) -> (plies: Int, run: Int) {
        var run = clean ? (run > 0 ? run + 1 : 1) : (run < 0 ? run - 1 : -1)
        var plies = plies
        if run >= 3 { if plies < 16 { plies += 1 }; run = 0 }
        else if run <= -2 { if plies > 2 { plies -= 1 }; run = 0 }
        return (plies, run)
    }
}
