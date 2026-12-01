import SwiftUI
import StraightBussingKit

/// My Routes tab (ui/views/myroutes.js): custom route sets (tap = show on the map / stop showing; swipe left or
/// long-press = Details / Edit / Delete, a full swipe never runs an action, Delete asks first), favorite stations
/// with their next bus (Edit = reorder / remove), Service alerts and About (Settings is the gear in the search
/// bar, which is on screen too: one entry per intent).
struct MyRoutesView: View {
    @Environment(AppModel.self) private var model
    @State private var favEdit = false

    var body: some View {
        let s = model.routeState
        let favs = s.favStops.filter { model.staticData.stops[$0] != nil }
        List {
            Section {
                if s.customRoutes.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Save the routes you ride").font(.headline)
                        Text("Group routes into a named set, like your commute, and show just those on the map with one tap.")
                            .font(.subheadline).foregroundStyle(Palette.text2)
                        Button { model.push(.editCustom(nil)) } label: {
                            Label("New custom route", systemImage: "plus").frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .primaryButtonStyle()
                    }
                    .padding(.vertical, 6)
                }
                ForEach(s.customRoutes) { c in
                    CustomRouteRow(c: c, active: s.activeCustom == c.id)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            // Trailing edge: first button sits at the edge -> reads Details | Edit | Delete.
                            Button { model.requestDelete(c, from: "list") } label: { Text("Delete") }
                                .tint(Palette.dangerFill)
                            Button { model.push(.editCustom(c.id)) } label: { Text("Edit") }
                                .tint(Palette.accentFill)
                            Button { model.push(.customRoute(c.id)) } label: { Text("Details") }
                                .tint(Palette.neutralFill)
                        }
                        .contextMenu {
                            Button { model.push(.customRoute(c.id)) } label: { Label("Details", systemImage: "info.circle") }
                            Button { model.push(.editCustom(c.id)) } label: { Label("Edit", systemImage: "pencil") }
                            Button(role: .destructive) { model.requestDelete(c, from: "list") } label: { Label("Delete", systemImage: "trash") }
                        }
                }
            } header: {
                HStack {
                    Text("Custom routes").foregroundStyle(Palette.text2)
                    Spacer()
                    if !s.customRoutes.isEmpty {
                        Button { model.push(.editCustom(nil)) } label: {
                            Label("New", systemImage: "plus").frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .font(.subheadline).textCase(nil)
                        .accessibilityLabel("New custom route")
                    }
                }
            } footer: {
                if !s.customRoutes.isEmpty {
                    Text("Tap a custom route to show it on the map. Swipe left or touch and hold for details, edit or delete.")
                        .foregroundStyle(Palette.text2)
                }
            }
            .listRowBackground(Palette.card)

            Section {
                if favs.isEmpty {
                    HStack(spacing: 10) {
                        FavoriteStar(filled: false, font: .title2).accessibilityHidden(true)
                        Text("Open a station on the map and tap Favorite. It will show up here with its next bus.")
                            .font(.subheadline).foregroundStyle(Palette.text2)
                    }
                    .padding(.vertical, 4)
                }
                ForEach(favs, id: \.self) { id in FavoriteRow(id: id, editing: favEdit) }
                    .onMove { from, to in model.moveFavorites(from: from, to: to) }
                    .onDelete { idx in for i in idx { model.removeFavorite(favs[i]) } }
                    .deleteDisabled(!favEdit)
                    .moveDisabled(!favEdit)
            } header: {
                HStack {
                    Text("Favorite stations").foregroundStyle(Palette.text2)
                    Spacer()
                    if !favs.isEmpty {
                        Button { favEdit.toggle() } label: {
                            Text(favEdit ? "Done" : "Edit").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                        }
                        .font(.subheadline).textCase(nil)
                        .accessibilityLabel(favEdit ? "Done editing favorites" : "Edit favorites")
                    }
                }
            }
            .listRowBackground(Palette.card)

            Section {
                let n = model.activeAlerts.count
                Button { model.push(.alerts) } label: {
                    HStack {
                        Label {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Service alerts").foregroundStyle(Palette.text)
                                Text(n > 0 ? "\(n) active alert\(n == 1 ? "" : "s")" : model.alertsUnknown ? LiveText.alertsUnknownShort : "None right now")
                                    .font(.caption).foregroundStyle(Palette.text2)
                            }
                        } icon: { Image(systemName: "exclamationmark.triangle") }
                        Spacer()
                        if n > 0 {
                            Text("\(n)").font(.caption.weight(.bold)).foregroundStyle(.white)
                                .padding(.horizontal, 7).padding(.vertical, 2).background(Palette.dangerFill, in: Capsule())
                                .accessibilityHidden(true)
                        }
                    }
                }
                .accessibilityLabel("Service alerts, \(n > 0 ? "\(n) active" : "none right now")")
                Button { model.push(.about) } label: {
                    Label {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("About this app").foregroundStyle(Palette.text)
                            Text("Unofficial. Privacy, theme, official contact").font(.caption).foregroundStyle(Palette.text2)
                        }
                    } icon: { Image(systemName: "info.circle") }
                }
            }
            .listRowBackground(Palette.card)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .environment(\.editMode, .constant(favEdit ? .active : .inactive))
        .accessibilityIdentifier("myRoutesList")
    }
}

