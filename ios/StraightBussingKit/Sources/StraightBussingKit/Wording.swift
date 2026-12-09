import Foundation

/// Trip timing words shared by Current trip and Directions (web ui/views/tripinfo.js). Walking is always
/// visible, totals say they include walking, "Leave now / Leave in N min" comes from the walking estimate, and
/// every derived time is labeled an estimate.
public enum TripInfo {
    /// Ride-time source wording for bus steps.
    public static func sourceText(_ s: RideSource) -> String {
        switch s {
        case .live: return "from live bus prediction"
        case .learned: return "learned from past rides"
        case .schedule: return "from schedule"
        case .estimate: return "distance estimate"
        case .timetable: return "from the timetable"
        }
    }

    /// Whole minutes, at least 1.
    public static func mins(_ m: Double) -> Int { max(1, Int(JS.round(m.isFinite ? m : 0))) }
    /// Walking minutes: "<1" under half a minute, else whole minutes.
    public static func walkMins(_ m: Double?) -> String {
        let v = m ?? 0
        return v < 0.5 ? "<1" : String(Int(JS.round(v)))
    }
    /// Walking minutes to a stop from a straight-line distance (x1.2 detour). Estimate.
    public static func stopWalkMin(_ d: Double) -> Double { Geo.walkMin(d * Geo.walkDetour) }
    /// "4 min walk · 320 m" for a straight-line distance.
    public static func walkText(_ d: Double) -> String { "\(mins(Geo.walkMin(d * Geo.walkDetour))) min walk · \(Int(JS.round(d))) m" }

    public enum CatchKind: String, Sendable { case miss, now, later }
    public struct CatchNote: Hashable, Sendable {
        public var kind: CatchKind
        public var text: String
        public var aria: String
        public var slack: Double
    }

    /// Guidance for catching a bus on foot.
    public static func catchNote(_ etaS: Double, walkMin: Double, now: Double) -> CatchNote {
        let slack = (etaS - now) / 60 - walkMin
        if slack < 0 {
            return CatchNote(kind: .miss, text: "Leaves before you can walk there, est.",
                             aria: "leaves before you can walk there, estimate from walking time", slack: slack)
        }
        if slack < 1 {
            return CatchNote(kind: .now, text: "Leave now, est.", aria: "leave now to catch it, estimate from walking time", slack: slack)
        }
        let n = Int(slack.rounded(.down))
        return CatchNote(kind: .later, text: "Leave in \(n) min, est.",
                         aria: "leave in \(n) minute\(n == 1 ? "" : "s") to catch it, estimate from walking time", slack: slack)
    }

    /// Board / alight clock per leg (nil for walk legs), walking forward from the option's start.
    public static func legsTimes(_ o: TripOption, now: Double) -> [(b: Double, a: Double)?] {
        var t = o.t0.isFinite && o.t0 > 0 ? o.t0 : now
        return o.legs.map { (l: Leg) -> (b: Double, a: Double)? in
            switch l {
            case .walk(let w):
                t += w.min * 60
                return nil
            case .bus(let b):
                let bt = b.boardT != 0 ? b.boardT : t + b.wait * 60
                let at = b.alightT != 0 ? b.alightT : bt + b.ride * 60
                t = at
                return (bt, at)
            }
        }
    }

    /// Total walking minutes (float).
    public static func walkTotal(_ o: TripOption) -> Double { o.walkLegs.reduce(0) { $0 + $1.min } }

    public struct Leave: Hashable, Sendable {
        public var now: Bool
        public var text: String
        public var by: Double
        public var slack: Double
    }

    /// When to leave for the first bus. Only for a live first bus (a headway guess is not a departure time), and not while
    /// the feed fails or is out of date (`level` .old / .err: the time is the last known one; 2026-11-05 QA, web tripinfo.js).
    public static func leaveInfo(_ o: TripOption, now: Double, level: StaleLevel = .fresh) -> Leave? {
        guard level != .old && level != .err else { return nil }
        guard let fb = o.legs.firstIndex(where: { $0.bus != nil }), let bus = o.legs[fb].bus, bus.waitLive, bus.boardT != 0 else { return nil }
        let walkBefore = o.legs[0..<fb].reduce(0.0) { $0 + ($1.walk?.min ?? 0) }
        let by = bus.boardT - walkBefore * 60, slack = (by - now) / 60
        if slack < 1 { return Leave(now: true, text: "Leave now", by: by, slack: slack) }
        return Leave(now: false, text: "Leave in \(Int(slack.rounded(.down))) min (by \(TimeFmt.clock(by)))", by: by, slack: slack)
    }

    /// Option card lines under the chips: first walk + first bus, then leave guidance + walking total. A live first bus
    /// of a line with several buses is named as on its map badge (owner 2026-11-06, `BusNumbers.legName`):
    /// "Walk 3 min to Main & 1st · Bus 2 at 3:11 PM"; otherwise "· bus 3:11 PM" as before.
    public static func optionLines(_ o: TripOption, now: Double, level: StaleLevel = .fresh,
                                   numbers: [String: [String: Int]] = [:]) -> (first: String, second: String, leaveNow: Bool)? {
        let times = legsTimes(o, now: now)
        guard let fb = o.legs.firstIndex(where: { $0.bus != nil }), let bus = o.legs[fb].bus, let tb = times[fb] else { return nil }
        let board = bus.board.name.isEmpty ? "the stop" : bus.board.name
        let num = BusNumbers.legName(bus, numbers: numbers)
        // a trip at a chosen start time (timetable mode): the scheduled departure, never a bus number
        let busAt = bus.waitSched ? "scheduled bus " + TimeFmt.clock(tb.b) : num.isEmpty ? "bus " + TimeFmt.clock(tb.b) : "\(num) at \(TimeFmt.clock(tb.b))"
        let l1 = o.legs[0].walk.map { "Walk \(walkMins($0.min)) min to \(board) · \(busAt)" } ?? "Board at \(board), no walk · \(busAt)"
        let wt = walkTotal(o), leave = leaveInfo(o, now: now, level: level)
        let incl = wt > 0 ? "includes \(walkMins(wt)) min walking" : "no walking"
        let l2 = leave.map { $0.text + " · " + incl } ?? (incl.prefix(1).uppercased() + incl.dropFirst())
        return (l1, l2, leave?.now == true)
    }

    /// A piece of text, bold or not (step titles bold the stop names and clock times like the web).
    public struct Run: Hashable, Sendable {
        public var text: String
        public var bold: Bool
        public init(_ text: String, bold: Bool = false) { self.text = text; self.bold = bold }
    }

