import SwiftUI
import StraightBussingKit

/// Route detail (ui/views/route.js): status + today's hours (calendar exceptions named), where each bus is in
/// words, the stop timeline in travel order with the next ETA per stop, "Bus N heading here" pills, direction
/// chevrons and the buses on the rail, the loop note, then "Schedule" read like the University's posted schedule
/// (`RouteScheduleView`: schedule changes incl. this route's service alerts, the week, how often, the last bus, all
/// times, scheduled buses by hour). While the route is closed (Kit
/// `RouteText.closed`: no bus running and not scheduled now) the Schedule comes before the stops (owner 2026-10-27,
/// web route.js routeClosed) and before the no-bus help numbers (owner 2026-10-29); open routes keep the help first.
/// Two or more buses are "Bus 1", "Bus 2" (Kit `BusNumbers`, owner 2026-10-30, web core/busnum.js): tapping a bus here
/// (or See the whole route in its bus menu) picks it and each station shows that bus's own time ("Showing Bus 2's
/// times", "Show the next bus at each stop" or tapping its row again clears it; leaving the page or the map no longer
/// drawing the bus too).
/// A time at every station (owner 2026-11-20: "Shouldn't each station have a predicted arrival time when viewing it?";
/// web route.js stationTime, Kit `StationTimes.stationTime`): a live Passio time ("3 min"; Passio's filler never counts),
/// else an estimate from where a bus of the route is ("~5 min" over "est."; past 10 min "3 stops away" over "Not live"),
/// else, while the route is scheduled now, the timetable's next time there ("1:15 PM" over "Scheduled"). A picked bus:
/// only its own times. The footer explains each mark shown (`RouteText.stationFoot`). A closed route keeps no times.
struct RouteDetailView: View {
    @Environment(AppModel.self) private var model
    let rid: String
    /// Stop row height on the rail: 44 pt at the default text size, more with Dynamic Type.
    @ScaledMetric(relativeTo: .subheadline) private var rowH: CGFloat = 44

    var body: some View {
        if let r = model.route(rid) {
            content(r)
        } else {
            VStack(spacing: 10) {
                EmptyStateView(title: "Route not found", message: "This route is not in the current schedule.")
                Button { model.popToRoot(); model.select(.routes) } label: { Text("See all routes").frame(maxWidth: .infinity, minHeight: 44) }
                    .secondaryButtonStyle()
            }
            .padding(16)
        }
    }