/// A favorite station with its next visible bus (myroutes.js favRow).
struct FavoriteRow: View {
    @Environment(AppModel.self) private var model
    let id: String
    let editing: Bool
    var body: some View {
        let name = model.staticData.stops[id]?.name ?? id
        // the next time at the station (2026-11-20, web myroutes.js): live, else the est. of a bus of a visible route (filler never)
        let a = model.liveLoaded ? model.nearbyRows(at: id).first : nil
        let num = a.map { BusNumbers.arrivalName($0.arrival, numbers: model.busNumbers) } ?? ""   // "Bus 2" on a line with several buses (owner 2026-11-06)
        let sub = a.map { RowText.subText(long: model.longName($0.rid), tag: StationTimes.kindTag($0, now: model.now), num: num) }
            ?? (model.liveOutage ? "Live times unavailable" : model.liveLoaded ? "No upcoming buses on your visible routes" : "Waiting for live data")
        let m = a.map { max(0, TimeFmt.minsUntil($0.t, from: model.now)) } ?? 0
        Button { if !editing { model.push(.stop(id)) } } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).foregroundStyle(Palette.text).lineLimit(1)
                    HStack(spacing: 4) {
                        if let a { RouteChip(route: model.route(a.rid), rid: a.rid, size: 11) }
                        Text(sub).font(.caption).foregroundStyle(Palette.text2).lineLimit(1)
                    }
                }
                Spacer()
                if let a, !editing { StationEtaText(row: a, now: model.now, stale: model.isStale) }
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name + (a.map { ", next bus \(model.longName($0.rid))\(num.isEmpty ? "" : ", " + num + ",") \($0.kind == .est ? StationTimes.when($0, now: model.now) : "in \(m) min")" } ?? ", " + sub))
        .accessibilityAddTraits(.isButton)
    }
}

/// Fixed-height row with a check circle (aria-pressed in the web); tap toggles showing it on the map.
struct CustomRouteRow: View {
    @Environment(AppModel.self) private var model
    let c: CustomRoute
    let active: Bool