    /// One Directions step (ui/views/tripinfo.js stepsHTML).
    public struct Step: Hashable, Sendable {
        public enum Kind: Hashable, Sendable { case walk, bus(String), arrive }
        public var kind: Kind
        public var title: [Run]
        /// Small tag after the title ("sidewalk route" / "estimate" / "live" / "est.").
        public var tag: String?
        public var sub: String?
        /// Tag after the sub line ("est.").
        public var subTag: String?
        public var plain: String { title.map(\.text).joined() }
    }

    /// Step list for an option: the walk to the first stop and to the destination are always shown. A live bus of a line
    /// with several buses is named as on its map badge: "Bus 2 arrives at X 3:11 PM", "to catch Bus 2 at 3:11 PM"
    /// (owner 2026-11-06, web tripinfo.js stepsHTML); otherwise "Bus arrives at X", "to catch the 3:11 PM bus".
    public static func steps(_ o: TripOption, now: Double, fromLabel: String?, toLabel: String?, level: StaleLevel = .fresh,
                             numbers: [String: [String: Int]] = [:]) -> [Step] {
        let lastKnown = level == .old || level == .err   // a "live" bus time is the last known one then: an estimate
        let times = legsTimes(o, now: now), legs = o.legs, n = legs.count
        let dest = (toLabel ?? "").isEmpty ? "destination" : toLabel!
        var out: [Step] = []
        if let b = legs.first?.bus {
            let start = !b.board.name.isEmpty ? b.board.name : (fromLabel ?? "").isEmpty ? "the stop" : fromLabel!
            var s = Step(kind: .walk, title: [Run("Start at "), Run(start, bold: true), Run(", no walk needed")])
            if let f = fromLabel, !f.isEmpty, f != b.board.name { s.sub = "\(f) is right by the stop" }
            out.append(s)
        }
        for (i, l) in legs.enumerated() {
            switch l {
            case .walk(let w):
                let next = i + 1 < n ? legs[i + 1].bus : nil, prev = i > 0 ? legs[i - 1].bus : nil
                let to = i == n - 1 ? dest : next?.board.name ?? w.to.name
                let change = prev != nil && next != nil ? " to change" : ""
                var s = Step(kind: .walk, title: [Run("Walk \(walkMins(w.min)) min (\(Int(JS.round(w.m))) m) to "),
                                                  Run(to.isEmpty ? "the stop" : to, bold: true), Run(change)],
                             tag: w.source == .router ? "sidewalk route" : "estimate")
                if i == 0, let nb = next, let lv = leaveInfo(o, now: now, level: level), times.count > 1, let t1 = times[1] {
                    let num = BusNumbers.legName(nb, numbers: numbers)
                    let what = num.isEmpty ? "the \(TimeFmt.clock(t1.b)) bus" : "\(num) at \(TimeFmt.clock(t1.b))"
                    s.sub = "\(lv.now ? "Leave now" : "Leave by " + TimeFmt.clock(lv.by)) to catch \(what)"
                    s.subTag = "est."
                }
                out.append(s)
            case .bus(let b):
                guard let t = times[i] else { continue }
                let w = Int(JS.round(b.wait)), r = mins(b.ride), sp = max(1, b.stopsPassed)
                out.append(Step(kind: .bus(b.rid),
                                title: [Run(b.waitSched ? "Scheduled bus at " : (BusNumbers.legName(b, numbers: numbers).isEmpty ? "Bus" : BusNumbers.legName(b, numbers: numbers)) + " arrives at "),
                                        Run(b.board.name, bold: true), Run(" "), Run(TimeFmt.clock(t.b), bold: true)],
                                tag: b.waitLive && !lastKnown ? "live" : "est.",
                                sub: "Wait ~\(w < 1 ? "<1" : String(w)) min, then ride ~\(r) min (\(sp) stop\(sp > 1 ? "s" : "")) to \(b.alight.name), \(TimeFmt.clock(t.a)) · \(sourceText(b.source))",
                                subTag: "est."))
            }
        }
        if let last = legs.last?.bus {
            let al = last.alight.name.isEmpty ? "the stop" : last.alight.name
            out.append(Step(kind: .walk, title: [Run("Get off at "), Run(al, bold: true), Run(", no walk needed")],
                            sub: dest != al ? "\(dest) is right there" : nil))
        }
        let wt = walkTotal(o)
        out.append(Step(kind: .arrive, title: [Run("Arrive at "), Run(dest, bold: true), Run(" about "), Run(TimeFmt.clock(o.arrive), bold: true)],
                        sub: "About \(o.totalMin) min in total, \(wt > 0 ? "including \(walkMins(wt)) min walking" : "no walking")", subTag: "est."))
        return out
    }

    /// VoiceOver label of an option card (directions.js optionHTML aria).
    public static func optionLabel(_ o: TripOption, index: Int, criteria: String, routes: [String: Route], now: Double, level: StaleLevel = .fresh,
                                   numbers: [String: [String: Int]] = [:]) -> String {
        let wt = walkTotal(o)
        let names = o.busLegs.map { routes[$0.rid]?.short.isEmpty == false ? routes[$0.rid]!.short : $0.rid }.joined(separator: " then ")
        let lines = optionLines(o, now: now, level: level, numbers: numbers).map { "\($0.first). \($0.second)" } ?? ""
        let crit = criteria.isEmpty ? "" : " (" + criteria + ")"
        let sched = o.busLegs.contains { $0.waitSched }
        let s = "Option \(index + 1)\(crit): about \(o.totalMin) minutes including \(wt > 0 ? walkMins(wt) + " minutes walking" : "no walking"), arrive \(TimeFmt.clock(o.arrive))\(names.isEmpty ? "" : ", take " + names). \(lines) \(sched ? "Scheduled times, estimate." : "Estimate.")"
        return s.replacingOccurrences(of: "<1 min", with: "under 1 min")
    }
}

/// Live-data honesty wording shared by the status pill, arrival rows, stop screen and alerts (web main.js
/// renderPill, ui/components.js liveLabel, ui/views/stop.js updatedText, ui/views/alerts.js).
public enum LiveText {
    public static let phone = "773.702.8181"
    /// The feed never answered (`Arrivals.alertsUnknown`; web ui/views/alerts.js ALERTS_UNKNOWN*, same words).
    public static let alertsUnknown = "Service alerts unavailable"
    public static let alertsUnknownText = "Can't reach the shuttle feed, so we can't show the operator's alerts."
    public static let alertsUnknownShort = "Can't load right now"

