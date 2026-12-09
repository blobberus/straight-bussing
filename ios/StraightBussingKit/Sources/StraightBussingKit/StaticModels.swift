import Foundation

/// A shuttle route (web/data/routes.json entry).
public struct Route: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var short: String
    public var long: String
    /// '#RRGGBB' (may be empty in the data).
    public var color: String
    public var textColor: String
    /// Other ids Passio uses for this route ("alias_ids": the GTFS shape ids of its trips). Its service alerts can
    /// name a route by one (the North alert of 2026-10-14 named 38734; DC-009): `Arrivals.alertRouteIds`.
    public var aliasIds: [String]

    public init(id: String, short: String = "", long: String = "", color: String = "", textColor: String = "",
                aliasIds: [String] = []) {
        self.id = id; self.short = short; self.long = long; self.color = color; self.textColor = textColor
        self.aliasIds = aliasIds
    }

    /// Long name, else short name, else the id.
    public var displayName: String { !long.isEmpty ? long : !short.isEmpty ? short : id }
    /// Text for a route chip: short name, else the initial of the long name.
    public var chipText: String { !short.isEmpty ? short : String(long.prefix(1)).uppercased() }
}

/// A stop (web/data/stops.json entry).
public struct Stop: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var lat: Double
    public var lon: Double
    public init(id: String, name: String, lat: Double, lon: Double) {
        self.id = id; self.name = name; self.lat = lat; self.lon = lon
    }
    public var coord: LatLon { LatLon(lat: lat, lon: lon) }
}

/// Street address of a stop (web/data/stop_addresses.json entry).
public struct StopAddress: Codable, Hashable, Sendable {
    public var address: String
    public var street: String?
    public var neighborhood: String?
}

/// One day of scheduled service (service.json `days.<key>` or an exception's `hours`).
public struct ServiceDay: Codable, Hashable, Sendable {
    public var first: String?
    public var last: String?
    public var trips: Int?
    /// Scheduled vehicles in service per local hour (24 entries).
    public var buses: [Int]?
    /// Service windows [['HH:MM','HH:MM']]; times may be >= 24:00 (after midnight).
    public var spans: [[String]]?
    /// Departures at the route's reference stop (`RouteService.at`), delta coded service-day minutes: [first, gap, ...]
    /// (`Schedule.departures` decodes it). Junk here never costs the day: it decodes to nil.
    public var dep: [Int]?
    /// Passio's own listed hours [['HH:MM','HH:MM']] where web/data follows the University's posted schedule and they
    /// differ (tools/build_gtfs.py posted_service; the 53rd: posted 7:00 AM to 6:00 PM, listed 7:00 AM to 7:25 PM). Riders
    /// read the posted hours (`spans`); the display rules tuned on Passio's hours read these (`Schedule.isListedNow`,
    /// `Idle.hoursKey`). Junk here never costs the day: it decodes to nil.
    public var listed: [[String]]?
    public init(first: String? = nil, last: String? = nil, trips: Int? = nil, buses: [Int]? = nil, spans: [[String]]? = nil,
                dep: [Int]? = nil, listed: [[String]]? = nil) {
        self.first = first; self.last = last; self.trips = trips; self.buses = buses; self.spans = spans; self.dep = dep
        self.listed = listed
    }

    enum CodingKeys: String, CodingKey { case first, last, trips, buses, spans, dep, listed }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        first = try c.decodeIfPresent(String.self, forKey: .first)
        last = try c.decodeIfPresent(String.self, forKey: .last)
        trips = try c.decodeIfPresent(Int.self, forKey: .trips)
        buses = try c.decodeIfPresent([Int].self, forKey: .buses)
        spans = try c.decodeIfPresent([[String]].self, forKey: .spans)
        dep = try? c.decodeIfPresent([Int].self, forKey: .dep)
        listed = try? c.decodeIfPresent([[String]].self, forKey: .listed)
    }
}

