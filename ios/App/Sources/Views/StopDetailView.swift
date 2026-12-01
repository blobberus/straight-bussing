import SwiftUI
import StraightBussingKit

/// Stop detail (ui/views/stop.js): address, "Routes at this stop" (visible routes, each opens its route),
/// Directions to here / From here, live arrivals (route chip, name, Live / Live, delayed / Last known, ETA; each
/// opens its route), hidden routes counted with Show, and the freshness line. Favorite is the star in the header.
/// Station times (owner 2026-11-20, web stop.js stopRows; `AppModel.stopRows`): live Passio times (never its filler), an
/// estimate for each bus of a visible route with no live time here ("~5 min", "est. · Bus 2"; past 10 min "3 stops away",
/// "Not live", one per route), and for a visible route scheduled now that no bus gives a time here the timetable's next
/// time ("6:01 PM", "Scheduled"). Only Scheduled times: a note says no bus confirms them (call 773.702.8181). A line under
/// the list explains each mark shown.
/// One row per line (owner 2026-11-30: "Stations and clicking on them should show the next arrival time and which bus on
/// the line"; Kit `StationTimes.stopRows`): every visible line serving the stop that runs or is scheduled now always gets a
/// row with its next time and its bus ("Live · Bus 2", "est. · Bus 2", "Not live · Bus 2"; one bus on the line: its fleet
/// label); later buses fill the list by time; a line that runs or is scheduled but has no time here says why ("Running, no
/// time here yet", "Scheduled now, no live location"), never a blank. A closed line is not listed.
struct StopDetailView: View {
    @Environment(AppModel.self) private var model
    let stopId: String
    static let maxArrivals = 10
    /// Only Scheduled times at a stop: no bus confirms them (web stop.js SCHED_ONLY_NOTE; rider safety).
    static let schedOnlyNote = "No bus is sending a live time here, so we can't confirm the scheduled times. Call \(LiveText.phone) before you rely on them."

    var body: some View {
        if let stop = model.staticData.stops[stopId] {
            content(stop)
        } else {
            VStack(spacing: 10) {
                EmptyStateView(title: "Stop not found", message: "This stop is not in the current schedule.")
                Button { model.popToRoot(); model.select(.current) } label: { Text("Back to Current trip").frame(maxWidth: .infinity, minHeight: 44) }
                    .secondaryButtonStyle()
            }
            .padding(16)
        }
    }