    func content(_ r: Route) -> some View {
        let n = model.running(rid)
        let svc = model.staticData.service
        // scheduled but no bus reporting: "Scheduled until 4:29 AM, no live location", never "Not running" (rider safety)
        let quiet: String? = n == 0 && !model.liveOutage ? Operating.noLiveStatus(rid, buses: model.buses, service: svc, now: model.now) : nil
        // buses more than a block off this route (Kit OffRoute, owner 2026-11-06): hidden from the map, still tracked
        let awayN = model.liveOutage ? 0 : OffRoute.awayCount(model.away, rid: rid)
        let status: String = n > 0 ? LiveText.runningText(n, model.staleLevel)
            : model.liveOutage ? "Live status unavailable" : quiet ?? "Not running right now"
        let ids = RouteText.stopOrder(model.staticData.routeStops[rid])
        let list = model.staticData.routeStops[rid] ?? []
        let loop = list.count > 2 && list.first == list.last
        let nums = model.busNumbers[rid] ?? [:]
        let spots = model.liveLoaded ? RouteText.busPositions(model.staticData, buses: model.buses, rid: rid, now: model.now, numbers: nums,
                                                             transitioning: Set(model.transitioning)) : []
        // the picked bus while the map still draws it (a bus missing from one poll stays 45 s): its key and name
        let drawnPick = model.selectedBus.flatMap { s in s.rid == rid ? model.mapBuses.first { $0.rid == rid && $0.id == s.vehicleId } : nil }
        let sel: (vid: String, name: String)? = drawnPick.map { ($0.id, BusNumbers.name(number: nums[$0.id], label: $0.label)) }
        let closed = RouteText.closed(running: n, service: svc, rid: rid, now: model.now)
        let cells = model.liveLoaded && !ids.isEmpty ? stationCells(ids: ids, pick: sel) : []
        let kinds = Set(cells.compactMap { c in c.shown.flatMap { w in c.row.map { w.far ? "far" : $0.kind.rawValue } } })
        // no live bus: where the timetable puts its buses, so the stations' jumping Scheduled times make sense (Kit
        // RouteText.schedGhosts, owner 2026-12-08); never while a live bus is on the route
        let ghosts = spots.isEmpty ? RouteText.schedGhosts(cells.map(\.row), loop: loop) : []
        let schedule = RouteScheduleView(rid: rid, day: Self.localDay(model.now), t: model.now, alertIds: routeAlerts.map(\.id),
                                         version: model.staticVersion).equatable()
        return ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    if n > 0 { LiveDot(level: model.staleLevel) }
                    Text(status).font(.subheadline.weight(.semibold))
                    if !r.short.isEmpty && !r.long.isEmpty { Text("· \(r.short)").font(.subheadline).foregroundStyle(Palette.text2) }
                }
                .accessibilityElement(children: .combine)
                if awayN > 0 {
                    Text(RouteText.awayText(awayN)).font(.footnote).foregroundStyle(Palette.text2)
                }
                // the live count and bus numbers come from Passio's feed (owner 2026-11-11): one quiet line, under the
                // bus list (below) or here under the count (web route.js COUNT_NOTE)
                if n > 0 && (ids.isEmpty || spots.isEmpty) {
                    Text(BusNumbers.countNote).font(.footnote).foregroundStyle(Palette.text2)
                }
                if quiet != nil {
                    Text(RouteText.noLiveNote(away: awayN)).font(.footnote).foregroundStyle(Palette.text2)
                }
                // the service day, not the calendar date: at 12:10 AM a route running until 12:25 AM shows
                // "Friday service ... · Scheduled now", never "Today No service · Scheduled now"
                if let sh = Schedule.serviceHoursAt(svc, rid, model.now) {
                    let h = sh.hours
                    let on = Schedule.isScheduledNow(svc, rid, model.now) ?? false
                    let head = sh.yesterday ? "\(Schedule.dayName[sh.dayKey] ?? "Yesterday") service " : "Today "
                    (Text(head).bold() + Text(h.label + RouteText.exceptionNote(h)) + Text(on ? " · Scheduled now" : " · Not scheduled now"))
                        .font(.footnote).foregroundStyle(Palette.text2)
                }
                if model.hidden.contains(rid) {
                    if model.routeState.journey != nil {
                        Text("This route is not part of the current journey, so it is hidden on the map.").font(.subheadline).foregroundStyle(Palette.text2)
                    } else {
                        HStack {
                            Text("This route is hidden from the map and arrival times.").font(.subheadline)
                            Spacer()
                            Button("Show") { model.toggleRouteHidden(rid) }.secondaryButtonStyle()
                        }
                    }
                }
                // closed: the hours and buses by hour first, then the help numbers, then the stops (owner 2026-10-29)
                if closed { schedule }
                if n == 0 && model.liveLoaded && model.buses.isEmpty {
                    // this route's own alerts are under Schedule changes; the operator's number, if given, is the primary call
                    NoBusHelp(untiedOnly: true)
                }
                if ids.isEmpty {
                    EmptyStateView(title: "No stops listed", message: "The schedule has no stops for this route.")
                } else {
                    if let sel {
                        HStack(spacing: 8) {
                            // a tapped transitioning bus says so, exactly (owner 2026-11-11, Kit Seen; its times are off)
                            Text(model.transitioning.contains(sel.vid) ? Seen.transitionText : "Showing \(sel.name)'s times")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Button { model.selectedBus = nil } label: {
                                Text("Show the next bus at each stop").font(.subheadline.weight(.semibold))
                                    .multilineTextAlignment(.trailing).frame(minHeight: 44).contentShape(Rectangle())
                            }
                        }
                        .accessibilityElement(children: .contain)
                    }
                    if !spots.isEmpty {
                        // "Where the buses are": each row picks its bus (its own time at each station); again = unpick
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(spots.enumerated()), id: \.offset) { item in
                                let b = item.element, on = b.key != nil && b.key == sel?.vid
                                Button {
                                    model.selectedBus = on ? nil : b.key.map { SelectedBus(rid: rid, vehicleId: $0) }
                                } label: {
                                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                                        Image(systemName: on ? "checkmark.circle.fill" : "bus.fill").font(.caption)
                                            .foregroundStyle(on ? Palette.accent : Palette.text2).accessibilityHidden(true)
                                        Text(b.text).font(.footnote.weight(on ? .semibold : .regular))
                                            .foregroundStyle(b.stale ? Palette.warn : on ? Palette.text : Palette.text2)
                                            .multilineTextAlignment(.leading)
                                        Spacer(minLength: 0)
                                    }
                                    .frame(minHeight: 44).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(b.text). \(on ? "Showing its times" : "Show its times")")
                                .accessibilityAddTraits(on ? .isSelected : [])
                            }
                        }
                        Text(BusNumbers.countNote).font(.footnote).foregroundStyle(Palette.text2)
                    }
                    if !ghosts.isEmpty {
                        // "Scheduled bus between X and Y, not live": plain text in the bus list's place (nothing to pick)
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(ghosts, id: \.self) { i in
                                HStack(alignment: .center, spacing: 6) {
                                    ScheduledBusDot(color: Color(hex: r.color)).accessibilityHidden(true)
                                    Text(RouteText.ghostText(stopName(ids[i]), stopName(ids[(i + 1) % ids.count])))
                                        .font(.footnote).foregroundStyle(Palette.text2).multilineTextAlignment(.leading)
                                    Spacer(minLength: 0)
                                }
                                .frame(minHeight: 44)
                            }
                        }
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel(RouteText.ghostListLabel)
                    }
                    SectionTitle(text: "Stops")
                    Card { stopTimeline(ids: ids, loop: loop, spots: spots, color: Color(hex: r.color), route: r, pick: sel, cells: cells, ghosts: Set(ghosts)) }
                    if loop, let first = ids.first {
                        Label("Loop: continues to \(model.staticData.stops[first]?.name ?? first)", systemImage: "arrow.triangle.2.circlepath")
                            .font(.footnote).foregroundStyle(Palette.text2)
                    }
                    if model.liveLoaded {
                        // one sentence per mark shown: "Unmarked times are live predictions. ..." + est. / Scheduled (web stationFoot)
                        Text(RouteText.stationFoot(kinds, stale: LiveText.staleNote(model.staleLevel, "Times and bus positions may be off.")))
                            .font(.footnote).foregroundStyle(Palette.text2)
                    }
                }
                if !closed { schedule }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        // CI gallery (`-screen schedule`): the page opens at its Schedule section
        .task(id: rid) {
            guard model.config.screen == "schedule" else { return }
            try? await Task.sleep(nanoseconds: 800_000_000)
            proxy.scrollTo(RouteScheduleView.anchor, anchor: .top)
        }
        }
        // the pick lasts while the page is open and the map still draws the bus
        .onChange(of: drawnPick?.id) { _, v in if v == nil, model.selectedBus?.rid == rid { model.selectedBus = nil } }
        .onDisappear { if model.selectedBus?.rid == rid { model.selectedBus = nil } }
    }

    /// This route's alerts, also those naming it by Passio's own id (`Arrivals.alertRouteIds`, DC-009).
    var routeAlerts: [ServiceAlert] {
        model.activeAlerts.filter { Arrivals.alertRouteIds($0, routes: model.staticData.routes).contains(rid) }
    }

    /// One station's time on the route page and its words (`StationTimes.words`); nil = no time.
    struct StationCell {
        var row: StationTimes.StationTime?
        var shown: StationTimes.Shown?
    }

    /// A time at every station, in `ids` order (web route.js stationTime per station): a picked bus's own times only (its
    /// `busTimes` for one lap, then its own later live times; a picked bus missing from the feed: none); else the route's
    /// next (live, else a bus's est.), else while the route is scheduled now the timetable's (Scheduled).
    func stationCells(ids: [String], pick: (vid: String, name: String)?) -> [StationCell] {
        let S = model.staticData, now = model.now, ride = model.stationRide, stale = model.isStale
        var L = model.stationLive
        L.buses = L.buses.filter { $0.trip.routeId == rid }   // only this route's buses give its times (the same rows, less work)
        let picked = pick.flatMap { BusMenu.bus(L, key: $0.vid) }
        if pick != nil && picked == nil { return ids.map { _ in StationCell() } }
        let laps = StationTimes.laps(S, L, now: now, ride: ride)
        let own = picked.map { StationTimes.busTimes(S, L, bus: $0, now: now, ride: ride) }
        let sched = picked == nil && Schedule.isScheduledNow(S.service, rid, now) == true   // a closed route keeps no times
        let inst = sched ? StationTimes.scheduledInstances(S.timetable, rid: rid, now: now) : nil
        return ids.map { id in
            let row = StationTimes.stationTime(S, L, rid: rid, stopId: id, now: now, picked: picked, own: own, sched: sched,
                                               ride: ride, laps: laps, instances: inst)
            return StationCell(row: row, shown: row.flatMap { StationTimes.words($0, now: now, stale: stale) })
        }
    }

    /// The words of one station row (web route.js): under its time the kind and, on a line with several buses, which bus
    /// comes next ("est. · Bus 2"; a picked bus: the note names it; a Scheduled time: no bus), and its VoiceOver
    /// sentence: the name, its time in words (`RouteText.stationSay`), the bus heading here.
    func rowWords(_ cell: StationCell, name: String, here: [RouteText.BusSpot], pick: (vid: String, name: String)?) -> (sub: String, say: String) {
        let row = cell.row, tw = cell.shown
        var num = ""
        if pick == nil, tw != nil, let row, row.kind != .sched { num = BusNumbers.arrivalName(row.arrival, numbers: model.busNumbers) }
        let sub = [tw?.tag ?? "", num].filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")
        let who: String = pick?.name ?? (num.isEmpty ? "next bus" : num)
        let heading = tw?.far == true && (row?.away ?? 0) <= 0   // "a bus is heading here, not live" says it already
        var say = name + ", " + RouteText.stationSay(who, row, tw, pick: pick?.name ?? "")
        if !here.isEmpty && !heading { say += ", a bus is heading here" }
        if let old = here.first(where: { $0.stale }) { say += ", seen " + TimeFmt.ago(old.seen, from: model.now) }
        return (sub, say)
    }

    /// A stop's name, else its id.
    func stopName(_ id: String) -> String { model.staticData.stops[id]?.name ?? id }

    /// `pick`: the picked bus (key + name); each station then shows only its own time. `cells`: `stationCells`. `ghosts`:
    /// rows with the timetable's bus after them (`RouteText.schedGhosts`): a dashed clock marker on the rail.
    func stopTimeline(ids: [String], loop: Bool, spots: [RouteText.BusSpot], color: Color, route: Route,
                      pick: (vid: String, name: String)? = nil, cells: [StationCell] = [], ghosts: Set<Int> = []) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(ids.enumerated()), id: \.offset) { item in
                let i = item.offset, id = item.element
                let cell = i < cells.count ? cells[i] : StationCell()
                let tw = cell.shown
                let here = spots.filter { $0.next == i }
                let onRail = spots.filter { ($0.prev ?? $0.next) == i }   // a marker lives in the row it is leaving
                let last = i == ids.count - 1
                let name = model.staticData.stops[id]?.name ?? id
                let w = rowWords(cell, name: name, here: here, pick: pick)   // "est. · Bus 2" under the time, the VoiceOver sentence
                HStack(spacing: 10) {
                    ZStack(alignment: .top) {
                        VStack(spacing: 0) {
                            Rectangle().fill(i == 0 && !loop ? .clear : color).frame(width: 5)
                            Rectangle().fill(last && !loop ? .clear : color).frame(width: 5)
                        }
                        Circle().fill(Palette.card).overlay(Circle().stroke(color, lineWidth: 2.5)).frame(width: 11, height: 11)
                            .offset(y: rowH / 2 - 5.5)
                        if !(last && !loop) {
                            Image(systemName: "chevron.down").font(.system(size: 8, weight: .heavy)).foregroundStyle(Color.textOn(hex: route.color))
                                .offset(y: rowH - 6)
                        }
                        ForEach(Array(onRail.enumerated()), id: \.offset) { b in
                            BusRailMarker(route: route, label: b.element.label).fixedSize()
                                .opacity(b.element.stale ? 0.55 : 1)
                                .offset(y: b.element.prev == nil ? 2 : rowH / 2 + CGFloat(b.element.frac) * rowH - 12)
                        }
                        if ghosts.contains(i) {
                            // between this station and the next (on a loop's last row: on its way back to the first)
                            ScheduledRailMarker(color: color).fixedSize().offset(y: (last ? rowH * 0.75 : rowH) - 11)
                        }
                    }
                    .frame(width: 40, height: rowH)
                    .zIndex(1)
                    .accessibilityHidden(true)
                    Button { model.push(.stop(id)) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(name).font(.subheadline).foregroundStyle(Palette.text).lineLimit(2)
                                ForEach(Array(here.enumerated()), id: \.offset) { b in
                                    Text("\(b.element.name) heading here\(b.element.stale ? " · seen \(TimeFmt.ago(b.element.seen, from: model.now))" : "")")
                                        .font(.caption2.weight(.bold)).foregroundStyle(Color.textOn(hex: route.color))
                                        .padding(.horizontal, 6).padding(.vertical, 1)
                                        .background(color.opacity(b.element.stale ? 0.55 : 1), in: Capsule())
                                }
                            }
                            Spacer()
                            if let tw {
                                VStack(alignment: .trailing, spacing: 0) {
                                    // past 10 min an estimate is words ("3 stops away"), not a time: the detail size
                                    Text(tw.text).font(tw.far ? .footnote : .subheadline.weight(.semibold)).monospacedDigit()
                                        .foregroundStyle(tw.now ? Palette.live : Palette.text)
                                    if !w.sub.isEmpty { Text(w.sub).font(.footnote).foregroundStyle(Palette.text2) }   // "est. · Bus 2" under the time
                                }
                                .multilineTextAlignment(.trailing)
                            }
                        }
                        .frame(minHeight: rowH)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(w.say)
                    .accessibilityAddTraits(.isButton)
                }
            }
        }
    }

    /// Local (America/Chicago) date of `t`, e.g. "2026-10-9": the schedule section only changes with it.
    static func localDay(_ t: Double) -> String {
        let p = Schedule.localParts(t)
        return "\(p.y)-\(p.m)-\(p.d)"
    }
}