/// A calendar change (calendar_dates) in the feed window.
public struct ServiceException: Codable, Hashable, Sendable {
    public var date: String
    public var type: String
    public var days: String?
    public var hours: ServiceDay?
    /// Passio's own hours on a day only the posted schedule removes (the South Loop Shuttle's academic breaks;
    /// tools/build_gtfs.py posted_service): riders see no service, the display rules keep reading these
    /// (`Schedule.isListedNow`, `Idle.hoursKey`), as before Dec 8. Junk here never costs the change: it decodes to nil.
    public var listed: [[String]]?
    public init(date: String, type: String, days: String? = nil, hours: ServiceDay? = nil, listed: [[String]]? = nil) {
        self.date = date; self.type = type; self.days = days; self.hours = hours; self.listed = listed
    }

    enum CodingKeys: String, CodingKey { case date, type, days, hours, listed }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        date = try c.decode(String.self, forKey: .date)
        type = try c.decode(String.self, forKey: .type)
        days = try c.decodeIfPresent(String.self, forKey: .days)
        hours = try c.decodeIfPresent(ServiceDay.self, forKey: .hours)
        listed = (try? c.decodeIfPresent([[String]].self, forKey: .listed)) ?? nil
    }
}

/// The University's posted schedule of one route (service.json `routes[rid].posted`, written by
/// tools/posted_schedule.py from data/posted_schedule.json; owner 2026-12-08), as the file has it. `Schedule.postedOf`
/// cleans it (web core/schedule.js postedOf). Junk in it never costs the route: a bad block decodes to nil, a bad field
/// to nil or empty, so an older service.json without it and a newer one with it both load.
public struct PostedBlock: Codable, Hashable, Sendable {
    /// How often in a window: one pace (`15`) or a posted range (`[15, 30]`); anything else decodes to nil.
    public enum Every: Codable, Hashable, Sendable {
        case one(Int)
        case list([Int])
        public init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let n = try? c.decode(Int.self) { self = .one(n) } else { self = .list(try c.decode([Int].self)) }
        }
        public func encode(to encoder: Encoder) throws {
            var c = encoder.singleValueContainer()
            switch self {
            case .one(let n): try c.encode(n)
            case .list(let l): try c.encode(l)
            }
        }
    }

    /// One posted window: 'HH:MM' to 'HH:MM' (may be >= 24:00), how often, and whether the page posts set times for it.
    public struct Window: Codable, Hashable, Sendable {
        public var from: String?
        public var to: String?
        public var every: Every?
        public var set: Bool?
        public init(from: String?, to: String?, every: Every? = nil, set: Bool? = nil) {
            self.from = from; self.to = to; self.every = every; self.set = set
        }
        enum CodingKeys: String, CodingKey { case from, to, every, set }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            from = try? c.decode(String.self, forKey: .from)
            to = try? c.decode(String.self, forKey: .to)
            every = try? c.decode(Every.self, forKey: .every)
            set = try? c.decode(Bool.self, forKey: .set)
        }
    }

    /// Day keys the posted schedule covers ('mon'...'sun'; `Schedule.postedOf` drops anything else).
    public var days: [String]
    /// Posted hours [['HH:MM', 'HH:MM']].
    public var hours: [[String]]
    public var windows: [Window]
    /// The posted final departure 'HH:MM', and the stop id it leaves from.
    public var last: String?
    public var from: String?
    /// The page's own words for the route.
    public var text: String?

    public init(days: [String] = [], hours: [[String]] = [], windows: [Window], last: String? = nil, from: String? = nil,
                text: String? = nil) {
        self.days = days; self.hours = hours; self.windows = windows; self.last = last; self.from = from; self.text = text
    }

    private struct LossyString: Decodable {
        let value: String
        init(from decoder: Decoder) throws { value = (try? decoder.singleValueContainer().decode(String.self)) ?? "" }
    }
    private struct LossyPair: Decodable {
        let value: [String]
        init(from decoder: Decoder) throws { value = ((try? [LossyString](from: decoder)) ?? []).map(\.value) }
    }
    private struct LossyWindow: Decodable {
        let value: Window?
        init(from decoder: Decoder) throws { value = try? Window(from: decoder) }
    }
    enum CodingKeys: String, CodingKey { case days, hours, windows, last, from, text }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        windows = try c.decode([LossyWindow].self, forKey: .windows).compactMap(\.value)   // no window list: no block
        days = ((try? c.decode([LossyString].self, forKey: .days)) ?? []).map(\.value).filter { !$0.isEmpty }
        hours = ((try? c.decode([LossyPair].self, forKey: .hours)) ?? []).map(\.value)
        last = try? c.decode(String.self, forKey: .last)
        from = try? c.decode(String.self, forKey: .from)
        text = try? c.decode(String.self, forKey: .text)
    }
}