    public enum PillKind: String, Sendable { case err, warn, info }
    public struct Pill: Hashable, Sendable {
        public var kind: PillKind
        public var text: String
        /// Offer Retry.
        public var retry: Bool
        /// Offer "See alert": the feed answered with no bus while the operator has a service alert up (it may say
        /// why: service suspended, a detour, an early end). Rider safety: the explanation is one tap away.
        public var alert = false
    }

    /// The status pill under the search bar (nil = nothing to say). The feed in error is never "no shuttles";
    /// a fresh empty feed during scheduled service says no bus is reporting (Operating.silentService). With
    /// `alerts` (active service alerts) a fresh empty feed also points to them.
    public static func pill(level: StaleLevel, polled: Bool, lastOk: Double, feedTs: Double, loaded: Bool, busCount: Int,
                            silent: Bool, alerts: Int = 0) -> Pill? {
        guard polled else { return nil }
        switch level {
        case .err:
            return Pill(kind: .err, text: lastOk != 0 ? "Can't reach the shuttle feed. Retrying. Showing last known data."
                        : "Can't reach the shuttle feed. Don't rely on these times; call \(phone).", retry: true)
        case .old:
            return Pill(kind: .warn, text: "Live data is out of date\(feedTs != 0 ? " (last update " + TimeFmt.clock(feedTs) + ")" : ""). Times are approximate.", retry: false)
        case .late:
            return Pill(kind: .warn, text: "Live data delayed. Times may be off.", retry: false)
        case .fresh:
            guard loaded && busCount == 0 else { return nil }
            return silent ? Pill(kind: .warn, text: "No shuttles are reporting live locations", retry: false, alert: alerts > 0)
                : Pill(kind: .info, text: "No shuttles running right now", retry: false, alert: alerts > 0)
        }
    }

    /// "2 buses running", said like the arrival rows say their times: while the feed fails or its data is out of date the
    /// count is the last known one, "Last known: 2 buses running" (2026-11-05 QA). "" for no bus. Same words as web
    /// core/arrivals.js runningText.
    public static func runningText(_ n: Int, _ level: StaleLevel) -> String {
        guard n > 0 else { return "" }
        let s = "\(n) bus\(n == 1 ? "" : "es") running"
        return level == .old || level == .err ? "Last known: " + s : s
    }

    /// The note in a sheet (trip options, a trip in progress, a route page) while live data is not fresh; the status pill
    /// says the same at the top. "Can't reach the shuttle feed." while the feed fails, "Live data delayed." while it
    /// answers late (2026-11-05 QA: the note said "delayed" during an outage). Same words as web core/arrivals.js staleNote.
    public static func staleNote(_ level: StaleLevel, _ rest: String) -> String? {
        switch level {
        case .fresh: return nil
        case .err: return "Can't reach the shuttle feed. " + rest
        case .old, .late: return "Live data delayed. " + rest
        }
    }

    /// Live label of arrival rows: "Live" / "Live, delayed" / "Last known" (+ the spoken form).
    public static func liveLabel(_ level: StaleLevel) -> (text: String, spoken: String) {
        switch level {
        case .fresh: return ("Live", "live")
        case .late: return ("Live, delayed", "live, data delayed")
        case .old, .err: return ("Last known", "last known prediction, may be out of date")
        }
    }

    /// Stop screen freshness footer.
    public static func updatedText(lastOk: Double, failed: Bool, level: StaleLevel, now: Double) -> String {
        if lastOk == 0 { return failed ? "Can't reach the shuttle feed. Retrying." : "Waiting for live data" }
        if level == .err { return "Last live update " + TimeFmt.clock(lastOk) + ". Retrying." }
        return "Updated " + TimeFmt.ago(lastOk, from: now)
    }

    /// Alert time window for the Alerts screen: "Until 4:12 PM" / "Since 9:00 AM" / "Until Oct 12" ('' none).
    /// Chicago days and times by default, like every clock time in the app.
    public static func alertWindow(_ a: ServiceAlert, now: Double, calendar: Calendar = Schedule.chicagoCal) -> String {
        guard let p = a.activePeriods.first(where: { w in (w.start == nil || w.start == 0 || w.start! <= now) && (w.end == nil || w.end == 0 || w.end! >= now) }) else { return "" }
        let today = Date(timeIntervalSince1970: now)
        func sameDay(_ t: Double) -> Bool { calendar.isDate(Date(timeIntervalSince1970: t), inSameDayAs: today) }
        if let e = p.end, e != 0, sameDay(e) { return "Until " + TimeFmt.clock(e, timeZone: calendar.timeZone) }
        if let s = p.start, s != 0, sameDay(s) { return "Since " + TimeFmt.clock(s, timeZone: calendar.timeZone) }
        if let e = p.end, e != 0 { return "Until " + dayLabel(e, calendar: calendar) }
        return ""
    }

    /// Alert period for Settings: "4:12 PM to 6:00 PM" / "Oct 12 4:12 PM to ..." / "Until ..." / "Since ...".
    public static func alertPeriod(_ a: ServiceAlert, now: Double, calendar: Calendar = Schedule.chicagoCal) -> String {
        guard let p = a.activePeriods.first(where: { w in (w.start == nil || w.start == 0 || w.start! <= now) && (w.end == nil || w.end == 0 || w.end! >= now) }) else { return "" }
        let start = p.start ?? 0, end = p.end ?? 0
        if start == 0 && end == 0 { return "" }
        let today = Date(timeIntervalSince1970: now)
        func f(_ t: Double) -> String {
            let c = TimeFmt.clock(t, timeZone: calendar.timeZone)
            return calendar.isDate(Date(timeIntervalSince1970: t), inSameDayAs: today) ? c : dayLabel(t, calendar: calendar) + " " + c
        }
        if start != 0 && end != 0 { return "\(f(start)) to \(f(end))" }
        return end != 0 ? "Until \(f(end))" : "Since \(f(start))"
    }

    static func dayLabel(_ t: Double, calendar: Calendar) -> String {
        let df = DateFormatter()
        df.calendar = calendar
        df.timeZone = calendar.timeZone
        df.locale = Locale(identifier: "en_US")
        df.setLocalizedDateFormatFromTemplate("MMMd")
        return df.string(from: Date(timeIntervalSince1970: t))
    }

    /// Words that make an alert important (alerts.js: severity WARNING/SEVERE, or detour / cancel / suspend / closed).
    public static func isSevere(_ a: ServiceAlert) -> Bool {
        let t = (a.header.isEmpty ? a.description : a.header).lowercased()
        return ["detour", "cancel", "suspend", "closed"].contains { t.contains($0) }
    }