/// "Schedule" (owner 2026-12-08: "the bus schedules especially 53st are laid out in a confusing way. They are also not
/// following the posted proper schedule on the UChicago bus schedule."; web route.js renderService): read like the
/// University's posted schedule. This route's alerts and calendar changes first (they change everything below), then one
/// card (`ScheduleCardSection`: the week's hours, day tabs, how often with the time range first, the last bus, Show all
/// times, the disclaimer) and the bars for the same day, then "No schedule changes in the next 30 days." and where it all
/// comes from (`RouteText.sourceFoot`). The calendar maths depends only on the route, the local date and the route's
/// alerts, so the view is equatable on those and is not rebuilt on every live poll or clock tick (the card ticks itself).
struct RouteScheduleView: View, Equatable {
    @Environment(AppModel.self) private var model
    let rid: String
    let day: String
    /// A time on `day` (used for the 30-day window).
    let t: Double
    /// This route's active service alerts (shown under "Schedule changes").
    let alertIds: [String]
    /// `AppModel.staticVersion`: a newer schedule downloaded while this page is open redraws it.
    var version = 0
    /// The section title's scroll id (`-screen schedule` opens the page there).
    static let anchor = "route-schedule"

    nonisolated static func == (a: RouteScheduleView, b: RouteScheduleView) -> Bool {
        a.rid == b.rid && a.day == b.day && a.alertIds == b.alertIds && a.version == b.version
    }