/// Schedule summary of one route.
public struct RouteService: Codable, Hashable, Sendable {
    /// Day key ('mon'...'sun') -> hours; a missing key means no service that day.
    public var days: [String: ServiceDay]
    public var exceptions: [ServiceException]
    /// The stop the days' `dep` lists are timed at (the stop most trips leave from; Schedule by hour).
    public var at: String?
    /// The University's posted schedule (`Schedule.postedOf`); nil without one or when it is unreadable.
    public var posted: PostedBlock?

    public init(days: [String: ServiceDay], exceptions: [ServiceException] = [], at: String? = nil, posted: PostedBlock? = nil) {
        self.days = days; self.exceptions = exceptions; self.at = at; self.posted = posted
    }

    private struct LossyDay: Decodable {
        let day: ServiceDay?
        init(from decoder: Decoder) throws { day = try? ServiceDay(from: decoder) }
    }
    private struct LossyException: Decodable {
        let value: ServiceException?
        init(from decoder: Decoder) throws { value = try? ServiceException(from: decoder) }
    }
    enum CodingKeys: String, CodingKey { case days, exceptions, at, posted }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let raw = try c.decode([String: LossyDay].self, forKey: .days)
        var days: [String: ServiceDay] = [:]
        for (k, v) in raw { if let d = v.day { days[k] = d } }
        self.days = days
        self.exceptions = ((try? c.decode([LossyException].self, forKey: .exceptions)) ?? []).compactMap(\.value)
        if let a = try? c.decodeIfPresent(String.self, forKey: .at), !a.isEmpty { self.at = a } else { self.at = nil }
        self.posted = try? c.decodeIfPresent(PostedBlock.self, forKey: .posted)   // junk here never costs the route
    }
}

/// web/data/service.json.
public struct ServiceData: Codable, Hashable, Sendable {
    public struct FeedWindow: Codable, Hashable, Sendable {
        public var start: String
        public var end: String
    }
    /// Where the posted schedules come from (service.json `posted`): the University's page and the day it was checked.
    public struct PostedSource: Codable, Hashable, Sendable {
        public var source: String
        /// 'YYYY-MM-DD'
        public var checked: String
        public init(source: String = "", checked: String = "") { self.source = source; self.checked = checked }
        enum CodingKeys: String, CodingKey { case source, checked }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            source = (try? c.decode(String.self, forKey: .source)) ?? ""
            checked = (try? c.decode(String.self, forKey: .checked)) ?? ""
        }
    }
    public var generated: String?
    public var feed: FeedWindow?
    public var routes: [String: RouteService]
    /// nil in a service.json from before the posted schedule (2026-12-08).
    public var posted: PostedSource?

    public init(generated: String? = nil, feed: FeedWindow? = nil, routes: [String: RouteService] = [:], posted: PostedSource? = nil) {
        self.generated = generated; self.feed = feed; self.routes = routes; self.posted = posted
    }

    private struct LossyRoute: Decodable {
        let value: RouteService?
        init(from decoder: Decoder) throws { value = try? RouteService(from: decoder) }
    }
    enum CodingKeys: String, CodingKey { case generated, feed, routes, posted }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        generated = try? c.decode(String.self, forKey: .generated)
        feed = try? c.decode(FeedWindow.self, forKey: .feed)
        posted = try? c.decode(PostedSource.self, forKey: .posted)
        let raw = (try? c.decode([String: LossyRoute].self, forKey: .routes)) ?? [:]
        var routes: [String: RouteService] = [:]
        for (k, v) in raw { if let r = v.value { routes[k] = r } }
        self.routes = routes
    }
}

