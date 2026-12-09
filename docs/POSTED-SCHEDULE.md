# The posted schedule vs Passio's timetable (2026-12-08)

Owner, 2026-12-08: "the bus schedules especially 53st are laid out in a confusing way. They are also not following the
posted proper schedule on the UChicago bus schedule. Fix this."

The University posts each shuttle's days, hours and frequency at
https://safety-security.uchicago.edu/en/transportation/shuttle-services (read Dec 8, 2026). The app's schedule data came
from Passio's timetable (the GTFS zip), which differs from the posted page on 12 of the 14 lines. Where the logged
arrivals can tell, they agree with the posted page, not with Passio. So since Dec 8 the app's schedule data follows the
posted schedule. Live times are unchanged: they still come from Passio's live feed.

Files: `data/posted_schedule.json` (the page as data; its `_about` explains every field), `tools/posted_schedule.py`
(applies it to Passio's GTFS; rules in its docstring), `tools/build_gtfs.py --posted` (builds `web/data` with it),
`.github/workflows/pages.yml` (every deploy uses `--posted`), tests `tools/test_posted.py` (run by
`collector-tests.yml`). Commits 27939b24, 9dd0d07e, bdf61d82, 822cd491, 664aeb96. The route page's schedule layout
(the "confusing" part) is redone on the web (328a7be7, 4247f4af) and on iOS (af55bce0 to cc67c46a): section "The route
page" below and docs/ARCHITECTURE.md "The posted schedule".

## Line by line

Posted = the page on Dec 8. Passio = timetable `708be9d370e2` (in use since Nov 1, still on Dec 8). Observed = the
collector's logged arrivals, Oct 8 to Dec 7, weekdays unless said, Thanksgiving Thu and Fri left out, times before
4:30 AM counted to the day before. Passio's feed goes empty around midnight every night, so nothing after midnight can
be confirmed from the data; those rows rest on the posted page.

| Line | Posted | Passio's timetable | Observed | App data now |
|---|---|---|---|---|
| 53rd Street Express | Mon to Fri, 7 AM to 6 PM: every 30 min 7 to 8, every 15 min 8 to 10:30, every 30 min 10:30 to 6; leaves Harper Court at :00 and :30 | 29 trips, one at 7:00 PM and none at 6:30 PM; the 6:00 PM trip takes 55 min. The app said "Scheduled until 7:25 PM", "1 trip 7:00 PM", "11 AM to 8 PM: 1 bus" | 28 departures a day, 7:00 AM to 6:00 PM; the 7:00 PM trip ran on 0 of 43 weekdays; the 6:00 PM trip ran on about 30 of 38 days, Harper Court to about Levi Hall (about 6:11 PM) | 7:00 AM to 6:00 PM; the 7:00 PM trip dropped; the 6:00 PM trip keeps its stops until 6:15 PM |
| North, East | Every day, 4 PM to 12 AM: 4 to 9 PM every 15 to 30 min (waits about 15 to 25), 9 PM to 12 AM every 30 min, on the hour and half past | every 15 min all evening, and trips from 12 AM to 4:29 AM every night (an old 4 AM NightRide schedule) | 2 visits an hour at the reference stop, 1 bus (East: 2 buses 4 to 8 PM on weekends); 2 arrivals after 12:15 AM in 61 nights, both East | until 12 AM; Passio's 15 min trips kept 4 to 9 PM, shown as "Every 15 to 30 min" with no set times; every 30 min after 9 PM; the after midnight trips dropped |
| Central | as North | every 15 min, last departure 11:00 PM (ends 11:14 PM) | buses until about 11:51 PM; 2 buses 4 to 8 PM on weekends | as North, and an 11:30 PM trip added (a copy of Passio's 11:00 PM trip) |
| South | Every day, 4 PM to 12 AM, every 30 min, on the hour and half past from Ellis and 60th | every 15 min, and 12 AM to 4:29 AM | 2 visits an hour at the reference stop, 1 bus | every 30 min (:00 and :30) until 12 AM |
| Friend Center/Metra | Mon to Fri, 5 AM to 9 PM, every 30 min, final departure 8:30 PM | every day | 0 of 9 Saturdays, 0 of 9 Sundays | weekdays only |
| Drexel, Apostolic | Mon to Fri, 5 to 10 AM, every 10 min, final departure 9:50 AM | a 10:00 AM departure | Drexel: no 10 AM visit at its first stop | the 10:00 AM trip dropped |
| Apostolic/Drexel | Mon to Fri, 10 AM to 12:30 AM: every 15 min to 3 PM, every 10 min after; final departure 12:10 AM | final departures 12:20 and 12:30 AM | after midnight: not checkable | the 12:20 and 12:30 AM trips dropped |
| Midway Metra | Mon to Fri, 5:40 to 9:40 AM and 3:30 to 6:40 PM | a 9:50 AM trip running to 11:55 AM | a median weekday: 1 arrival in the 10 AM hour, none from 11 AM to 3 PM | the 9:50 AM trip dropped; stops after 6:55 PM cut |
| Downtown Campus Connector | Mon to Fri, 6:30 AM to 10 PM, about every 25 min | a frequency trip listed until 12:25 AM | last arrival about 10:11 PM | until 10 PM; stops after 10:15 PM cut |
| South Loop Shuttle | Fri and Sat, 6 PM to 12:30 AM, hourly from 57th and University, 6 PM to midnight; not during academic breaks or Summer Quarter | every Friday and Saturday | it ran on both Thanksgiving Break Saturdays (Nov 21: 19 arrivals, Nov 28: 23) and after midnight on Fri Nov 27 (4) | removed on the break days of `data/calendar.json` (Fridays and Saturdays from Sat Dec 12): owner question 1 |
| Red Line/Arts Block | Mon to Fri, 6:30 AM to 9 PM, every 10 to 20 min | the same | consistent | "6:30 AM to 9:00 PM" (the posted hours) |
| Regents Express | Mon to Fri, 5:20 to 9 PM, last run 8:40 PM | the same | consistent | unchanged |

Move In Charter is not on the posted page and did not run; it is left as Passio has it. The page also lists a Gleacher
Express that Passio does not run, so the app has no such line.

What the build changed on Dec 8's timetable (`python tools/build_gtfs.py --posted` prints one line per route): North
13 trips dropped, South 23, East 13, Central 4 dropped and 1 added, 53rd Street Express 1 dropped and 1 cut, Drexel 1,
Apostolic 1, Apostolic/Drexel 2, Midway Metra 1 dropped and 4 cut, Downtown Campus Connector 6 cut, Friend
Center/Metra moved to weekdays, South Loop Shuttle 16 break dates removed. A very different report after a timetable
change means Passio or the page changed.

## The rules (`tools/posted_schedule.py`)

Per route in `data/posted_schedule.json`; routes not in it stay as Passio has them.
1. Days: trips run only on the posted days (a calendar with other days is copied for the route with those days off).
2. Breaks: a route marked `"breaks": "academic"` (South Loop Shuttle) has no service on the break days of
   `data/calendar.json`.
3. A trip is kept when it starts inside a posted window and no later than the final departure. Where the page gives set
   times (on the hour and half past, on the tens), only trips on those times are kept (within 1 min). A set time
   Passio lacks is filled with a copy of Passio's nearest trip, but only in a window where Passio has at least half of
   the set times (that is how Central gets its 11:30 PM trip); a service is never invented from one trip.
4. Frequency trips are written out one trip per start, so rules 3 and 5 apply to each.
5. A kept trip keeps its stops until the posted end plus 15 min (South Loop Shuttle 30 min: its last trip back
   reaches campus at 12:55 AM); later stops are cut.

In `web/data/service.json` the posted hours become each route's hours ("Scheduled until", the hours line, the bus
counts by hour, which are kept to the hours), and each route gets a `posted` block with the page's own words.
`web/data/timetable.json` (Directions' "Leave at", "Show all times") holds the kept trips. Routes, stops, shapes,
`segments.json` and `data/route_patterns.json` always come from Passio's own trips.

## The route page

One "Schedule" section, in this order (web `ui/views/route.js renderService`, iOS `RouteDetailView`, same words):
1. **Schedule changes**: calendar changes in the next 30 days and the route's operator alerts. With neither, "No
   schedule changes in the next 30 days." comes near the end; never under a listed alert (next to a detour it read as
   all clear).
2. **One card**: the week ("Mon-Fri 7:00 AM to 6:00 PM", "Sat-Sun No service"); day tabs only for days with service;
   "How often, today" with one row per posted window, time range first ("8:00 to 10:30 AM" "Every 15 min"; a posted
   range "Every 15 to 30 min"; "approximately every 25" "About every 25 min"); "Last bus 6:00 PM from Harper Court (NE
   Corner)"; Show all times (hidden when no window has set times).