    // its own leading stack: wrapped by .equatable() the children would otherwise sit in an implicit centered one (the
    // "SCHEDULE" title and "No schedule changes ..." were centered in the CI gallery)
    var body: some View {
        let svc = model.staticData.service
        if Schedule.routeService(svc, rid) != nil || model.alerts.contains(where: { alertIds.contains($0.id) }) {
            VStack(alignment: .leading, spacing: 10) { service(svc) }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder func service(_ svc: ServiceData) -> some View {
        let alerts = model.alerts.filter { alertIds.contains($0.id) }
        let has = Schedule.routeService(svc, rid) != nil
        if has || !alerts.isEmpty {
            SectionTitle(text: "Schedule").id(Self.anchor)
            let changes = Schedule.upcomingChanges(svc, rid, t)
            if !changes.isEmpty || !alerts.isEmpty {
                Text("Schedule changes").font(.subheadline.weight(.semibold)).padding(.top, 4).accessibilityAddTraits(.isHeader)
                Card {
                    ForEach(alerts) { a in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("Service alert").font(.caption.weight(.bold)).foregroundStyle(Palette.warn)
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(Palette.warnBg, in: RoundedRectangle(cornerRadius: Radius.tag, style: .continuous))
                                .fixedSize()
                            Text(a.header.isEmpty ? (a.description.isEmpty ? "Service alert" : a.description) : a.header).font(.subheadline)
                        }
                        .frame(minHeight: 36, alignment: .leading)
                    }
                    ForEach(changes, id: \.date) { c in
                        HStack { Text(c.label).font(.subheadline.weight(.semibold)); Spacer(); Text(c.text).font(.subheadline) }
                            .frame(minHeight: 36)
                            .accessibilityElement(children: .combine)
                    }
                }
            }
            if has {
                ScheduleCardSection(svc: svc, rid: rid, stops: model.staticData.stops).id(rid)   // a new route page starts collapsed
                if changes.isEmpty && alerts.isEmpty {   // next to a detour alert it would read as all clear
                    Text("No schedule changes in the next 30 days.").font(.footnote).foregroundStyle(Palette.text2)
                }
                ScheduleSourceFoot(foot: RouteText.sourceFoot(svc, posted: Schedule.postedOf(svc, rid)))
            }
        }
    }
}

/// The Schedule card (Kit `RouteText.scheduleCard`, web route.js renderPlan) and the bars for its day: the week's hours
/// ("Mon-Fri 7:00 AM to 6:00 PM", "Sat-Sun No service"), day tabs only for days with service (a segmented Picker; today's
/// selected), "How often, today" with one row per range, the time range first, "Last bus 6:00 PM from Harper Court (NE
/// Corner)", "Show all times" (a DisclosureGroup, collapsed on every visit, never saved; not offered where the University
/// posts no set times) with the times table, the disclaimer; then "Scheduled buses by hour" for the same day. The clock
/// ticks every minute so "Now" and "Next" stay current.
struct ScheduleCardSection: View {
    let svc: ServiceData
    let rid: String
    let stops: [String: Stop]
    @State private var tabId: String?
    @State private var open = false

