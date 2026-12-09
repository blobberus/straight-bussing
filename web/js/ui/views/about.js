/**
 * @module ui/views/about
 * About: unofficial notice, official phone/link, privacy statements (what leaves the device:
 * typed place text -> photon.komoot.io; rounded walking-leg endpoints -> routing.openstreetmap.de /
 * valhalla1.openstreetmap.de; the beta feedback form on Google Forms, only when tapped; once a receiver is set,
 * the anonymous usage statistics, data/usage.js), theme control
 * (ui/theme.js mount), data credits and version.
 */
import { registerView } from "../router.js";
import * as theme from "../theme.js";
import { esc } from "../../core/esc.js";
import { shortDate } from "../../core/time.js";
import { usageConfigured } from "../../data/usage.js";

/** About > Privacy, once usage statistics are set up (data/usage.js; owner 2026-10-27). */
export const ABOUT_USAGE = "Usage statistics (website only): when each visit starts is counted with a random number made in this browser, so that repeat visits count once; unless you turn it off in Settings, also how long the visit lasts; only if you turn it on, the name of the stop nearest you. Your identity is never collected: no name, account, email, IP address, device details or location coordinates. The rows go to a Google Sheet through Google Apps Script (script.google.com).";

/** App version shown in About. */
export const APP_VERSION = "2.0.0";

const THEMES = [["auto", "Auto"], ["light", "Light"], ["dark", "Dark"]];
let offStore = null;

/**
 * Render the about view (static except for the schedule date patched in by mount).
 * @returns {string}
 */
export function renderAbout() {
  return `<div class="v-about">
<section class="v-card v-unofficial" aria-label="Unofficial app">
  <p class="v-prim">Straight Bussing is an unofficial student project.</p>
  <p class="v-sec">It is not affiliated with or endorsed by the University or by Passio. Arrival times are predictions and can be wrong.</p>
  <p class="v-sec">For safety rides or anything urgent, use the official service:</p>
  <div class="v-actions"><a class="v-btn v-btn--primary" href="tel:7737028181">Call 773.702.8181</a><a class="v-btn v-btn--secondary" href="https://safety-security.uchicago.edu/Transportation" target="_blank" rel="noopener">Official transportation page</a></div>
</section>
<h3 class="v-h">Appearance</h3>
<div class="v-theme" data-region="theme"></div>
<h3 class="v-h">Privacy</h3>
<ul class="v-plain">
  <li>No account, no ads${usageConfigured() ? "" : ", no tracking"}. Your location, if you allow it, is used on this device; your live location is never stored or sent anywhere. The one exception: when you ask for directions, the rounded start of a walking leg can be your location (see Walking directions).</li>
  <li>Place search: station names and places within a 30-minute walk of campus stops are searched on your device, including spelling fixes. Only when that finds fewer than 5 matches, or when you tap “Search for … instead”, is text sent to <b>photon.komoot.io</b> (OpenStreetMap geocoder): the text you typed, or its spelling fix when results are shown for the fix, and nothing else.</li>
  <li>Network requests: the public shuttle feeds (<b>passio3.com</b>), map tiles for the area on screen (<b>tiles.openfreemap.org</b>) and the map code (<b>unpkg.com</b>), photon.komoot.io for address search (above), the walking routers and the feedback form (below). The app and its schedule files come from <b>blobberus.github.io</b> (GitHub Pages).</li>
  <li>Walking directions: only the start and end of each walking leg (your location, when a trip starts there), rounded to about 10 m, are sent to <b>routing.openstreetmap.de</b> (or <b>valhalla1.openstreetmap.de</b> if that is down) to follow sidewalks. Nothing else about you or your trip is sent. If both fail, a straight-line estimate is used and labeled “estimate”.</li>
  <li>Beta feedback: only when you tap “Send feedback” behind the feedback button on the map or “Give feedback” in Settings does a <b>Google Forms</b> page open in a new tab. Nothing is added to its link, and what you type there is sent only when you press Submit.</li>
${usageConfigured() ? `  <li>${esc(ABOUT_USAGE)}</li>
` : ""}  <li>Settings (theme, hidden routes, custom routes, favorites, bus alert choices) and whether you already gave feedback (which removes the feedback button) are saved in this browser only.</li>
</ul>
<p class="v-sec"><a href="privacy.html" target="_blank" rel="noopener">Privacy policy</a> · <a href="support.html?contact=1&amp;app=web&amp;v=${esc(encodeURIComponent(APP_VERSION))}" target="_blank" rel="noopener">Contact support</a></p>
<h3 class="v-h">How times work</h3>
<p class="v-sec">Arrival times come from the live shuttle feed. Ride, wait and total times in Directions are estimates from schedules and live predictions, and each one says where it came from. If the feed is late or down, the app tells you. Scheduled hours and how often each line runs follow the University's posted shuttle schedule; scheduled times come from Passio's timetable within those hours, and buses often don't keep to them.</p>
<h3 class="v-h">Credits</h3>
<ul class="v-plain v-sec">
  <li>Live and schedule data: public Passio GTFS and GTFS-Realtime feeds.</li>
  <li>Map data and the campus places list: <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noopener">OpenStreetMap</a> contributors (ODbL).</li>
  <li>Map tiles: <a href="https://openfreemap.org" target="_blank" rel="noopener">OpenFreeMap</a>, using <a href="https://openmaptiles.org/" target="_blank" rel="noopener">OpenMapTiles</a>. Rendering: Leaflet and MapLibre GL. Icons: Lucide.</li>
  <li>Place search: Photon by komoot. Walking routes: FOSSGIS OSRM and Valhalla.</li>
</ul>
<p class="v-foot" data-region="about-data">Version ${esc(APP_VERSION)}</p>
<p class="v-foot">Unofficial. Not affiliated with the University. Official service: <a href="tel:7737028181">773.702.8181</a>.</p>
</div>`;
}