3. **Show all times**: the set times by hour. A window with a pace but no set times is ONE row ("4:00 to 9:00 PM" "Every
   15 to 30 min, no set times"), never Passio's minutes; a departure at a window's end belongs to the window after it,
   and one past the last window (the Red Line's 9:08 PM at its reference stop, posted to 9:00 PM) to the last one. The
   line above the table: "Now: Every 15 to 30 min, no set times" inside such a window, "Buses from 4:00 PM, every 15 to
   30 min, no set times" before one (North at 2 PM; the 9:00 PM set time is then not marked Next), else "Next scheduled
   bus 9:30 PM" or "No more scheduled buses today.".
4. The disclaimer ("Posted schedule, times at <stop>. Buses often don't keep to this schedule ..."), the bars for the
   card's day, and the source line linking only to the University's page ("checked Dec 8, 2026"; no date when the
   file's date is not a real one).

With no live bus, the stop list shows each station's next scheduled time, and where a station's time is later than the
next station's a row "Scheduled bus between X and Y, not live" plus a dashed clock marker on the rail says where the
timetable puts a bus (`schedGhosts`); never next to a live bus.

**Riders read the posted hours, the display rules read Passio's.** Where the posted hours differ, each service.json day
keeps Passio's own hours as `listed`. `core/schedule.js isListedNow` (Kit `Schedule.isListedNow`) is what the
in-service rule (operating.js rule 3), the off-route detour window and idle buses, the est. chain and the planner's
headways read, so a 53rd Street Express bus finishing its 6:00 PM trip at 6:05 PM stays on the map; `hoursKey` reads
`listed` too, so `idle.json` and `service_seen.json` (keyed by Passio's hours) still apply (DC-034 item 5). The same
holds on the South Loop Shuttle's break days: the calendar change that removes them carries Passio's hours that date as
`listed`, so riders see no service and a bus that reports anyway is judged by Passio's hours, as before.

## What it does not change

- Live times, live buses and the operator's alerts: Passio's live feed, as before.
- The collector: each collect run rebuilds its own `web/data` from Passio's raw zip (`collect.yml`, no `--posted`), so
  its stop lists and `bus_changes.csv`'s timetable bus counts are Passio's. One part reads the committed copy instead:
  the gate (`tools/service_gate.py`) runs before that rebuild and so reads the posted hours. Checked on Dec 7 to 14
  plus a break Saturday: the only scheduled starts it loses are Friend Center/Metra's weekend 5 AM (it never runs then)
  and the South Loop Shuttle's 6 PM on break Saturdays, when the night lines keep the collector on from 3:15 PM
  anyway. No row is lost (DC-034).
- Research: the daily archive (`archive.yml`, `build_gtfs.py --zip`), replays (`tools/replay_day.py`), the forecast
  tables' timetable columns, `service_seen.json`'s listed hours and every RouteKnower experiment use Passio's raw
  timetable, so earlier and later scores stay comparable.

## Re-checking the page (every quarter, and after Passio changes its timetable)

`.github/workflows/posted-check.yml` runs `python tools/check_posted.py` every Monday (and on changes to the file): it
fails when a route's listing or final departure sentence is no longer on the page word for word (each route's `check`
phrases), or when the page lists a different number of shuttles (`page_routes`). A failed run, a new quarter or a new
Passio timetable means a full re-check:

1. Open the page above. Compare each line's days, hours, frequency, set times and final departure with
   `data/posted_schedule.json` (its `listing` field holds the page's words as last read).
2. Edit what changed and set `checked` to the date. A line the page adds needs its route id from `web/data/routes.json`
   and, for set times, the stop they leave from (`from`, a stop id).
3. `python tools/test_posted.py`, then `python tools/build_gtfs.py --posted` and read its `posted ...` lines against the
   list above. Always build `web/data` with `--posted` before committing it: the committed copy is the iPhone app's
   bundled schedule and the collector's gate input.
4. Commit `data/posted_schedule.json` and `web/data`; the Pages deploy and the iPhone app's daily schedule check pick
   it up.
5. Spot check against the logged arrivals: first and last arrival per line and day type, and visits an hour at the
   route's reference stop (`at` in `service.json`); `web/data/service_seen.json` has the seen start and end of every
   line, refreshed weekly. Write what you find in `docs/DATA-COLLECTION-LOG.md`.

Next checks: the week before Winter Quarter (Mon Jan 4, 2027), when a new quarter's schedule is likely, and the start
of Summer Quarter (the South Loop Shuttle does not run then; `data/calendar.json` has no Summer Quarter yet, so
rule 2 cannot remove it until one is added).

## Owner questions

1. **South Loop Shuttle on breaks.** The page says no service during academic breaks, but it ran on both Thanksgiving
   Break Saturdays. The app now shows no South Loop service on the winter break Fridays and Saturdays (Dec 12 to Jan
   2). Keep the posted rule, or show it as scheduled when it has run on recent breaks?
   The logged nights (arrivals.csv with its rotated part, the service night ending 5 AM): Fri Nov 20 29 rows, Sat Nov
   21 19, Fri Nov 27 (Thanksgiving's Friday, a University holiday) 4 rows, all after midnight, Sat Nov 28 23 (7:02 to
   11:20 PM), every other Friday and Saturday since Oct 30 26 to 38. The break days come from `data/calendar.json`,
   whose "break" ranges were drawn for the research features and pad the breaks: Thanksgiving's is Nov 21 to 29 ("with
   the weekends around it"), so Sat Nov 21, a class weekend the shuttle served normally, would have been cut, and the
   winter one starts Sat Dec 12, the day the College calendar says Autumn Quarter ends (finals end Fri Dec 11). So two
   choices: which days count as the break (from the day after the quarter ends, Sun Dec 13, would give back Sat Dec 12
   this week), and whether break Saturdays keep the shuttle (Nov 28 says it may run). Until then the app errs toward
   no service for riders, while a South Loop bus that does report is shown as before Dec 8: on those days the display
   rules keep Passio's listed hours (the exceptions' `listed`, e41b9c77 / 55d00321).
2. **University holidays.** The page says no service on University-honored holidays; not applied. On Thanksgiving the
   night lines ran (the operator's alert said so) and the weekday lines did not, and `data/calendar.json` holds only
   the class calendar's holidays. Apply it, and from which list of holidays?
   This is the one gap over winter break: the page says "All other shuttles run year-round, except on
   University-honored holidays", so from Dec 12 to Jan 3 every line but the South Loop Shuttle keeps its posted
   schedule, which is what the app shows (Passio's timetable has no break days either). Only the holidays inside the
   break (the University's own list) would show a line as scheduled when it is not.
3. **North, East and Central, 4 to 9 PM.** Posted every 15 to 30 min; the app keeps Passio's 15 min trips (so
   "Leave at" plans on a bus every 15 min). On weekdays the logged buses came every 30 min (1 bus); on weekends East and
   Central often ran 2 buses 4 to 8 PM. Keep it, or plan on every 30 min on weekdays?
   Tue Dec 8, at University Ave & 57th St (8579): North one bus every 26 to 37 min 4:00 to 7:29 PM, a second bus from
   7:48 PM (then 4 to 28 min apart); Central every 31 to 35 min 4:27 to 6:07 PM, a second bus from 6:32 PM (then 7 to
   24 min); East 4:19 and 5:03 PM, none logged until 6:31 PM, then two buses (every 11 to 17 min); South every 27 to
   34 min at Ellis & 60th (posted 30). So the posted "15 to 30" held: 30 until a second bus joins in the early evening,
   then about 15. A plan on every 15 is too hopeful until that second bus (about 6:30 PM on Central and East, 7:45 PM
   on North).