    /// The Current trip alert banner: ("Service alert" | "N service alerts", first title + " and N more").
    /// A phone number in alert text and its call link (web alerts.js alertBodyHTML): the operator's alert can say
    /// whom to call when buses do not show ("please contact 773-655-9934").
    public struct PhoneLink: Hashable, Sendable {
        public var shown: String
        public var url: String
    }

    /// The phone numbers in `text` ("773-655-9934", "(773) 702-8181", "773.702.8181"), each once, as tel: links.
    public static func phoneLinks(_ text: String) -> [PhoneLink] {
        guard !text.isEmpty, let re = try? NSRegularExpression(pattern: #"(?:^|[^\d])(\(?\d{3}\)?[ .-]?\d{3}[.-]\d{4})(?!\d)"#) else { return [] }
        let ns = text as NSString
        var out: [PhoneLink] = []
        for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let shown = ns.substring(with: m.range(at: 1))
            let url = "tel:+1" + shown.filter { $0.isASCII && $0.isNumber }
            if !out.contains(where: { $0.url == url }) { out.append(PhoneLink(shown: shown, url: url)) }
        }
        return out
    }

    /// The number the shuttle operator gives in its own alerts ("please contact 773-655-9934 for assistance"), for
    /// the primary call button where no bus is reporting: the first number in the alerts' text, as written, that is
    /// not our official 773.702.8181 (which is always offered next to it). Never hardcoded: it comes from the live
    /// feed, so it stays current. nil when the alerts give no other number.
    public static func operatorPhone(_ alerts: [ServiceAlert]) -> PhoneLink? {
        let official = "tel:+1" + phone.filter(\.isNumber)
        for a in alerts {
            if let p = (phoneLinks(a.header) + phoneLinks(a.description)).first(where: { $0.url != official }) { return p }
        }
        return nil
    }

    public static func alertBanner(_ alerts: [ServiceAlert]) -> (head: String, line: String)? {
        guard let first = alerts.first else { return nil }
        let n = alerts.count
        let title = first.header.isEmpty ? "Service change" : first.header
        return (n == 1 ? "Service alert" : "\(n) service alerts", title + (n > 1 ? " and \(n - 1) more" : ""))
    }
}

/// Station search (web ui/views/pick.js matchStations, ui/views/settings.js searchStations).
public enum StationSearch {
    public struct Match: Hashable, Sendable {
        public var id: String
        public var name: String
        public var coord: LatLon
    }

    /// Stations whose name contains the query, or whose words start with every typed word ("57th metra" finds
    /// "57th St. & Metra (NB)"). Order: name starts with it, a word starts with it, all words match, anywhere;
    /// then alphabetical (numbers in numeric order). Empty query = every served station alphabetically.
    public static func match(_ stops: [String: Stop], stopRoutes: [String: [String]], _ q: String, max: Int = 40) -> [Match] {
        let needle = q.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let qw = PlaceIndex.norm(needle).split(separator: " ").map(String.init)
        func words(_ n: String) -> Bool {
            let nw = PlaceIndex.norm(n).split(separator: " ")
            return !qw.isEmpty && qw.allSatisfy { w in nw.contains { $0.hasPrefix(w) } }
        }
        func rank(_ n: String) -> Int {
            if needle.isEmpty { return 0 }
            if n.hasPrefix(needle) { return 0 }
            if n.contains(" " + needle) { return 1 }
            return words(n) ? 2 : 3
        }
        var out: [(m: Match, r: Int)] = []
        for (id, s) in stops where !(stopRoutes[id] ?? []).isEmpty {
            let low = s.name.lowercased()
            guard needle.isEmpty || low.contains(needle) || words(s.name) else { continue }
            out.append((Match(id: id, name: s.name, coord: s.coord), rank(low)))
        }
        out.sort { a, b in
            if a.r != b.r { return a.r < b.r }
            let c = a.m.name.compare(b.m.name, options: [.numeric, .caseInsensitive], locale: Locale(identifier: "en_US"))
            return c != .orderedSame ? c == .orderedAscending : a.m.id < b.m.id
        }
        return Array(out.prefix(max).map(\.m))
    }

    /// Settings station search: case-insensitive, word-start first, served stations only, max 6.
    public static func settings(_ stops: [String: Stop], stopRoutes: [String: [String]], _ q: String) -> [Match] {
        let s = q.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !s.isEmpty else { return [] }
        var out: [(m: Match, r: Int)] = []
        for (id, st) in stops where !(stopRoutes[id] ?? []).isEmpty {
            let name = st.name.lowercased()
            guard let r = name.range(of: s) else { continue }
            let before = r.lowerBound == name.startIndex ? nil : name[name.index(before: r.lowerBound)]
            let wordStart = before == nil || !(before!.isLetter || before!.isNumber || before! == "_")
            out.append((Match(id: id, name: st.name, coord: st.coord), wordStart ? 0 : 1))
        }
        out.sort { a, b in
            if a.r != b.r { return a.r < b.r }
            let c = a.m.name.compare(b.m.name, locale: Locale(identifier: "en_US"))
            return c != .orderedSame ? c == .orderedAscending : a.m.id < b.m.id
        }
        return Array(out.prefix(6).map(\.m))
    }

    /// Served stops within `maxM` of a point, nearest first (pick.js stopsNear). `hidden` routes do not count.
    public static func near(_ S: StaticData, _ p: LatLon, maxM: Double = 1500, max: Int = 5, hidden: Set<String> = []) -> [Geo.NearStop] {
        guard p.isValid else { return [] }
        var out: [Geo.NearStop] = []
        for (id, s) in S.stops where s.coord.isValid {
            let rs = (S.stopRoutes[id] ?? []).filter { !hidden.contains($0) }
            if rs.isEmpty { continue }
            let d = Geo.hav(p, s.coord)
            if d <= maxM { out.append(Geo.NearStop(id: id, name: s.name, lat: s.lat, lon: s.lon, d: d)) }
        }
        out.sort { $0.d < $1.d || ($0.d == $1.d && $0.id < $1.id) }
        return Array(out.prefix(max))
    }
}

