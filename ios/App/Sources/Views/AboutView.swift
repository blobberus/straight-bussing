import SwiftUI
import StraightBussingKit

/// About (ui/views/about.js): unofficial notice, official phone/link, privacy with the privacy policy and support
/// links (App Review 5.1.1 wants the policy reachable in the app), how times work, credits (no copyright sign,
/// like the web's map credit), version + schedule data date.
struct AboutView: View {
    @Environment(AppModel.self) private var model

    var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
        return "\(v) (\(b))"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Straight Bussing is an unofficial student project.").font(.headline)
                        Text("It is not affiliated with or endorsed by the University or by Passio. Arrival times are predictions and can be wrong.")
                            .font(.subheadline).foregroundStyle(Palette.text2)
                        Text("For safety rides or anything urgent, use the official service:").font(.subheadline).foregroundStyle(Palette.text2)
                        OfficialContact()
                    }
                    .padding(.vertical, 10)
                }
                .accessibilityIdentifier("aboutUnofficial")
                SectionTitle(text: "Appearance")
                ThemePicker()
                SectionTitle(text: "Privacy")
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        bullet("No account, no ads, no tracking. Your location, if you allow it, is used on this iPhone; your live location is never stored or sent anywhere. The one exception: when you ask for directions, the rounded start of a walking leg can be your location (see Walking directions).")
                        bullet("Place search: station names and places within a 30-minute walk of campus stops are searched on this iPhone, including spelling fixes. Only when that finds fewer than 5 matches, or when you tap \u{201C}Search for \u{2026} instead\u{201D}, is text sent to photon.komoot.io (OpenStreetMap geocoder): the text you typed, or its spelling fix when results are shown for the fix, and nothing else.")
                        bullet("Network requests: the public shuttle feeds (passio3.com), Apple Maps for the map and for walking directions, photon.komoot.io for address search (above), and blobberus.github.io for schedule updates (below).")
                        bullet("Schedule updates: at most once a day the app asks blobberus.github.io (the site of the web version) whether newer schedule files exist, and downloads them if so. These are plain requests for public files: no location, search text or ID is sent. Until a new schedule is checked and complete, the one built into the app is used.")
                        bullet("Walking directions: only the start and end of each walking leg (your location, when a trip starts there), rounded to about 10 m, are sent to Apple Maps to follow sidewalks. Nothing else about you or your trip is sent. If that fails, a straight-line estimate is used and labeled \u{201C}estimate\u{201D}.")
                        bullet("Beta feedback: only when you tap \u{201C}Give feedback\u{201D} in Settings or \u{201C}Send feedback\u{201D} behind the feedback button on the map does the Google Forms page open in Safari. Nothing is added to its link, and what you type there is sent only when you press Submit.")
                        bullet("Settings (theme, hidden routes, custom routes, favorites) and whether you already gave feedback (which removes the feedback button) are saved on this iPhone only.")
                    }
                    .padding(.vertical, 10)
                }
                Card {
                    VStack(spacing: 0) {
                        linkRow("Privacy policy", "hand.raised", SiteLinks.privacy, id: "aboutPrivacyPolicy")
                        Divider()
                        linkRow("Contact support", "questionmark.bubble", SiteLinks.supportContact, id: "aboutSupport")
                    }
                }
                SectionTitle(text: "How times work")
                Text("Arrival times come from the live shuttle feed. Ride, wait and total times in Directions are estimates from schedules and live predictions, and each one says where it came from. If the feed is late or down, the app tells you. Scheduled hours and how often each line runs follow the University's posted shuttle schedule; scheduled times come from Passio's timetable within those hours, and buses often don't keep to them.")
                    .font(.subheadline).foregroundStyle(Palette.text2)
                SectionTitle(text: "Credits")
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        bullet("Live and schedule data: public Passio GTFS and GTFS-Realtime feeds.")
                        bullet("Campus places list: OpenStreetMap contributors (ODbL).")
                        bullet("Map on the web version: OpenFreeMap, OpenMapTiles and OpenStreetMap.")
                        bullet("Map in this app: Apple Maps (MapKit).")
                        bullet("Place search: Photon by komoot. Walking routes: Apple Maps.")
                    }
                    .padding(.vertical, 10)
                }
                Text("Version \(version)\(scheduleDate.map { " · Schedule data from \($0)" } ?? "")")
                    .font(.footnote).foregroundStyle(Palette.text2)
                Text("Unofficial. Not affiliated with the University. Official service: 773.702.8181.")
                    .font(.footnote).foregroundStyle(Palette.text2)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Palette.sheet)
    }

    var scheduleDate: String? {
        guard let g = model.staticData.generated else { return nil }
        let f = ISO8601DateFormatter()
        guard let d = f.date(from: g) else { return nil }
        return d.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, timeZone: Schedule.chicago))
    }

    func bullet(_ s: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\u{2022}").foregroundStyle(Palette.text2).accessibilityHidden(true)
            Text(s).font(.subheadline)
        }
    }

    /// A row that opens a page of the project site in Safari.
    func linkRow(_ title: String, _ icon: String, _ url: URL, id: String) -> some View {
        Link(destination: url) {
            HStack(spacing: 10) {
                Image(systemName: icon).frame(width: 24).foregroundStyle(Palette.accent).accessibilityHidden(true)
                Text(title).foregroundStyle(Palette.accent)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right").font(.caption.weight(.semibold)).foregroundStyle(Palette.text3)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .accessibilityHint("Opens in Safari")
        .accessibilityIdentifier(id)
    }
}