function fallbackTheme(el, ctx) {
  const draw = () => {
    const cur = ctx?.store?.get?.().theme || "auto";
    el.innerHTML = `<div class="v-seg" role="radiogroup" aria-label="Theme">${THEMES.map(([v, l]) => `<button type="button" role="radio" class="v-segbtn${cur === v ? " is-on" : ""}" aria-checked="${cur === v}" data-theme-val="${v}">${l}</button>`).join("")}</div>`;
  };
  draw();
  el.addEventListener("click", (e) => {
    const b = e.target.closest?.("[data-theme-val]");
    if (b) ctx?.store?.set?.({ theme: b.dataset.themeVal });
  });
  offStore = ctx?.store?.subscribe?.((s, ch) => { if (ch.has("theme")) draw(); }) || null;
}

/**
 * Mount the theme control and the schedule date.
 * @param {Element} root
 * @param {object} ctx
 */
export function mountAbout(root, ctx) {
  const el = root.querySelector('[data-region="theme"]');
  if (el && !el.childElementCount) {
    let done = false;
    try {
      if (typeof theme.mount === "function") { theme.mount(el); done = true; }
      else if (typeof ctx?.theme?.mount === "function") { ctx.theme.mount(el); done = true; }
    } catch (e) { done = false; }
    if (!done || !el.childElementCount) fallbackTheme(el, ctx);
  }
  const dataEl = root.querySelector('[data-region="about-data"]');
  if (dataEl && typeof fetch === "function") {
    fetch("data/meta.json").then((r) => (r.ok ? r.json() : null)).then((j) => {
      const t = j?.generated_utc ? Date.parse(j.generated_utc) / 1000 : NaN;
      if (t > 0 && dataEl.isConnected) dataEl.textContent = `Version ${APP_VERSION} · Schedule data from ${shortDate(t, true)}`;
    }).catch(() => {});
  }
}

registerView("about", {
  title: () => "About",
  parent: "myroutes",
  detent: "full",
  tab: "myroutes",
  render: () => renderAbout(),
  mount: (root, ctx) => mountAbout(root, ctx),
  unmount: () => { offStore?.(); offStore = null; },
});