/// Route detail words (web ui/views/route.js busPositions).
/// The words of the compact station rows on Current trip and My Routes (web nearby-cards.js whenSay / subText, 2026-11-20).
public enum RowText {
    /// A compact row's time for VoiceOver (web whenSay): "in 4 minutes" (", estimate" while the feed is stale), "arriving
    /// now", "arrives in about 5 minutes, estimated", "3 stops away, not live".
    public static func whenSay(_ a: StationTimes.StationTime, now: Double, stale: Bool) -> String {
        if a.kind == .est { return StationTimes.when(a, now: now) }
        let m = max(0, TimeFmt.minsUntil(a.t, from: now))
        return m < 1 ? "arriving now" : "in \(m) minute\(m == 1 ? "" : "s")" + (stale ? ", estimate" : "")
    }

    /// A compact row's second line (web subText): "Red Line \u{00B7} Bus 2" (live), "est. \u{00B7} Red Line, Bus 2" (one
    /// middle dot at most). `tag`: `StationTimes.kindTag`; `num`: "Bus 2" on a line with several buses, else "".
    public static func subText(long: String, tag: String, num: String) -> String {
        if !tag.isEmpty {
            return [tag, long + (num.isEmpty ? "" : (long.isEmpty ? "" : ", ") + num)].filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")
        }
        return long + (num.isEmpty ? "" : " \u{00B7} " + num)
    }
}

public enum RouteText {
    /// A station's time for VoiceOver, after the stop's name (web route.js stationSay): "next bus in 3 min", "Bus 2 in about
    /// 5 min, estimated", "next bus is 3 stops away, not live", "a bus is heading here, not live", "next bus scheduled
    /// 1:15 PM, not live"; no time: "no prediction" ("no prediction for Bus 2"). `who`: "next bus" / "Bus 2"; `shown`:
    /// `StationTimes.words` of `row`; `pick`: the picked bus's name.
    public static func stationSay(_ who: String, _ row: StationTimes.StationTime?, _ shown: StationTimes.Shown?, pick: String = "") -> String {
        guard let shown, let row else { return pick.isEmpty ? "no prediction" : "no prediction for \(pick)" }
        if shown.far {
            if (row.away ?? 0) > 0 { return "\(who) is \(shown.say)" }
            return "\(who == "next bus" ? "a bus" : who) is heading here, \(StationTimes.Words.notLiveSay)"
        }
        return "\(who) \(shown.say)"
    }

    /// The route page's footer (web route.js stationFoot): what the times are, one sentence per mark shown. Only live
    /// times: "Times are live predictions. Bus positions are approximate."; with est. or Scheduled times (or "Not live"):
    /// "Unmarked times are live predictions. ..." + the est. / Scheduled sentences (`StationTimes.Notes`). A stale feed's
    /// note replaces the first sentence. `kinds`: "live", "est", "far", "sched".
    public static func stationFoot(_ kinds: Set<String>, stale: String? = nil) -> String {
        let est = kinds.contains("est"), sch = kinds.contains("sched"), marked = est || sch || kinds.contains("far")
        let first = stale ?? (marked ? StationTimes.Notes.live : "Times are live predictions. Bus positions are approximate.")
        return [first, est ? StationTimes.Notes.est : "", sch ? StationTimes.Notes.sched : ""].filter { !$0.isEmpty }.joined(separator: " ")
    }

    public struct BusSpot: Hashable, Sendable {
        /// The rail marker's text: "Bus 2" for a numbered bus (`BusNumbers`, owner 2026-10-30), else the fleet label.
        public var label: String
        /// The bus key (`BusNumbers.key`: vehicle id, else label): picking it shows that bus's own times.
        public var key: String? = nil
        /// Its number when the route shows two or more buses.
        public var number: Int? = nil
        /// "Bus 2" / "Bus 101" / "This bus" (`BusNumbers.name`).
        public var name: String = "This bus"
        /// Index (in the route's unique stop order) of the stop it heads to; `prev` the one before (nil at a line start).
        public var next: Int
        public var prev: Int?
        public var frac: Double
        public var stale: Bool
        public var seen: Double
        public var text: String
    }

    /// The route page's line for its buses more than a block off it (`OffRoute`, owner 2026-11-06; web core/offroute.js
    /// awayText): "" for none, "1 bus is away from the route and hidden from the map.", "2 buses are away from ...".
    public static func awayText(_ n: Int) -> String {
        guard n > 0 else { return "" }
        let who = n == 1 ? "1 bus is" : "\(n) buses are"
        return who + " away from the route and hidden from the map."
    }

    /// The note under a scheduled route with no bus on the map (web ui/views/route.js noLiveNote): a bus more than a
    /// block off the route does send its location, so the note then says no bus is ON the route.
    public static func noLiveNote(away: Int) -> String {
        (away > 0 ? "No bus is on this route right now" : "No bus on this route is sending its location")
            + ", so we can't confirm it's running. Call 773.702.8181 before you rely on it."
    }

    /// Is the route closed right now (owner 2026-10-27: then "Hours & service" comes before the stops)? No bus of it
    /// running and the schedule does not say it runs now: a scheduled route whose buses send no location stays open,
    /// and so does a bus running outside the timetable. Web ui/views/route.js `routeClosed`.
    public static func closed(running: Int, service: ServiceData?, rid: String, now: Double) -> Bool {
        running == 0 && Schedule.isScheduledNow(service, rid, now) != true
    }

    /// Ordered unique stop ids of a route (a loop's repeated last stop is dropped).
    public static func stopOrder(_ list: [String]?) -> [String] {
        var out: [String] = []
        for id in list ?? [] where !out.contains(id) { out.append(id) }
        return out
    }