    var body: some View {
        let rids = c.rids.filter { model.route($0) != nil }
        Button { model.toggleCustom(c) } label: {
            HStack(spacing: 12) {
                Image(systemName: active ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(active ? Palette.accent : Palette.text2)
                VStack(alignment: .leading, spacing: 4) {
                    Text(c.name).font(.body.weight(.semibold)).foregroundStyle(Palette.text).lineLimit(1)
                    HStack(spacing: 4) {
                        if rids.isEmpty { Text("No routes").font(.caption).foregroundStyle(Palette.text2) }
                        ForEach(rids.prefix(6), id: \.self) { RouteChip(route: model.route($0), rid: $0, size: 11) }
                        if rids.count > 6 { Text("+\(rids.count - 6)").font(.caption).foregroundStyle(Palette.text2) }
                    }
                }
                Spacer()
            }
            .frame(height: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(c.name), \(rids.count) route\(rids.count == 1 ? "" : "s"). Show on the map")
        .accessibilityValue(active ? "Shown on the map" : "Not shown")
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier("custom.\(c.id)")
    }
}

/// Details of a custom route (myroutes.js renderCustom): showing or not, Show on map / Stop showing, Edit /
/// Delete, its routes with live status, the next bus at the stop nearest you, and Highlight toggles.
struct CustomRouteDetailView: View {
    @Environment(AppModel.self) private var model
    let id: String

    var body: some View {
        let s = model.routeState
        if let c = s.customRoutes.first(where: { $0.id == id }) {
            let on = s.activeCustom == id
            let rids = c.rids.filter { model.route($0) != nil }
            List {
                Section {
                    Label(on ? "Showing on the map \u{00B7} \(rids.count) route\(rids.count == 1 ? "" : "s")" : "Not showing on the map \u{00B7} \(rids.count) route\(rids.count == 1 ? "" : "s")",
                          systemImage: on ? "checkmark.circle.fill" : "circle")
                        .font(.subheadline.weight(.semibold))
                    Button {
                        if on { model.apply(Custom.clearCustom(s)) } else { model.apply(Custom.applyCustom(s, id)); model.fitRoutes(c.rids) }
                    } label: { Text(on ? "Stop showing" : "Show on map").frame(maxWidth: .infinity, minHeight: 44) }
                        .primaryButtonStyle()
                    if on && !Custom.matchesCurrent(s, c) {
                        Text("You changed the visible routes since applying it.").font(.caption).foregroundStyle(Palette.text2)
                    }
                    HStack {
                        Button { model.push(.editCustom(id)) } label: { Label("Edit", systemImage: "pencil").frame(maxWidth: .infinity, minHeight: 44) }
                            .secondaryButtonStyle()
                        // red text on the gray bordered fill: the system destructive red is 3:1 there
                        Button { model.requestDelete(c, from: "detail") } label: {
                            Label("Delete", systemImage: "trash").frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .secondaryButtonStyle(destructive: true)
                    }
                }
                .listRowBackground(Palette.card)
                Section {
                    if rids.isEmpty {
                        Text("None of these routes are in the current schedule. Edit to choose others.").font(.subheadline).foregroundStyle(Palette.text2)
                    }
                    ForEach(rids, id: \.self) { rid in CustomRouteLine(customId: id, rid: rid, highlighted: c.highlight.contains(rid)) }
                } header: {
                    Text("Routes").foregroundStyle(Palette.text2)
                } footer: {
                    if rids.count > 1 {
                        Text(on ? "Highlight dims the other routes in this set on the map." : "Highlights apply while this custom route is showing.")
                            .foregroundStyle(Palette.text2)
                    }
                }
                .listRowBackground(Palette.card)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
        } else {
            VStack(spacing: 10) {
                EmptyStateView(title: "Custom route not found", message: "It may have been deleted.")
                Button { model.popToRoot() } label: { Text("Back to My Routes").frame(maxWidth: .infinity, minHeight: 44) }.secondaryButtonStyle()
            }
            .padding(16)
        }
    }
}

/// A route in a custom route: live status (or when it runs again today, `Schedule.restingText`) + "Hidden on map"
/// when hidden, the next bus at your nearest stop (never for a hidden route), and a Highlight toggle. Every saved
/// route stays listed (owner 2026-10-17; web myroutes.js savedRouteStatus).
struct CustomRouteLine: View {
    @Environment(AppModel.self) private var model
    let customId: String
    let rid: String
    let highlighted: Bool

    /// Next time of the route at its stop nearest you (within 1.5 km): live, else est. (`est`; web myroutes.js, 2026-11-20;
    /// none past 10 min), or nil without location; `num` names its bus as on the map badge on a line with several buses
    /// ("Bus 2", else "").
    var nearestNext: (t: Double, stop: String, num: String, est: Bool)? {
        guard let u = model.user, model.liveLoaded else { return nil }
        var best: (sid: String, d: Double)? = nil
        for sid in Set(model.staticData.routeStops[rid] ?? []) {
            guard let s = model.staticData.stops[sid] else { continue }
            let d = Geo.hav(u, s.coord)
            if best == nil || d < best!.d { best = (sid, d) }
        }
        guard let b = best, b.d <= 1500, let a = model.routeRow(at: b.sid, routeId: rid) else { return nil }
        return (a.t, model.staticData.stops[b.sid]?.name ?? b.sid, BusNumbers.arrivalName(a.arrival, numbers: model.busNumbers), a.kind == .est)
    }

    var body: some View {
        let n = model.running(rid)
        let hidden = model.hidden.contains(rid)
        let run = n > 0 ? LiveText.runningText(n, model.staleLevel) : model.liveOutage ? "Live status unavailable"
            : Operating.noLiveStatus(rid, buses: model.buses, service: model.staticData.service, now: model.now)
                ?? Schedule.restingText(model.staticData.service, rid, model.now)
        let off = hidden ? (model.routeState.journey != nil ? " \u{00B7} Not on this trip" : " \u{00B7} Hidden on map") : ""
        // "· Bus 2 in 4 min at X"; an estimate "· ~5 min est. at X" (at least 1 min, never "Now")
        let next = hidden ? "" : nearestNext.map { nx in
            " \u{00B7} \(nx.num.isEmpty ? "" : nx.num + " in ")\(model.isStale || nx.est ? "~" : "")\(max(nx.est ? 1 : 0, TimeFmt.minsUntil(nx.t, from: model.now))) min\(nx.est ? " " + StationTimes.Words.est : "") at \(nx.stop)"
        } ?? ""
        HStack(spacing: 10) {
            Button { model.push(.route(rid)) } label: {
                HStack(spacing: 10) {
                    RouteChip(route: model.route(rid), rid: rid)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(model.longName(rid)).foregroundStyle(Palette.text)
                        HStack(spacing: 4) {
                            if n > 0 { LiveDot(level: model.staleLevel) }
                            Text(run + off + next).font(.caption).foregroundStyle(Palette.text2).lineLimit(2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button { model.apply(Custom.toggleHighlight(model.routeState, customId, rid)) } label: {
                Label("Highlight", systemImage: highlighted ? "checkmark.circle.fill" : "circle")
                    .font(.caption.weight(.semibold))
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Highlight \(model.longName(rid))")
            .accessibilityValue(highlighted ? "On" : "Off")
            .accessibilityAddTraits(highlighted ? .isSelected : [])
        }
        .frame(minHeight: 48)
    }
}

/// Create / edit a custom route (myroutes.js renderEditor): name ("My route N" by default) and routes grouped
/// Running now / Scheduled, no live location / Not running; "Choose at least one route." next to the list.
struct CustomRouteEditor: View {
    @Environment(AppModel.self) private var model
    let id: String?
    @State private var name = ""
    @State private var picked: Set<String> = []
    @State private var loaded = false
    @State private var error = ""

    var body: some View {
        let all = model.staticData.routeIds
        let running = all.filter { model.running($0) > 0 }
        let sched = model.liveOutage ? [] : all.filter { !running.contains($0) && Operating.scheduledNoLive($0, buses: model.buses, service: model.staticData.service, now: model.now) }
        let idle = all.filter { !running.contains($0) && !sched.contains($0) }
        List {
            Section {
                TextField("My route", text: $name).textInputAutocapitalization(.words).accessibilityIdentifier("customName")
            } header: {
                Text("Name").foregroundStyle(Palette.text2)
            }
            .listRowBackground(Palette.card)
            if !error.isEmpty {
                Section { Label(error, systemImage: "exclamationmark.circle").foregroundStyle(Palette.danger).font(.subheadline) }
                    .listRowBackground(Palette.card)
            }
            group("Running now", running)
            group("Scheduled, no live location", sched)
            group(model.liveOutage ? "Live status unknown" : "Not running", idle)
            Section {
                HStack {
                    Button("Cancel") { model.back() }.secondaryButtonStyle()
                    Spacer()
                    Button("Save") { save() }.primaryButtonStyle().font(.headline).accessibilityIdentifier("customSave")
                }
                if let id, let c = model.routeState.customRoutes.first(where: { $0.id == id }) {
                    Button { model.requestDelete(c, from: "edit") } label: {
                        Label("Delete custom route", systemImage: "trash").frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .tint(Palette.danger)
                }
            }
            .listRowBackground(Palette.card)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let id, let c = model.routeState.customRoutes.first(where: { $0.id == id }) {
                name = c.name
                picked = Set(c.rids)
            } else {
                name = Custom.defaultName(model.routeState)   // never suggest a name already taken
            }
        }
    }

    @ViewBuilder func group(_ title: String, _ rids: [String]) -> some View {
        if !rids.isEmpty {
            Section {
                ForEach(rids, id: \.self) { rid in
                    Button {
                        if picked.contains(rid) { picked.remove(rid) } else { picked.insert(rid) }
                        error = ""
                    } label: {
                        HStack {
                            RouteChip(route: model.route(rid), rid: rid)
                            Text(model.longName(rid)).foregroundStyle(Palette.text)
                            Spacer()
                            Image(systemName: picked.contains(rid) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(picked.contains(rid) ? Palette.accent : Palette.text2)
                        }
                        .frame(minHeight: 44)
                    }
                    .accessibilityValue(picked.contains(rid) ? "Selected" : "Not selected")
                    .accessibilityAddTraits(picked.contains(rid) ? .isSelected : [])
                }
            } header: {
                Text(title).foregroundStyle(Palette.text2)
            }
            .listRowBackground(Palette.card)
        }
    }

    func save() {
        let order = model.staticData.routeIds.filter { picked.contains($0) }
        guard !order.isEmpty else { error = "Choose at least one route."; return }
        if let id, model.routeState.customRoutes.contains(where: { $0.id == id }) {
            model.saveCustomRoute(id: id, name: name, rids: order)
        } else {
            model.createCustomRoute(name: name, rids: order)
        }
    }
}