    func content(_ stop: Stop) -> some View {
        let hidden = Set(model.hidden)
        var all: [String] = []
        for r in model.staticData.stopRoutes[stopId] ?? [] where !all.contains(r) { all.append(r) }
        let shown = all.filter { !hidden.contains($0) }, hid = all.filter { hidden.contains($0) }
        let rows = model.liveLoaded ? model.stopRows(at: stopId, max: Self.maxArrivals) : []
        let times = rows.compactMap(\.time)
        let timed = times.filter { $0.kind != .sched }, sched = times.contains { $0.kind == .sched }
        let running = !model.buses.isEmpty
        // one sentence per mark shown (web stop.js: an est. row of any kind brings the est. sentence)
        let notes = [times.contains { $0.kind == .est } ? StationTimes.Notes.est : "",
                     sched ? StationTimes.Notes.sched : ""].filter { !$0.isEmpty }.joined(separator: " ")
        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Label(model.staticData.addresses[stopId]?.address ?? "Address not available", systemImage: "mappin.and.ellipse")
                    .font(.subheadline).foregroundStyle(Palette.text2)
                Text("Routes at this stop").font(.footnote.weight(.semibold)).foregroundStyle(Palette.text2).accessibilityAddTraits(.isHeader)
                if shown.isEmpty {
                    Text(all.isEmpty ? "No routes listed for this stop." : "None of your visible routes stop here.").font(.subheadline).foregroundStyle(Palette.text2)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        // 10 pt around each chip is its hit area (44 pt tall, at least 44 wide), with an even gap between chips
                        HStack(spacing: 0) {
                            ForEach(shown, id: \.self) { rid in
                                Button { model.push(.route(rid)) } label: {
                                    RouteChip(route: model.route(rid), rid: rid)
                                        .padding(.horizontal, 10).padding(.vertical, 12).contentShape(Rectangle())
                                }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Route \(model.longName(rid))")
                            }
                        }
                    }
                }
                ViewThatFits(in: .horizontal) {
                    HStack { directionButtons(stop) }
                    VStack { directionButtons(stop) }
                }
                SectionTitle(text: "Arrivals")
                if !model.liveLoaded {
                    Card { SkeletonRows(count: 3) }
                } else if !model.liveOutage && (!timed.isEmpty || sched || (!rows.isEmpty && running)) {
                    // rows when a line has a time, a Scheduled time, or a bus runs (owner 2026-11-30: every line its next
                    // time and bus, never a blank); else (nothing reports) the messages below
                    arrivalCard(rows, schedOnly: timed.isEmpty && sched, notes: notes)
                    if timed.isEmpty && !running { NoBusHelp() }
                } else {
                    emptyArrivals(shown: shown)
                    // the feed is down: the times it still has (the timetable's, marked Scheduled), with the note
                    if model.liveOutage && !times.isEmpty { arrivalCard(rows, schedOnly: timed.isEmpty && sched, notes: notes) }
                }
                if !hid.isEmpty {
                    let n = "+\(hid.count) hidden route\(hid.count > 1 ? "s" : "") also stop\(hid.count > 1 ? "" : "s") here"
                    if model.routeState.journey != nil {
                        Text("\(n) (hidden during your trip).").font(.subheadline).foregroundStyle(Palette.text2)
                    } else {
                        HStack {
                            Text("\(n).").font(.subheadline).foregroundStyle(Palette.text2)
                            Spacer()
                            Button("Show") { model.unhideRoutes(at: stopId) }.secondaryButtonStyle()
                                .accessibilityLabel("Show the hidden routes that stop here")
                        }
                    }
                }
                Text(LiveText.updatedText(lastOk: model.lastOk, failed: model.liveFailed, level: model.staleLevel, now: model.now))
                    .font(.caption.weight(model.staleLevel == .err ? .semibold : .regular))
                    .foregroundStyle(model.staleLevel == .err ? Palette.warn : Palette.text2)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
    }

    /// The arrivals card (each row opens its route; a line with no time here says why), then the Scheduled-only note when
    /// no time is live or est., then the line explaining each mark shown.
    @ViewBuilder func arrivalCard(_ rows: [StationTimes.StopRow], schedOnly: Bool, notes: String) -> some View {
        Card {
            ForEach(Array(rows.enumerated()), id: \.offset) { item in
                if item.offset > 0 { Divider() }
                switch item.element {
                case .time(let r): ArrivalButton(row: r)
                case .noTime(let rid, let status): NoTimeRow(rid: rid, status: status)
                }
            }
        }
        if schedOnly {
            Text(Self.schedOnlyNote).font(.subheadline).foregroundStyle(Palette.text2)
                .accessibilityIdentifier("schedOnlyNote")
        }
        if !notes.isEmpty { Text(notes).font(.footnote).foregroundStyle(Palette.text2) }
    }

    /// "Directions" (to this stop; the primary action) and "From here". Labels never wrap: ViewThatFits stacks them.
    @ViewBuilder func directionButtons(_ stop: Stop) -> some View {
        Button { model.directionsTo(stopId: stopId) } label: {
            Label("Directions", systemImage: "arrow.triangle.turn.up.right.circle.fill").lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .primaryButtonStyle()
        .accessibilityLabel("Directions to \(stop.name)")
        .accessibilityIdentifier("stopDirections")
        Button { model.directionsFrom(stopId: stopId) } label: {
            Label("From here", systemImage: "arrow.up.circle").lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .secondaryButtonStyle()
        .accessibilityLabel("Directions from \(stop.name)")
    }

    /// Why there is no time (stop.js): feed outage, silent scheduled service at this stop, nothing predicted.
    @ViewBuilder func emptyArrivals(shown: [String]) -> some View {
        let running = !model.buses.isEmpty
        let silent = !running && model.silentService
        let here = silent ? model.silentText(among: Set(shown)) : nil
        if model.liveOutage {
            EmptyStateView(title: "Live times unavailable", message: "Can't reach the shuttle feed, so we can't tell when the next bus comes.",
                           showOfficial: true, operatorAlerts: true)
        } else if let here {
            EmptyStateView(title: "No live times right now", message: here, showOfficial: true, operatorAlerts: true)
        } else {
            EmptyStateView(title: "No upcoming arrivals",
                           message: running ? "Nothing is predicted at this stop right now." : silent ? "No visible route at this stop is scheduled right now." : "No shuttles are running right now.",
                           showOfficial: !running, operatorAlerts: !running)
        }
    }
}