    /// Where each live bus of a route is along the stop order, with a sentence for each. `numbers` (bus key -> number,
    /// `BusNumbers`) names a route's buses "Bus 1", "Bus 2" when it shows two or more (web route.js busPositions).
    public static func busPositions(_ S: StaticData, buses: [VehiclePosition], rid: String, now: Double,
                                    numbers: [String: Int] = [:], transitioning: Set<String> = []) -> [BusSpot] {
        let list = S.routeStops[rid] ?? [], ids = stopOrder(list)
        let loop = list.count > 2 && list.first == list.last
        func name(_ i: Int) -> String { S.stops[ids[i]]?.name ?? ids[i] }
        var out: [BusSpot] = []
        for b in buses where b.trip.routeId == rid {
            guard let sid = b.stopId, let next = ids.firstIndex(of: sid) else { continue }
            let prev: Int? = next > 0 ? next - 1 : loop && ids.count > 1 ? ids.count - 1 : nil
            var frac = 0.5
            if let pi = prev, let a = S.stops[ids[pi]], let n = S.stops[ids[next]], b.coord.isValid {
                let dp = Geo.hav(a.coord, b.coord), dn = Geo.hav(b.coord, n.coord)
                if dp + dn > 0 { frac = min(0.9, max(0.1, dp / (dp + dn))) }
            }
            let seen = b.timestamp, stale = seen != 0 && now - seen > 60
            let key = BusNumbers.key(b), num = key.flatMap { numbers[$0] }
            let called = BusNumbers.name(number: num, label: b.vehicle.label ?? b.vehicle.id)
            let label = num != nil ? called : b.vehicle.label ?? b.vehicle.id ?? ""
            // off its line on its way to a new line (`Seen`, owner 2026-11-11): where Passio says it heads next would mislead
            var text = b.vehicle.id.map(transitioning.contains) == true ? "\(called): \(Seen.transitionText)"
                : "\(called) " + (prev == nil ? "approaching \(name(next))" : "between \(name(prev!)) and \(name(next)), heading to \(name(next))")
            if stale { text += ", location from \(TimeFmt.ago(seen, from: now))" }
            out.append(BusSpot(label: label, key: key, number: num, name: called, next: next, prev: prev, frac: frac, stale: stale, seen: seen, text: text))
        }
        return out
    }

    /// Where the timetable puts a bus, from the stations' Scheduled times (owner 2026-12-08: the schedules were "laid out
    /// in a confusing way"; web route.js schedGhosts): with no live bus each station shows its next scheduled time, so on
    /// a loop the times jump back where a scheduled bus is out ("7:07 PM" then "6:19 PM": the stations behind it wait for
    /// the next lap). A station whose Scheduled time is later than the next station's means that bus has passed it and
    /// heads to the next one. `rows`: the station times in route order (`StationTimes.stationTime`); returns each index i
    /// with a scheduled bus between station i and i + 1 (the first, after the last on a loop of more than 2 stations).
    public static func schedGhosts(_ rows: [StationTimes.StationTime?], loop: Bool) -> [Int] {
        let n = rows.count
        var out: [Int] = []
        for i in 0..<n {
            let j = i + 1 < n ? i + 1 : loop && n > 2 ? 0 : -1
            guard j >= 0, let a = rows[i], let b = rows[j], a.kind == .sched, b.kind == .sched, b.t < a.t else { continue }
            out.append(i)
        }
        return out
    }

    /// "Scheduled bus between Ellis Ave & 57th St and Levi Hall (W), not live" (web route.js ghostText): one row per
    /// `schedGhosts` index above the stops, plain text (nothing to pick: it is the timetable, not a bus).
    public static func ghostText(_ from: String, _ to: String) -> String {
        "Scheduled bus between \(from) and \(to), not live"
    }

    /// What VoiceOver calls that list (web aria-label).
    public static let ghostListLabel = "Where the timetable puts the buses"

    /// Scheduled buses by hour for the Schedule card's day (web route.js renderBuses(v.day, v.when)): the same day the
    /// card shows, named the same ("today", "Wednesday" after midnight, "weekdays"). nil = nothing worth a chart (no bus
    /// counts, or one bus all day).
    public static func busesChart(_ day: ServiceDay?, when: String) -> (when: String, list: [Schedule.HourCount])? {
        let list = Schedule.hourBuses(day)
        guard let first = list.first else { return nil }
        let maxN = list.map(\.buses).max() ?? 0
        if maxN <= 1 && list.allSatisfy({ $0.buses == first.buses }) { return nil }
        return (when, list)
    }

    /// The note under the schedule (owner 2026-11-09: "a disclaimer that the bus schedules don't often follow this
    /// schedule"; web route.js headwayNote): "Posted schedule, times at Harper Court. ..." with the University's posted
    /// schedule, "Timetable only, ..." without.
    public static func headwayNote(_ stopName: String?, posted: Bool = false) -> String {
        let at = (stopName ?? "").isEmpty ? "" : ", times at \(stopName!)"
        return "\(posted ? "Posted schedule" : "Timetable only")\(at). Buses often don't keep to this schedule, so go by the live times when buses are running."
    }

    /// "2026-12-08" -> "Dec 8, 2026" (the posted schedule's check date); "" when it is not such a date.
    public static func isoText(_ iso: String) -> String {
        let p = iso.split(separator: "-", omittingEmptySubsequences: false)
        guard p.count == 3, p[0].count == 4, p[1].count == 2, p[2].count == 2,
              p.allSatisfy({ $0.allSatisfy { $0.isASCII && $0.isNumber } }),
              let m = Int(p[1]), let d = Int(p[2]), (1...12).contains(m), (1...31).contains(d) else { return "" }
        return "\(Schedule.months[m - 1]) \(d), \(p[0])"
    }

    /// The posted schedule's own page, only when it is the University's (web route.js POSTED_PAGE,
    /// ^https://safety-security\.uchicago\.edu/[\w\-./]*$): a link never comes from anywhere else.
    public static func postedPage(_ s: String) -> URL? {
        let head = "https://safety-security.uchicago.edu/".unicodeScalars
        guard s.unicodeScalars.starts(with: head) else { return nil }
        let ok = s.unicodeScalars.dropFirst(head.count).allSatisfy { c in
            switch c {
            case "a"..."z", "A"..."Z", "0"..."9", "_", "-", ".", "/": return true
            default: return false
            }
        }
        return ok ? URL(string: s) : nil
    }

    /// The Schedule section's last line (web route.js sourceFoot): where the hours and times come from. `linkText` inside
    /// `text` links to `url` (the University's page only).
    public struct SourceFoot: Hashable, Sendable {
        public var text: String
        /// "posted schedule" ("" without a posted schedule).
        public var linkText: String
        public var url: URL?
    }

    public static func sourceFoot(_ svc: ServiceData, posted: Schedule.Posted?) -> SourceFoot {
        guard posted != nil else {
            return SourceFoot(text: "Hours and bus counts come from the official published schedule. Live service may differ.", linkText: "", url: nil)
        }
        let when = isoText(svc.posted?.checked ?? "")
        let text = "Hours and how often: the University's posted schedule" + (when.isEmpty ? "" : " (checked \(when))")
            + ". Bus counts and exact times: Passio's timetable within those hours. Live service may differ."
        return SourceFoot(text: text, linkText: "posted schedule", url: postedPage(svc.posted?.source ?? ""))
    }

    static let plural = ["Weekday": "weekdays", "Weekend": "weekends", "Every day": "every day"]

