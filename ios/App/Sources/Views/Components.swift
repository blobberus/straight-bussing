import MapKit
import SwiftUI
import StraightBussingKit

extension LatLon {
    var cl: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lon) }
}

/// Route badge (ui/components.js routeChip): short name on the route color; state never by color alone. Scales
/// with Dynamic Type (up to 1.8x); a route color under 3:1 against the card (yellow in light mode, dark blue in
/// dark mode) gets a thin ring so the chip keeps its edge (docs/DESIGN.md section 1).
struct RouteChip: View {
    let route: Route?
    var rid: String = ""
    var size: CGFloat = 13
    @ScaledMetric(relativeTo: .footnote) private var scale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let text = route?.chipText ?? rid
        let shape = RoundedRectangle(cornerRadius: Radius.tag, style: .continuous)
        let faint = Color.contrast(hex: route?.color, against: scheme == .dark ? 0x2C2C2E : 0xFCFCFD) < 3
        Text(text.isEmpty ? "Bus" : text)
            .font(.system(size: size * min(scale, 1.8), weight: .heavy, design: .rounded))
            .lineLimit(1)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .frame(minWidth: 24)
            .foregroundStyle(Color.textOn(hex: route?.color))
            .background(Color(hex: route?.color), in: shape)
            .overlay { if faint { shape.strokeBorder(Palette.text2.opacity(0.6), lineWidth: 1) } }
            .accessibilityLabel("Route \(route?.displayName ?? rid)")
    }
}

/// The favorite star in the sheet (owner 2026-11-05: yellow, not the old brown; web .v-favic / .mr-fav): filled =
/// a favorite, in `favMark` with the thin `favEdge` outline (light surfaces need it); not filled = the outline alone in
/// `favEdge`. The shape carries the state, never the color alone.
struct FavoriteStar: View {
    var filled = true
    var font: Font = .body

    var body: some View {
        if filled {
            Image(systemName: "star.fill").font(font).foregroundStyle(Palette.favMark)
                .overlay(Image(systemName: "star").font(font).foregroundStyle(Palette.favEdge))
        } else {
            Image(systemName: "star").font(font).foregroundStyle(Palette.favEdge)
        }
    }
}

/// The favorite badge on the map (web map/favorites.js .sb-fav): a yellow disc with a dark star, a thin dark edge in
/// light mode so it keeps its outline on the light land.
struct FavoriteBadge: View {
    var size: CGFloat = 18

    var body: some View {
        ZStack {
            Circle().fill(Palette.favMark)
            Image(systemName: "star.fill").font(.system(size: size * 0.56, weight: .bold)).foregroundStyle(Palette.favInk)
        }
        .frame(width: size, height: size)
        .overlay(Circle().strokeBorder(Palette.favEdge, lineWidth: 1))
    }
}

/// Small "est." / source tag (ui/components.js estTag).
struct EstTag: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 5).padding(.vertical, 1)
            .foregroundStyle(Palette.text2)
            .overlay(RoundedRectangle(cornerRadius: Radius.tag, style: .continuous).stroke(Palette.text2.opacity(0.5), lineWidth: 0.5))
            .fixedSize()
    }
}

/// ETA numeral: "Now" or "N min" (the web's etaBlock); "~" while live data is delayed.
struct EtaText: View {
    let t: Double
    let now: Double
    var stale = false
    var body: some View {
        let m = TimeFmt.minsUntil(t, from: now)
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            if m < 1 {
                Text((stale ? "~" : "") + "Now").font(.title3.weight(.bold)).foregroundStyle(stale ? Palette.text2 : Palette.live)
            } else {
                Text((stale ? "~" : "") + "\(m)").font(.title3.weight(.bold)).monospacedDigit()
                Text("min").font(.caption).foregroundStyle(Palette.text2)
            }
        }
        // the ETA is the key fact of a row: never truncated or squeezed at large text sizes
        .fixedSize()
        .layoutPriority(1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel((m < 1 ? "Arriving now" : "\(m) minutes") + (stale ? ", estimate" : ""))
    }
}