/// web/data/segments.json: scheduled seconds per consecutive stop pair.
public struct SegmentsData: Codable, Hashable, Sendable {
    public struct RouteSegments: Codable, Hashable, Sendable {
        public var seg: [Double?]
        public var dwell: Double?
        public var hw: Double?
        public init(seg: [Double?], dwell: Double? = nil, hw: Double? = nil) { self.seg = seg; self.dwell = dwell; self.hw = hw }
        enum CodingKeys: String, CodingKey { case seg, dwell, hw }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            var list: [Double?] = []
            if var u = try? c.nestedUnkeyedContainer(forKey: .seg) {
                while !u.isAtEnd {
                    if (try? u.decodeNil()) == true { list.append(nil); continue }
                    if let d = try? u.decode(Double.self) { list.append(d) } else { _ = try? u.decode(Skip.self); list.append(nil) }
                }
            }
            seg = list
            dwell = try? c.decode(Double.self, forKey: .dwell)
            hw = try? c.decode(Double.self, forKey: .hw)
        }
    }
    public var routes: [String: RouteSegments]
    public init(routes: [String: RouteSegments]) { self.routes = routes }
}

/// Decodes (and discards) any JSON value: advances an unkeyed container past a bad element.
struct Skip: Decodable { init(from decoder: Decoder) throws {} }

/// All static GTFS-derived data the app needs (what data/static.js puts in the store).
public struct StaticData: Sendable {
    public var routes: [String: Route]
    /// Route ids in the web's data order (`Object.keys(routes)`).
    public var routeIds: [String]
    public var stops: [String: Stop]
    /// Route id -> polylines.
    public var shapes: [String: [[LatLon]]]
    /// Route id -> stop ids (first == last means a loop).
    public var routeStops: [String: [String]]
    /// Route ids of `routeStops` in data order.
    public var routeStopIds: [String]
    public var stopRoutes: [String: [String]]
    public var addresses: [String: StopAddress]
    public var service: ServiceData
    public var segments: SegmentsData?
    public var generated: String?
    /// Learned linger spots (idle.json, RouteKnower E28; `Idle`); nil when the file is missing or bad.
    public var idle: IdleData?
    /// The streets each route's buses really drive (corridors.json, RouteKnower E27c; `OffRoute`); nil when missing or bad.
    public var corridors: CorridorData?
    /// The seen service windows (service_seen.json; `Seen` transition windows); nil when missing or bad.
    public var seen: SeenData?
    /// The timetable at every stop (timetable.json; Directions' trip start time, `Timetable`); nil when missing or bad.
    public var timetable: TimetableData?

    public init(routes: [String: Route] = [:], routeIds: [String]? = nil, stops: [String: Stop] = [:],
                shapes: [String: [[LatLon]]] = [:], routeStops: [String: [String]] = [:], routeStopIds: [String]? = nil,
                addresses: [String: StopAddress] = [:], service: ServiceData = ServiceData(),
                segments: SegmentsData? = nil, generated: String? = nil, idle: IdleData? = nil, corridors: CorridorData? = nil,
                timetable: TimetableData? = nil, seen: SeenData? = nil) {
        self.routes = routes
        self.routeIds = routeIds ?? JS.keyOrder(routes.keys)
        self.stops = stops
        self.shapes = shapes
        self.routeStops = routeStops
        self.routeStopIds = routeStopIds ?? JS.keyOrder(routeStops.keys)
        self.stopRoutes = StaticData.deriveStopRoutes(routeStops, order: self.routeStopIds)
        self.addresses = addresses
        self.service = service
        self.segments = segments
        self.generated = generated
        self.idle = idle
        self.corridors = corridors
        self.seen = seen
        self.timetable = timetable
    }

    public var isEmpty: Bool { routes.isEmpty || stops.isEmpty }

    /// stopId -> [routeId] (each route once per stop), routes in data order (data/static.js deriveStopRoutes).
    public static func deriveStopRoutes(_ routeStops: [String: [String]], order: [String]) -> [String: [String]] {
        var out: [String: [String]] = [:]
        for rid in order {
            var seen = Set<String>()
            for id in routeStops[rid] ?? [] where seen.insert(id).inserted { out[id, default: []].append(rid) }
        }
        return out
    }

    /// Ordered route list (data order) for display.
    public var orderedRoutes: [Route] { routeIds.compactMap { routes[$0] } }
}