    /// The section title's day for a tab: "today", "Wednesday" (after midnight, the evening's service), "weekends", "Saturdays".
    public static func tabWhen(_ tab: Schedule.DayTab, key: String) -> String {
        if tab.today { return tab.yesterday ? Schedule.dayName[key] ?? key : "today" }
        return tabPlural(tab)
    }

    /// A tab's days as a plural: "weekdays", "weekends", "every day", "Saturdays", else its label ("Mon-Thu").
    static func tabPlural(_ tab: Schedule.DayTab) -> String {
        if let p = plural[tab.label] { return p }
        return tab.keys.count == 1 ? (Schedule.dayName[tab.keys[0]] ?? tab.label) + "s" : tab.label
    }

    /// Which day the route page's Schedule card shows (web route.js scheduleView).
    public struct ScheduleView: Sendable {
        /// Day tabs only for days that have service (all of them when none lists departures, an older service.json).
        public var tabs: [Schedule.DayTab]
        public var tab: Schedule.DayTab
        /// The day the card and the bars show (a holiday with no service: the regular day's timetable).
        public var day: ServiceDay?
        /// "today", "Wednesday", "weekdays", "Saturdays".
        public var when: String
        /// "No service today. Next service Monday." when today has none and another tab is shown, else "".
        public var off: String
    }

    /// The card's day (web route.js scheduleView): tabs only for days that have service, so a weekday route on a Saturday
    /// shows its weekday schedule under "No service today. Next service Monday." (no empty "Weekend" tab; the week rows
    /// already say "Sat-Sun No service"). A holiday with no service shows the regular day's schedule under the tab's note.
    /// The rider's tab `tabId` wins while on the page (nil or unknown = today's).
    public static func scheduleView(_ svc: ServiceData, rid: String, now: Double, tabId: String?) -> ScheduleView? {
        guard let t = Schedule.scheduleTabs(svc, rid, now), let r = Schedule.routeService(svc, rid) else { return nil }
        func regular(_ x: Schedule.DayTab) -> ServiceDay? { r.days[x.keys[0]] }
        func runs(_ x: Schedule.DayTab) -> Bool { !Schedule.departures(x.day).isEmpty || !Schedule.departures(regular(x)).isEmpty }
        let served = t.tabs.filter(runs), tabs = served.isEmpty ? t.tabs : served
        let today = t.tabs.first { $0.id == t.selected }
        let tab = tabs.first { $0.id == tabId } ?? tabs.first { $0.id == t.selected } ?? tabs[0]
        let real = !Schedule.departures(tab.day).isEmpty || (served.isEmpty && tab.day != nil)   // no dep lists at all: today's hours
        let when = tab.today && real ? tabWhen(tab, key: t.key) : tabPlural(tab)
        var off = ""
        if !served.isEmpty, let today, !runs(today), tab.id != today.id {
            off = "No service today" + (today.next.map { ". Next service " + (Schedule.dayName[$0] ?? $0) } ?? "") + "."
        }
        return ScheduleView(tabs: tabs, tab: tab, day: real ? tab.day : regular(tab), when: when, off: off)
    }

    /// The route page's Schedule card (owner 2026-12-08: "the bus schedules especially 53st are laid out in a confusing
    /// way. They are also not following the posted proper schedule on the UChicago bus schedule."; web route.js
    /// renderPlan): the week's hours, then (when the day lists departures) day tabs, "How often, today" with one row per
    /// range, time range first, the last bus and where it leaves, Show all times, the disclaimer; then the bars for the
    /// same day.
    public struct ScheduleCard: Sendable {
        /// "Mon-Fri" "7:00 AM to 6:00 PM", "Sat-Sun" "No service".
        public var week: [Schedule.WeekRow]
        /// The card's day; nil = no day tabs (no schedule data).
        public var view: ScheduleView?
        /// How often and the times; nil when the day lists no departures (an older service.json): the week rows alone.
        public var plan: Plan?
        /// "Scheduled buses by hour, <barsWhen>" for the card's day; empty = no chart.
        public var bars: [Schedule.HourCount]
        public var barsWhen: String

        public struct Plan: Sendable {
            /// "How often, today" / "How often, weekdays" / "How often, Wednesday" (after midnight).
            public var title: String
            /// "No service today. Next service Monday.", else the tab's note ("Holiday schedule today: no service"), else "".
            public var dayNote: String
            /// One row per range, the time range first (`HeadwayLine.when`) then how often (`text`).
            public var lines: [Schedule.HeadwayLine]
            /// "Last bus 6:00 PM from Harper Court (NE Corner)"; "" without a posted final departure.
            public var last: String
            /// Show all times is offered: the day has set times to list (not on the Red Line or the Downtown Campus Connector).
            public var showTimes: Bool
            /// The tab the times table marks (today's Now and Next only when today lists its own departures).
            public var timesTab: Schedule.DayTab
            public var deps: [Int]
            /// The posted schedule that applies to the tab's days (nil: the timetable alone).
            public var posted: Schedule.Posted?
            public var disclaimer: String
            /// The stop the times are for ("" when unknown).
            public var stop: String
        }
    }

    /// The Schedule card for the tab `tabId` (nil or unknown = today's). nil = no schedule data for the route.
    public static func scheduleCard(_ svc: ServiceData, rid: String, now: Double, tabId: String?, stops: [String: Stop],
                                    clock: (Int) -> String = { TimeFmt.clockOfDay($0) }) -> ScheduleCard? {
        guard let rs = Schedule.routeService(svc, rid) else { return nil }
        let v = scheduleView(svc, rid: rid, now: now, tabId: tabId)
        let chart = v.flatMap { x in busesChart(x.day, when: x.when) }
        var card = ScheduleCard(week: Schedule.weekSummary(svc, rid), view: v, plan: nil, bars: chart?.list ?? [], barsWhen: chart?.when ?? "")
        guard let v else { return card }
        let deps = Schedule.departures(v.day)
        guard !deps.isEmpty else { return card }   // no departures known (an older service.json): the hours alone
        let posted = Schedule.postedOf(svc, rid)
        let use = posted.flatMap { p in p.days.isEmpty || v.tab.keys.contains(where: p.days.contains) ? p : nil }
        let at = (use?.from).flatMap { $0.isEmpty ? nil : $0 } ?? rs.at ?? ""
        let name = at.isEmpty ? "" : stops[at]?.name ?? ""
        let last = use?.last.map { "Last bus " + clock($0) + (name.isEmpty ? "" : " from \(name)") } ?? ""
        var tt = v.tab
        if !(v.tab.today && !Schedule.departures(v.tab.day).isEmpty) { tt.today = false }   // a holiday: no Now on the regular day
        card.plan = ScheduleCard.Plan(title: "How often, \(v.when)", dayNote: v.off.isEmpty ? v.tab.note : v.off,
                                      lines: Schedule.scheduleRows(use, deps).map { Schedule.headwayLine($0, clock: clock) },
                                      last: last, showTimes: Schedule.timesRows(use, deps).contains { $0.hourRow != nil },
                                      timesTab: tt, deps: deps, posted: use, disclaimer: headwayNote(name, posted: use != nil), stop: name)
        return card
    }

