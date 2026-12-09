#!/usr/bin/env python3
"""Is data/posted_schedule.json still what the University posts? (owner 2026-12-08: the app follows "the posted proper
schedule on the UChicago bus schedule"; tools/posted_schedule.py applies the file, so it must not drift from the page.)

Reads the page in posted_schedule.json "source", turns it into plain text, and checks:
1. every route's "check" phrases are still on it word for word (the route's listing, e.g. "53rd Street Express (YELLOW)
   Mon-Fri, 7am-6pm, ...", and its final-departure sentence): a missing phrase = that route's posted schedule changed;
2. the UGo listings (shuttle name, color, days) still number "page_routes": one more = a new route was posted.
Prints what changed and how to update the file; exit 1 when the page changed, 0 when it matches, 0 with a warning when
the page cannot be read (an outage is not a schedule change). .github/workflows/posted-check.yml runs it weekly; a
failed run is the signal to re-read the page and update data/posted_schedule.json (then python tools/test_posted.py).

  python tools/check_posted.py              # read the page
  python tools/check_posted.py --html F     # a saved copy instead
Stdlib only; tests in tools/test_posted.py."""
import argparse, html, json, re, sys, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
POSTED = ROOT / "data" / "posted_schedule.json"
UA = "straight-bussing-schedule-check/1.0"
LISTING = re.compile(r"\(([A-Z][A-Z ]{1,20})\) (Mon-Fri|Every day|Fri-Sat|Sat-Sun|Mon-Sat|Daily|Mon-Thu)\b")


def page_text(raw):
    """HTML -> one line of visible text (tags, scripts and styles dropped, entities decoded, spaces collapsed)."""
    raw = re.sub(r"(?is)<(script|style|noscript)\b.*?</\1>", " ", raw)
    t = html.unescape(re.sub(r"(?s)<[^>]+>", " ", raw)).replace(" ", " ")
    return re.sub(r"\s+", " ", t).strip()


def ugo_part(text):
    """The UGo shuttle listings: from the daytime shuttles heading to the train stations (CTA and Metra come after)."""
    a = text.find("Daytime Shuttle Routes")
    b = text.find("Train Stations", a if a >= 0 else 0)
    return text[a if a >= 0 else 0: b if b >= 0 else len(text)]


def changes(posted, text):
    """[(route id or '*', what)] differences between the file and the page text; [] = it matches."""
    norm = lambda s: re.sub(r"\s+", " ", s).strip()
    out = []
    for rid, r in sorted((posted.get("routes") or {}).items()):
        for ph in r.get("check") or []:
            if norm(ph) not in text:
                out.append((rid, f"{r.get('name', rid)}: no longer on the page: \"{ph}\""))
        if not r.get("check"):
            out.append((rid, f"{r.get('name', rid)}: no check phrase in data/posted_schedule.json"))
    for ph in posted.get("check") or []:   # page-wide rules (no break days for the other lines rests on this one)
        if norm(ph) not in text:
            out.append(("*", f"no longer on the page: \"{ph}\""))
    want = posted.get("page_routes")
    got = len(LISTING.findall(ugo_part(text)))
    if isinstance(want, int) and got != want:
        out.append(("*", f"the page lists {got} UGo shuttles, the file was checked against {want}: a route was added or removed"))
    return out


def fetch(url, timeout=30):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read().decode("utf-8", "replace")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--posted", default=str(POSTED))
    ap.add_argument("--html", help="a saved copy of the page instead of reading it")
    a = ap.parse_args(argv)
    posted = json.loads(Path(a.posted).read_text(encoding="utf-8"))
    url = posted.get("source", "")
    try:
        raw = Path(a.html).read_text(encoding="utf-8", errors="replace") if a.html else fetch(url)
    except Exception as e:                      # noqa: BLE001 - any network failure: say so, never a false alarm
        print(f"::warning title=Posted schedule not checked::could not read {url}: {e}")
        return 0
    found = changes(posted, page_text(raw))
    if not found:
        print(f"ok: {url} still matches data/posted_schedule.json (checked {posted.get('checked', '?')}, "
              f"{len(posted.get('routes', {}))} routes)")
        return 0
    print(f"The University's posted shuttle schedule changed since {posted.get('checked', '?')} ({url}):")
    for rid, what in found:
        print(f"  {rid}: {what}")
    print("Update data/posted_schedule.json (hours, windows, last, listing, check, checked), run python tools/test_posted.py, "
          "and push: the deploy rebuilds web/data with it (docs/POSTED-SCHEDULE.md).")
    return 1


if __name__ == "__main__":
    sys.exit(main())