/// The time of a station row (web ui/components.js stationEta, 2026-11-20): live = `EtaText`; an estimate "~5 min" (at
/// least 1, never "Now"); past 10 min its words ("3 stops away") in the detail size; Scheduled the clock time ("6:01 PM").
/// Not live times use the secondary color and their row says the kind in words (`StationTimes.kindTag`), never color alone.
struct StationEtaText: View {
    let row: StationTimes.StationTime
    let now: Double
    var stale = false
    var body: some View {
        if row.kind == .live {
            EtaText(t: row.t, now: now, stale: stale)
        } else if let w = StationTimes.words(row, now: now, stale: stale) {
            Group {
                if w.far {
                    Text(w.text).font(.footnote)
                } else if row.kind == .sched {
                    Text(w.text).font(.title3.weight(.bold)).monospacedDigit()
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(w.text.hasSuffix(" min") ? String(w.text.dropLast(4)) : w.text).font(.title3.weight(.bold)).monospacedDigit()
                        Text("min").font(.caption)
                    }
                }
            }
            .foregroundStyle(Palette.text2)
            .fixedSize()
            .layoutPriority(1)
            .accessibilityHidden(true)   // the row's one sentence says it (StationTimes.when)
        }
    }
}

/// Live state dot: green live, orange delayed, hollow when only the last known prediction is left. The words
/// next to it ("Live", "Live, delayed", "Last known") carry the state; the dot is decorative.
struct LiveDot: View {
    var level: StaleLevel = .fresh
    var body: some View {
        Group {
            switch level {
            case .fresh: Circle().fill(Palette.liveMark)
            case .late: Circle().fill(Palette.warn)
            default: Circle().strokeBorder(Palette.text2, lineWidth: 1.5)
            }
        }
        .frame(width: 7, height: 7)
        .accessibilityHidden(true)
    }
}

/// One arrival row (ui/components.js arrivalRow): route chip, route name, live label (+ bus or walking guidance),
/// ETA. `sub` replaces "Bus N" with walking guidance ("Leave in 3 min, est."); `miss` = cannot walk there in
/// time (said in words, the ETA is struck through, never color alone). VoiceOver reads one sentence.
/// Which bus (owner 2026-11-06): on a line with two or more buses the map badge's number, "Live · Bus 2" (with guidance
/// "Live · Bus 2, leave in 3 min, est."), spoken "Route R1, Red Line, Bus 2, arrives in 4 minutes, live"; one bus on
/// the line: as before (Kit `BusNumbers.arrivalName` / `rowExtra`).
/// Station times (owner 2026-11-20, web arrivalRow): a row of kind est or Scheduled shows its kind in place of the Live
/// label ("est. · Bus 2", "Not live", "Scheduled") and its time through `StationEtaText`; VoiceOver "arrives in about 5
/// minutes, estimated" / "3 stops away, not live" / "scheduled 6:01 PM, not live" (`StationTimes.when`), never "live".
struct ArrivalRow: View {
    @Environment(AppModel.self) private var model
    let row: StationTimes.StationTime
    var sub: String? = nil
    var miss = false
    var aria: String? = nil
    init(row: StationTimes.StationTime, sub: String? = nil, miss: Bool = false, aria: String? = nil) {
        self.row = row; self.sub = sub; self.miss = miss; self.aria = aria
    }
    init(a: Arrival, sub: String? = nil, miss: Bool = false, aria: String? = nil) {
        self.init(row: StationTimes.StationTime(a), sub: sub, miss: miss, aria: aria)
    }
    var body: some View {
        let a = row.arrival, live = row.kind == .live
        let r = model.route(a.rid)
        let lbl = LiveText.liveLabel(model.staleLevel)
        let when = StationTimes.when(row, now: model.now)
        let num = row.kind == .sched ? "" : BusNumbers.arrivalName(a, numbers: model.busNumbers)   // "Bus 2" on a line with several buses, else ""
        let extra = BusNumbers.rowExtra(number: num, sub: sub, label: a.bus)
        HStack(spacing: 10) {
            RouteChip(route: r, rid: a.rid)
            VStack(alignment: .leading, spacing: 1) {
                Text(model.longName(a.rid)).font(.subheadline.weight(.medium)).foregroundStyle(Palette.text).lineLimit(2)
                HStack(spacing: 4) {
                    if live {
                        LiveDot(level: model.staleLevel)
                        Text(lbl.text + extra).font(.caption).foregroundStyle(miss ? Color.primary : Palette.text2).lineLimit(2)
                    } else {
                        // est. / Not live / Scheduled in the Live label's place: the kind in words, never color alone
                        EstTag(text: StationTimes.kindTag(row, now: model.now))
                        if !extra.isEmpty { Text(extra).font(.caption).foregroundStyle(miss ? Color.primary : Palette.text2).lineLimit(2) }
                    }
                }
            }
            Spacer()
            StationEtaText(row: row, now: model.now, stale: model.isStale)
                .strikethrough(miss)
                .opacity(miss ? 0.55 : 1)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Route \(model.shortName(a.rid)), \(model.longName(a.rid)), \(num.isEmpty ? "" : num + ", ")\(when)\(live ? ", " + lbl.spoken : "")\(aria.map { ", " + $0 } ?? "")")
    }
}

/// An arrival row that opens its route (web arrivalRow with action route:open).
struct ArrivalButton: View {
    @Environment(AppModel.self) private var model
    let row: StationTimes.StationTime
    var sub: String? = nil
    var miss = false
    var aria: String? = nil
    init(row: StationTimes.StationTime, sub: String? = nil, miss: Bool = false, aria: String? = nil) {
        self.row = row; self.sub = sub; self.miss = miss; self.aria = aria
    }
    init(a: Arrival, sub: String? = nil, miss: Bool = false, aria: String? = nil) {
        self.init(row: StationTimes.StationTime(a), sub: sub, miss: miss, aria: aria)
    }
    var body: some View {
        Button { model.push(.route(row.rid)) } label: { ArrivalRow(row: row, sub: sub, miss: miss, aria: aria) }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the route")
    }
}

/// A line at a stop that runs or is scheduled now but has no time there (web stop.js noTimeRow): its chip, name and why
/// ("Running, no time here yet", "Scheduled now, no live location"); opens the line.
struct NoTimeRow: View {
    @Environment(AppModel.self) private var model
    let rid: String
    let status: String
    var body: some View {
        Button { model.push(.route(rid)) } label: {
            HStack(spacing: 10) {
                RouteChip(route: model.route(rid), rid: rid)
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.longName(rid)).font(.subheadline.weight(.medium)).foregroundStyle(Palette.text).lineLimit(2)
                    Text(status).font(.caption).foregroundStyle(Palette.text2).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Route \(model.shortName(rid)), \(model.longName(rid)), \(status.lowercased())")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Opens the route")
    }
}

/// Grouped card container like the web's .v-card.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }
}