    var body: some View {
        TimelineView(.everyMinute) { ctx in
            let now = ctx.date.timeIntervalSince1970
            if let card = RouteText.scheduleCard(svc, rid: rid, now: now, tabId: tabId, stops: stops) {
                VStack(alignment: .leading, spacing: 10) {
                    if !card.week.isEmpty || card.plan != nil {
                        Card { cardBody(card, now: now) }
                    }
                    if !card.bars.isEmpty { BusesByHourChart(when: card.barsWhen, list: card.bars) }
                }
            }
        }
    }

    @ViewBuilder func cardBody(_ card: RouteText.ScheduleCard, now: Double) -> some View {
        ForEach(Array(card.week.enumerated()), id: \.offset) { item in
            if item.offset > 0 { Divider() }
            HStack(alignment: .firstTextBaseline) {
                Text(item.element.days).font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                Text(item.element.label).font(.subheadline).foregroundStyle(Palette.text2).multilineTextAlignment(.trailing)
            }
            .frame(minHeight: 36)
            .accessibilityElement(children: .combine)
        }
        if let p = card.plan, let v = card.view {
            if !card.week.isEmpty { Divider() }
            if v.tabs.count > 1 {
                Picker("Timetable day", selection: Binding(get: { v.tab.id }, set: { tabId = $0 })) {
                    ForEach(v.tabs, id: \.id) { tab in Text(tab.label).tag(tab.id) }
                }
                .pickerStyle(.segmented)
                .padding(.vertical, 8)
            }
            Text(p.title).font(.footnote.weight(.semibold)).foregroundStyle(Palette.text2)
                .padding(.top, v.tabs.count > 1 ? 2 : 10).accessibilityAddTraits(.isHeader)
            if !p.dayNote.isEmpty {
                Text(p.dayNote).font(.footnote.weight(.semibold)).foregroundStyle(Palette.text).padding(.top, 4)
            }
            ForEach(Array(p.lines.enumerated()), id: \.offset) { item in
                if item.offset > 0 { Divider() }
                HeadwayRow(line: item.element)
            }
            if !p.last.isEmpty {
                Divider()
                Text(p.last).font(.subheadline).foregroundStyle(Palette.text).frame(minHeight: 36, alignment: .leading)
            }
            if p.showTimes {
                Divider()
                DisclosureGroup(isExpanded: $open) {
                    TimesTableView(table: RouteText.timesTable(p.timesTab, deps: p.deps, posted: p.posted, now: now, h24: TimeFmt.uses24Hour()),
                                   stop: p.stop)
                } label: {
                    Text(open ? "Hide times" : "Show all times").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.accent)
                        .frame(minHeight: 44, alignment: .leading)
                }
                .tint(Palette.accent)
            }
            Divider()
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "info.circle").font(.footnote).foregroundStyle(Palette.text2).accessibilityHidden(true)
                Text(p.disclaimer).font(.footnote).foregroundStyle(Palette.text2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 8)
        }
    }
}