    /// One row of the times table (web route.js timesTable): an hour of departures, or a window the University posts no
    /// set times for (`untimed`).
    public struct TimesRow: Hashable, Sendable {
        public var h: Int
        /// "7 AM", or "07" on a 24 hour clock; a window without set times: its span ("4:00 to 9:00 PM").
        public var hour: String
        /// ":00", ":30" (none for a window without set times)
        public var minutes: [String]
        /// Index in `minutes` of the next bus (today's tab only).
        public var next: Int?
        /// The current hour, or now is inside the window (today's tab only).
        public var now: Bool
        /// What VoiceOver reads: "10 AM, now. 10:00 AM, 10:15 AM, next, 10:30 AM"; "4:00 to 9:00 PM, now. Every 15 to 30
        /// minutes, no set times".
        public var say: String
        /// "Every 15 to 30 min, no set times" for a window without set times, else nil.
        public var untimed: String? = nil
        /// Unique within a table ("h7", "w960").
        public var id: String = ""
    }

    /// What VoiceOver reads for a window without set times: "Every 15 to 30 minutes, no set times".
    static func untimedSay(_ w: Schedule.PostedWindow) -> String {
        let e = w.every ?? 0
        return (w.max.map { "Every \(e) to \($0) minutes" } ?? "About every \(e) minute\(e == 1 ? "" : "s")") + ", no set times"
    }

    /// The expanded times table for a tab (`deps`: the card's departures, default the tab's own): one row per hour, the
    /// hour then its departures as minutes, a window with a posted pace but no set times as ONE row of its own ("4:00 to
    /// 9:00 PM" "Every 15 to 30 min, no set times"; `Schedule.timesRows`), never Passio's minutes. On today's tab the
    /// current hour ("Now") and the next bus ("Next"), with the line above the table: "Now: Every 15 to 30 min, no set
    /// times" inside such a window, before one "Buses from 4:00 PM, every 15 to 30 min, no set times" (in both, no Next
    /// mark on the set time after it), else "Next scheduled bus 9:30 PM" or "No more scheduled buses today."; "" on other tabs.
    public static func timesTable(_ tab: Schedule.DayTab, deps: [Int]? = nil, posted: Schedule.Posted? = nil, now: Double, h24: Bool,
                                  clock: (Int) -> String = { TimeFmt.clockOfDay($0) }) -> (line: String, rows: [TimesRow]) {
        let deps = deps ?? Schedule.departures(tab.day)
        let entries = Schedule.timesRows(posted, deps)
        let listed = entries.compactMap(\.hourRow).flatMap(\.times)
        var cur = -1, next: Int? = nil, nm = -1, line = ""
        if tab.today {
            nm = Schedule.nowMinute(deps, localMin: Schedule.localParts(now).min, yesterday: tab.yesterday, allDay: Schedule.allDay(tab.day))
            cur = nm / 60
            next = Schedule.nextDeparture(listed, now: nm)
            let notes = entries.compactMap(\.noteWindow)
            // before a window with no set times (North at 2 PM: 4 to 9 PM every 15 to 30 min) the next bus is in it, not
            // at the first set time after it (9:00 PM); inside one too. The Next mark only goes with "Next scheduled bus"
            let ahead = notes.first { w in w.from > nm && (next.map { w.from < $0 } ?? true) }
            let inside = notes.first(where: { nm >= $0.from && nm < $0.to })
            if let w = inside {
                line = "Now: " + Schedule.untimedText(w)
            } else if let a = ahead {
                let t = Schedule.untimedText(a)
                line = "Buses from " + clock(a.from) + ", " + t.prefix(1).lowercased() + String(t.dropFirst())
            } else {
                line = next.map { "Next scheduled bus " + clock($0) } ?? "No more scheduled buses today."
            }
            if ahead != nil || inside != nil { next = nil }
        }
        let rows = entries.map { e -> TimesRow in
            switch e {
            case .note(let w):
                let isNow = nm >= w.from && nm < w.to, span = Schedule.clockPair(w.from, w.to, clock, " to ")
                return TimesRow(h: w.from / 60, hour: span, minutes: [], next: nil, now: isNow,
                                say: span + (isNow ? ", now" : "") + ". " + untimedSay(w), untimed: Schedule.untimedText(w), id: "w\(w.from)")
            case .hour(let r):
                let isNow = r.h == cur
                let say = Schedule.hourLabel(r.h) + (isNow ? ", now" : "") + ". " + r.times.map { clock($0) + ($0 == next ? ", next" : "") }.joined(separator: ", ")
                return TimesRow(h: r.h, hour: h24 ? String(format: "%02d", r.h % 24) : Schedule.hourLabel(r.h),
                                minutes: r.times.map { String(format: ":%02d", $0 % 60) }, next: r.times.firstIndex { $0 == next },
                                now: isNow, say: say, id: "h\(r.h)")
            }
        }
        return (line, rows)
    }

    /// One line per group: "7 AM to 9 AM: 3 buses" (route.js buses-by-hour list).
    public static func hoursLines(_ list: [Schedule.HourCount]) -> [String] {
        Schedule.groupHours(list).map { "\(Schedule.hourLabel($0.from)) to \(Schedule.hourLabel($0.to)): \($0.buses) bus\($0.buses > 1 ? "es" : "")" }
    }

    /// Today's hours note for a calendar exception: " (reduced schedule)" / " (schedule change)" / " (extra service)".
    public static func exceptionNote(_ h: Schedule.Hours) -> String {
        switch h.exception {
        case "removed"?: return h.first != nil ? " (reduced schedule)" : " (schedule change)"
        case "added"?: return " (extra service)"
        default: return ""
        }
    }
}

extension Custom {
    /// Default name for a new custom route: "My route N" not already used (routes.js defaultName).
    public static func defaultName(_ s: RouteState) -> String {
        let used = Set(s.customRoutes.map(\.name))
        var n = s.customRoutes.count + 1
        while used.contains("My route \(n)") { n += 1 }
        return "My route \(n)"
    }
}