/// Loading placeholder shaped like the arrival rows it stands in for (route chip, two lines, ETA), on the same
/// rhythm (docs/DESIGN.md "States"). Static: no shimmer, so nothing moves under Reduce Motion. VoiceOver reads
/// one "Loading live data" element per block.
struct SkeletonRows: View {
    var count = 3
    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { i in
                if i > 0 { Divider() }
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: Radius.tag, style: .continuous).frame(width: 34, height: 20)
                    VStack(alignment: .leading, spacing: 7) {
                        Capsule().frame(width: 150, height: 11)
                        Capsule().frame(width: 96, height: 9)
                    }
                    Spacer(minLength: 0)
                    Capsule().frame(width: 36, height: 18)
                }
                .foregroundStyle(Palette.text3.opacity(0.28))
                .frame(minHeight: 52)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading live data")
    }
}

/// A List / Form section header in the token secondary color (the system header gray is 3.3:1 on the light sheet).
struct ListHeader: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).foregroundStyle(Palette.text2) }
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text).font(.footnote.weight(.semibold)).foregroundStyle(Palette.text2).textCase(.uppercase)
            .padding(.top, 10).padding(.leading, 4)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Empty / error state that never dead-ends: always offers the official contact.
struct EmptyStateView: View {
    let title: String
    let message: String
    var showOfficial = false
    /// No bus is reporting (feed down, silent scheduled service, nothing running): the operator's own alerts in
    /// full come next, before our official contact (web operatorAlertsHTML).
    var operatorAlerts = false
    var body: some View {
        VStack(spacing: 6) {
            Text(title).font(.headline)
            Text(message).font(.subheadline).foregroundStyle(Palette.text2).multilineTextAlignment(.center)
            if operatorAlerts && showOfficial {
                NoBusHelp().padding(.top, 4)   // the operator's number, if its alert gives one, is the primary call
            } else if operatorAlerts {
                OperatorAlerts().padding(.top, 4)
            } else if showOfficial {
                OfficialContact().padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
    }
}

/// Pages on the project site (GitHub Pages): the privacy policy (App Review 5.1.1 asks for an in-app link) and
/// the support page.
enum SiteLinks {
    static let privacy = URL(string: "https://blobberus.github.io/straight-bussing/privacy.html")!
    static let support = URL(string: "https://blobberus.github.io/straight-bussing/support.html")!
    /// Beta feedback form (owner 2026-10-13, Google Forms): opened in Safari from Settings > Feedback; nothing is
    /// sent by the app, only the rider's own Submit there.
    static let feedback = URL(string: "https://forms.gle/zK4hi2UfYsrXURR97")!
    /// The bus menu's "Report and feedback" form (owner 2026-11-20: "eventually link to a google form ... for now gray
    /// this button out"; web ui/feedback.js BUS_REPORT_URL). nil = the button is grayed out with "Coming soon". To turn it
    /// on (docs/BUS-REPORT.md): the form's long address ending in /viewform (not a forms.gle short link) and its five
    /// prefill entry ids below; the privacy page, About and the App Privacy answers say what it sends first.
    static let busReport: String? = nil
    /// The form's prefill ids ("entry.123456789") for the only five details it may carry (Kit `BusMenu.reportFields`).
    static let busReportEntries: [String: String] = ["line": "", "bus": "", "stop": "", "time": "", "version": ""]
}

/// Official service contact (shown in About and empty/error states). Where no bus reports and the operator's live
/// alert gives a number (`operatorPhone`, from `NoBusHelp`), that number is the one primary call, labeled for its
/// purpose, and 773.702.8181 becomes the secondary "Safety or urgent" call. Otherwise 773.702.8181 is primary.
struct OfficialContact: View {
    var operatorPhone: LiveText.PhoneLink? = nil
    /// 773.702.8181 as a tel: URL (the same form `LiveText.phoneLinks` makes, so alert cards can skip it).
    static let telURL = "tel:+17737028181"

    var body: some View {
        VStack(spacing: 6) {
            if let p = operatorPhone, let url = URL(string: p.url) {
                Link(destination: url) { OperatorCallLabel(number: p.shown) }
                    .primaryButtonStyle()
                    .accessibilityLabel("Call bus route help, \(p.shown)")
                    .accessibilityHint("The number in the shuttle operator's alert")
                    .accessibilityIdentifier("callOperator")
                Link(destination: URL(string: Self.telURL)!) {
                    Label("Safety or urgent: \(LiveText.phone)", systemImage: "phone")
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .secondaryButtonStyle()
                .accessibilityLabel("Safety or urgent: call \(LiveText.phone)")
                .accessibilityIdentifier("callOfficial")
            } else {
                Link(destination: URL(string: Self.telURL)!) {
                    Label("Call \(LiveText.phone)", systemImage: "phone.fill").frame(maxWidth: .infinity, minHeight: 44)
                }
                .primaryButtonStyle()
                .accessibilityIdentifier("callOfficial")
            }
            Link("Official transportation page", destination: URL(string: "https://safety-security.uchicago.edu/Transportation")!)
                .font(.subheadline)
                .frame(minHeight: 44)
        }
    }
}

/// "Call bus route help: 773-655-9934" on one line, or the purpose over the number when it does not fit (large
/// text, narrow phones): a primary button never wraps mid-label.
struct OperatorCallLabel: View {
    let number: String
    var body: some View {
        ViewThatFits(in: .horizontal) {
            Label("Call bus route help: \(number)", systemImage: "phone.fill")
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .frame(maxWidth: .infinity, minHeight: 44)
            HStack(spacing: 8) {
                Image(systemName: "phone.fill")
                VStack(spacing: 1) {
                    Text("Call bus route help")
                    Text(number).font(.subheadline).monospacedDigit()
                }
                .multilineTextAlignment(.center)
            }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 44)
        }
    }
}

extension View {
    /// Large tap target (44 pt).
    func tapTarget() -> some View { frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }
}