/// One "How often" row (web route.js .r-frow): the time range first on the leading side ("7:00 to 8:00 AM", tabular
/// figures), how often trailing in semibold ("Every 30 min"); at accessibility text sizes how often moves under the time.
/// VoiceOver reads one sentence ("Every 30 minutes, 7:00 to 8:00 AM").
struct HeadwayRow: View {
    let line: Schedule.HeadwayLine
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let quiet = line.text == "No service"   // the words say it; no color of its own
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        layout {
            Text(line.when).font(.subheadline).monospacedDigit().foregroundStyle(Palette.text)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            Text(line.text).font(.subheadline.weight(quiet ? .regular : .semibold))
                .foregroundStyle(quiet ? Palette.text2 : Palette.text)
                .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
        }
        .frame(minHeight: 36)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(line.say)
    }
}

/// "Scheduled buses by hour, <day>" (web route.js renderBuses): a bar per hour with its count above it (0 muted), the
/// hours under every third bar, then one line per group of hours for VoiceOver and for reading. The bars are decorative.
struct BusesByHourChart: View {
    let when: String
    let list: [Schedule.HourCount]
    /// The count above each bar of "Scheduled buses by hour" (web route.css .r-barn): the caption size, growing with Dynamic
    /// Type up to 16 pt; on a dense day (more than 14 hours) up to 11 pt; shrunk to fit a bar on the smallest iPhone.
    @ScaledMetric(relativeTo: .caption) private var countSize: CGFloat = 12

    var body: some View {
        let maxN = max(1, list.map(\.buses).max() ?? 1)
        let first = list[0].hour
        let span = (list[list.count - 1].hour - first + 24) % 24 + 1
        let by = Dictionary(list.map { ($0.hour, $0.buses) }, uniquingKeysWith: { a, _ in a })
        let bars = (0..<span).map { i -> (hour: Int, buses: Int) in let h = (first + i) % 24; return (h, by[h] ?? 0) }
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Scheduled buses by hour, \(when)")
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .bottom, spacing: 3) {
                        ForEach(bars, id: \.hour) { x in
                            VStack(spacing: 2) {
                                // the number of buses above EVERY bar, 0 included in a muted color (owner 2026-11-30: "should show
                                // the amount (integer) above each bar")
                                Text("\(x.buses)").font(.system(size: min(countSize, bars.count > 14 ? 11 : 16), weight: x.buses > 0 ? .semibold : .regular))
                                    .monospacedDigit().foregroundStyle(x.buses > 0 ? Palette.text : Palette.text2)   // 0 muted, as the web
                                    .lineLimit(1).minimumScaleFactor(0.5)
                                RoundedRectangle(cornerRadius: 2).fill(Palette.accent.opacity(x.buses > 0 ? 0.8 : 0.2))
                                    .frame(height: max(2, CGFloat(x.buses) / CGFloat(maxN) * 60))
                                Text(x.hour % 3 == 0 ? Schedule.hourLabel(x.hour).replacingOccurrences(of: " ", with: "") : " ")
                                    .font(.system(size: 8)).foregroundStyle(Palette.text2).lineLimit(1).fixedSize()
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(RouteText.hoursLines(list), id: \.self) { Text($0).font(.caption).foregroundStyle(Palette.text2) }
                    }
                }
                .padding(.vertical, 8)
            }
        }
    }
}

/// The Schedule section's last line (Kit `RouteText.sourceFoot`): where the hours and how often come from. "posted
/// schedule" links to the University's page, and only to it (the Kit checks the address), in the accent color and bold
/// so it does not rest on color alone; VoiceOver offers it as a link.
struct ScheduleSourceFoot: View {
    let foot: RouteText.SourceFoot

    var body: some View {
        Text(attributed).font(.caption).foregroundStyle(Palette.text2).tint(Palette.accent)
            .fixedSize(horizontal: false, vertical: true)
    }

    var attributed: AttributedString {
        var a = AttributedString(foot.text)
        if let url = foot.url, !foot.linkText.isEmpty, let r = a.range(of: foot.linkText) {
            a[r].link = url
            a[r].inlinePresentationIntent = .stronglyEmphasized
        }
        return a
    }
}

/// The expanded times table (web route.js timesTable): one row per hour, the hour then its departures as minutes
/// (":00  :30"); today's current hour on the tint background with "Now" under it, the next bus in bold with "Next"
/// (words, not color alone). One VoiceOver element per row ("10 AM, now. 10:00 AM, 10:15 AM, next, 10:30 AM"). A window
/// the University posts no set times for is one row of its own ("4:00 to 9:00 PM" "Every 15 to 30 min, no set times";
/// Kit `Schedule.timesRows`), never Passio's minutes.
struct TimesTableView: View {
    let table: (line: String, rows: [RouteText.TimesRow])
    let stop: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !table.line.isEmpty {
                Text(table.line).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.text).padding(.bottom, 6)
            }
            ForEach(table.rows, id: \.id) { row in
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
                layout {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(row.hour).font(.subheadline.weight(row.untimed == nil ? .semibold : .regular)).monospacedDigit()
                            .foregroundStyle(Palette.text).fixedSize(horizontal: false, vertical: true)
                        if row.now { Text("Now").font(.caption.weight(.semibold)).foregroundStyle(Palette.accent) }
                    }
                    .frame(minWidth: typeSize.isAccessibilitySize || row.untimed != nil ? nil : 56, alignment: .leading)
                    if let untimed = row.untimed {
                        Text(untimed).font(.subheadline).foregroundStyle(Palette.text2).fixedSize(horizontal: false, vertical: true)
                    } else {
                        minutes(row).font(.subheadline).monospacedDigit().foregroundStyle(Palette.text2)
                    }
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                }
                .padding(.vertical, 6)
                .padding(.horizontal, row.now ? 6 : 0)
                .background(row.now ? Palette.accentBg : Color.clear, in: RoundedRectangle(cornerRadius: Radius.tag, style: .continuous))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(row.say)
            }
        }
        .padding(.top, 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(stop.isEmpty ? "Scheduled times by hour" : "Scheduled times at \(stop), by hour")
    }

    /// ":00  :15  :30 Next  :45" as one wrapping Text; the next bus bold in the accent with the word "Next".
    func minutes(_ row: RouteText.TimesRow) -> Text {
        var out = Text("")
        for (i, m) in row.minutes.enumerated() {
            if i > 0 { out = out + Text("   ") }
            if i == row.next {
                out = out + Text(m).bold().foregroundStyle(Palette.accent) + Text(" Next").font(.caption.weight(.semibold)).foregroundStyle(Palette.accent)
            } else {
                out = out + Text(m)
            }
        }
        return out
    }
}

/// Where the timetable puts a bus on the rail (Kit `RouteText.schedGhosts`, web route.css .r-bus.is-sched): a dashed
/// outline in the route's color with a small clock, never a filled bus (no live bus is there). Decorative: the list above
/// the stops says it.
struct ScheduledRailMarker: View {
    let color: Color
    var body: some View {
        Image(systemName: "clock").font(.system(size: 10, weight: .semibold)).foregroundStyle(Palette.text2)
            .frame(minWidth: 20, minHeight: 20).padding(.horizontal, 2)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.tag, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.tag, style: .continuous)
                .strokeBorder(color, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])))
    }
}

/// The leading mark of a "Scheduled bus between X and Y, not live" row (web .r-dot.is-sched): a dashed outline square in
/// the route's color, where a live bus row has a filled bus.
struct ScheduledBusDot: View {
    let color: Color
    @ScaledMetric(relativeTo: .footnote) private var size: CGFloat = 10
    var body: some View {
        RoundedRectangle(cornerRadius: 2, style: .continuous)
            .strokeBorder(color, style: StrokeStyle(lineWidth: 1.5, dash: [2, 1.5]))
            .frame(width: size, height: size)
    }
}
